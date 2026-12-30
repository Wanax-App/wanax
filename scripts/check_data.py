#!/usr/bin/env python3
"""Checks the guide's bundled data before it ships.

Runs on every Xcode build (a Run Script phase) and on every push to GitHub. It fails on
anything that would break the app or mislead a reader: a field the app needs is missing,
a link between records points nowhere, a photo is missing or uncredited, a coordinate is
off the map, or the English, Ukrainian and Greek texts fall out of step.

    python3 scripts/check_data.py            # errors fail, warnings are listed
    python3 scripts/check_data.py --strict   # warnings fail too

Messages use the "file:line: error: text" form, so Xcode shows them in the Issue navigator
and jumps to the line.
"""
import json
import math
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, "ArgolisGuide")
RES = os.path.join(APP, "Resources")
ASSETS = os.path.join(APP, "Assets.xcassets")

errors = []
warnings = []


def report(kind, path, line, text):
    (errors if kind == "error" else warnings).append(f"{path}:{line}: {kind}: {text}")


class Source:
    """A JSON file plus a way to find the line where a record starts, for clickable messages."""

    def __init__(self, name):
        self.path = os.path.join(RES, name)
        with open(self.path, encoding="utf-8") as f:
            self.text = f.read()
        self.lines = self.text.split("\n")
        try:
            self.data = json.loads(self.text)
        except json.JSONDecodeError as e:
            report("error", self.path, e.lineno, f"not valid JSON: {e.msg}")
            self.data = None

    def line_of(self, record_id):
        needle = f'"id": "{record_id}"'
        for number, line in enumerate(self.lines, 1):
            if needle in line:
                return number
        return 1

    def error(self, record_id, text):
        report("error", self.path, self.line_of(record_id), text)

    def warning(self, record_id, text):
        report("warning", self.path, self.line_of(record_id), text)


def swift_enum_cases(name):
    """Reads an enum's cases from Site.swift, so the check follows the code rather than a copy."""
    with open(os.path.join(APP, "Model", "Site.swift"), encoding="utf-8") as f:
        code = f.read()
    match = re.search(r"enum %s\b[^{]*\{(.*?)\n\}" % name, code, re.S)
    cases = set()
    for line in match.group(1).split("\n"):
        line = line.strip()
        if line.startswith(("var ", "func ", "static ", "init")):
            break
        if line.startswith("case "):
            cases.update(c.strip() for c in line[5:].split(","))
    return cases


# --- Field shapes: what the app's Codable models require -----------------------------------

LANGUAGES = {"en": "English", "uk": "Ukrainian", "el": "Greek"}


def is_text(value):
    return isinstance(value, dict) and set(value) == set(LANGUAGES) and all(isinstance(x, str) for x in value.values())


def is_list(value):
    return (isinstance(value, dict) and set(value) == set(LANGUAGES) and all(isinstance(x, list) for x in value.values())
            and all(isinstance(x, str) for texts in value.values() for x in texts))


SITE_FIELDS = {
    "id": str, "kind": str, "period": str, "latitude": (int, float), "longitude": (int, float),
    "name": is_text, "dating": is_text, "summary": is_text, "description": is_list,
    "highlights": is_list, "unesco": bool, "minor": bool, "photos": list,
}
SITE_OPTIONAL = {"parent": str, "greekName": str, "alsoIn": list, "remains": is_text,
                 "region": str, "bibliography": list}
MUSEUM_FIELDS = {"id": str, "siteId": str, "name": is_text, "city": is_text, "summary": is_text,
                 "description": is_list, "photos": list, "bibliography": list, "exhibits": list}
EXHIBIT_FIELDS = {"id": str, "eras": list, "kind": str, "name": is_text, "dating": is_text, "material": is_text,
                  "summary": is_text, "description": is_list, "photos": list, "bibliography": list}
EXHIBIT_OPTIONAL = {"foundAt": str, "findSpot": is_text}
# The app decodes both into enums, so an unknown word would keep every museum from loading.
EXHIBIT_ERAS = {"mycenaean", "minoan", "cycladic"}
EXHIBIT_KINDS = {"gold", "fresco", "figurine", "pottery", "stone", "arms", "seal", "writing"}


def check_shape(source, record, required, optional, label):
    record_id = record.get("id", "?")
    for key, kind in required.items():
        if key not in record:
            source.error(record_id, f"{label} '{record_id}' has no '{key}'; the app would not load its data")
        elif not (kind(record[key]) if callable(kind) and not isinstance(kind, type) else isinstance(record[key], kind)):
            source.error(record_id, f"{label} '{record_id}': '{key}' has the wrong type")
    for key, kind in optional.items():
        value = record.get(key)
        if value is None:
            continue
        ok = kind(value) if callable(kind) and not isinstance(kind, type) else isinstance(value, kind)
        if not ok:
            source.error(record_id, f"{label} '{record_id}': '{key}' has the wrong type")


# --- Text -------------------------------------------------------------------------------------

# Letters of two alphabets in one word: they look alike on screen but break search and VoiceOver.
LATIN, CYRILLIC, GREEK = "a-z", "а-яёіїєґ", "α-ωάέήίόύώϊϋΐΰς"
MIXED = re.compile("|".join(rf"\b\w*[{a}][{b}]\w*\b" for a in (LATIN, CYRILLIC, GREEK) for b in (LATIN, CYRILLIC, GREEK) if a != b), re.I)
# What must not appear in a language: another language's letters or quotation marks.
FOREIGN = {"en": (re.compile(r"[а-яёіїєґ«»]", re.I), "Cyrillic letters or «guillemets»"),
           "uk": (re.compile(r'[ыэёъ"]', re.I), 'Russian letters or straight "quotes"'),
           "el": (re.compile(r'[а-яёіїєґ"]', re.I), 'Cyrillic letters or straight "quotes"')}


# House style for running text: no colons or semicolons, and nothing in parentheses except a
# reference such as (Paus. II.16.5) or (Blegen 1937). A size, date or aside belongs in the sentence.
PROSE = {"summary", "remains", "description", "dating", "text", "caption"}
REFERENCE = re.compile(r"\((?:(?:Paus|Apollod|Il|Od|Hdt|Thuc|Diod|Strab|IG)\b[^();:]*|[IVX]+\.\d[^();:]*|[A-Z][^();:]* 1[89]\d\d|[A-Z][^();:]* 20\d\d)\)")
MACHINE_MARKS = re.compile(r":(?!\d)|[;·(]")


def check_text(source, record_id, field, language, text):
    where = f"'{record_id}' {field} ({language})"
    if not text.strip():
        source.error(record_id, f"{where} is empty")
        return
    if text != text.strip():
        source.error(record_id, f"{where} starts or ends with a space")
    if "  " in text:
        source.error(record_id, f"{where} has a double space")
    mixed = MIXED.findall(text)
    if mixed:
        source.error(record_id, f"{where} mixes letters of two alphabets in: {', '.join(mixed)}")
    if text.count("(") != text.count(")"):
        source.error(record_id, f"{where} has unbalanced parentheses")
    if text.count("«") != text.count("»"):
        source.error(record_id, f"{where} has unbalanced «quotes»")
    pattern, what = FOREIGN[language]
    if pattern.search(text):
        source.error(record_id, f"{where} has {what}")
    if field in PROSE and MACHINE_MARKS.search(REFERENCE.sub("", text)):
        source.warning(record_id, f"{where} has a colon, a semicolon or an aside in parentheses; put it into the sentence")


def check_localized(source, record):
    record_id = record.get("id", "?")
    for field, value in record.items():
        if is_text(value):
            for language in LANGUAGES:
                check_text(source, record_id, field, language, value[language])
        elif is_list(value):
            for language in LANGUAGES:
                if len(value[language]) != len(value["en"]):
                    source.error(record_id, f"'{record_id}' {field}: {len(value[language])} {LANGUAGES[language]} paragraphs "
                                            f"but {len(value['en'])} English ones")
                for paragraph in value[language]:
                    check_text(source, record_id, field, language, paragraph)


# --- Photos -----------------------------------------------------------------------------------

LICENCE = re.compile(r"^(CC0|Public domain|CC BY(-SA)? \d(\.\d)?( [a-z]{2})?)$")


def asset_names():
    names = {}
    for folder in ("Photos", "Museums"):
        base = os.path.join(ASSETS, folder)
        for entry in os.listdir(base):
            if entry.endswith(".imageset"):
                try:
                    files = [f for f in os.listdir(os.path.join(base, entry)) if f.lower().endswith((".jpg", ".jpeg", ".png"))]
                except PermissionError:
                    # Xcode's script sandbox lets a build phase list the folder but not look inside
                    # each imageset; the full run on GitHub and by hand checks the image file itself.
                    files = ["unchecked"]
                names[entry[:-len(".imageset")]] = (folder, bool(files))
    return names


def jpeg_shape(name, folder):
    """Width over height of a photo, or None where the script may not read it (Xcode's sandbox)."""
    base = os.path.join(ASSETS, folder, name + ".imageset")
    try:
        path = next(os.path.join(base, f) for f in os.listdir(base) if f.lower().endswith((".jpg", ".jpeg")))
        with open(path, "rb") as image:
            image.read(2)
            while True:
                marker, length = image.read(2), int.from_bytes(image.read(2), "big")
                # The frame header holds the size: SOF0 to SOF15, without the tables in between.
                if len(marker) < 2 or marker[0] != 0xFF:
                    return None
                if 0xC0 <= marker[1] <= 0xCF and marker[1] not in (0xC4, 0xC8, 0xCC):
                    header = image.read(5)
                    return int.from_bytes(header[3:5], "big") / int.from_bytes(header[1:3], "big")
                image.seek(length - 2, 1)
    except (OSError, StopIteration, ZeroDivisionError):
        return None


def check_photos(source, record, assets, used):
    record_id = record.get("id", "?")
    if len(record.get("photos") or []) > 2:
        source.error(record_id, f"'{record_id}' has more than two photos; a page shows one at the top and one in its text")
    for photo in record.get("photos") or []:
        asset = photo.get("asset", "")
        used.add(asset)
        if asset not in assets:
            source.error(record_id, f"'{record_id}' shows photo '{asset}', which is not in Assets.xcassets")
        elif not assets[asset][1]:
            source.error(record_id, f"photo '{asset}' has no image file in its imageset")
        # An upright photo shows a band of its height, so that no page has a photo taller than wide.
        frame = photo.get("frame") or {"top": 0, "bottom": 1}
        top, bottom = frame.get("top"), frame.get("bottom")
        if not (isinstance(top, (int, float)) and isinstance(bottom, (int, float)) and 0 <= top < bottom <= 1):
            source.error(record_id, f"photo '{asset}' has a frame that is not a band of the photo: {frame}")
        elif asset in assets:
            shape = jpeg_shape(asset, assets[asset][0])
            if shape is not None and shape / (bottom - top) < 0.98:
                source.error(record_id, f"photo '{asset}' is shown taller than it is wide; give it a frame")
        caption = photo.get("caption")
        if caption is not None:
            if is_text(caption):
                check_localized(source, {"id": record_id, "caption": caption})
            else:
                source.error(record_id, f"photo '{asset}' has a caption that is not a text in every language")
        # Without a credit the app says that its author took the photo.
        credit = photo.get("credit")
        if asset.startswith("own-"):
            if credit is not None:
                source.error(record_id, f"photo '{asset}' is the app author's own and needs no credit")
            continue
        credit = credit or {}
        if not str(credit.get("author", "")).strip():
            source.error(record_id, f"photo '{asset}' has no author; open licences require one")
        licence = str(credit.get("license", ""))
        if not LICENCE.match(licence):
            source.error(record_id, f"photo '{asset}' has licence '{licence}', which the app cannot show as open")
        if not str(credit.get("source", "")).startswith("https://commons.wikimedia.org/"):
            source.error(record_id, f"photo '{asset}' has no link to its Wikimedia Commons page")


def check_bibliography(source, record):
    record_id = record.get("id", "?")
    entries = record.get("bibliography") or []
    if len(entries) != len(set(entries)):
        source.error(record_id, f"'{record_id}' lists the same source twice")
    for entry in entries:
        if not entry.rstrip().endswith((".", ")")):
            source.warning(record_id, f"'{record_id}': source does not end with a full stop: {entry[:60]}")


# --- Geography --------------------------------------------------------------------------------

def kilometres(a, b):
    dy = (a["latitude"] - b["latitude"]) * 111.0
    dx = (a["longitude"] - b["longitude"]) * 111.0 * math.cos(math.radians(a["latitude"]))
    return math.hypot(dx, dy)


# --- Run --------------------------------------------------------------------------------------

def main():
    strict = "--strict" in sys.argv
    sites_src, museums_src, reference_src = Source("sites.json"), Source("museums.json"), Source("reference.json")
    greece_src = Source("greece.json")
    if errors:
        return finish(strict)

    kinds, periods, regions = swift_enum_cases("SiteKind"), swift_enum_cases("Period"), swift_enum_cases("Region")
    assets = asset_names()
    used = set()

    # Sites
    sites = sites_src.data
    by_id = {}
    for site in sites:
        site_id = site.get("id", "?")
        if site_id in by_id:
            sites_src.error(site_id, f"site id '{site_id}' is used twice")
        by_id[site_id] = site
        check_shape(sites_src, site, SITE_FIELDS, SITE_OPTIONAL, "site")
        check_localized(sites_src, site)
        check_photos(sites_src, site, assets, used)
        check_bibliography(sites_src, site)
        if site.get("kind") not in kinds:
            sites_src.error(site_id, f"'{site_id}' has kind '{site.get('kind')}', which SiteKind does not define")
        if site.get("period") not in periods:
            sites_src.error(site_id, f"'{site_id}' has period '{site.get('period')}', which Period does not define")
        for other in site.get("alsoIn") or []:
            if other not in periods:
                sites_src.error(site_id, f"'{site_id}' alsoIn has unknown period '{other}'")
        if site.get("region") is not None and site["region"] not in regions:
            sites_src.error(site_id, f"'{site_id}' has region '{site['region']}', which Region does not define")
        lat, lon = site.get("latitude", 0), site.get("longitude", 0)
        if not (34.0 <= lat <= 42.0 and 19.0 <= lon <= 29.5):
            sites_src.error(site_id, f"'{site_id}' at {lat}, {lon} lies outside Greece and western Anatolia")

    for site in sites:
        site_id, parent_id = site.get("id"), site.get("parent")
        if parent_id is None:
            continue
        parent = by_id.get(parent_id)
        if parent is None:
            sites_src.error(site_id, f"'{site_id}' belongs to '{parent_id}', which does not exist")
        elif parent.get("parent") is not None:
            sites_src.error(site_id, f"'{site_id}' belongs to '{parent_id}', which is itself a feature")
        elif kilometres(site, parent) > 5:
            sites_src.error(site_id, f"'{site_id}' is {kilometres(site, parent):.1f} km from its site '{parent_id}'")

    # Museums and exhibits
    exhibit_ids = set()
    museum_ids = set()
    for museum in museums_src.data:
        museum_id = museum.get("id", "?")
        if museum_id in museum_ids:
            museums_src.error(museum_id, f"museum id '{museum_id}' is used twice")
        museum_ids.add(museum_id)
        check_shape(museums_src, museum, MUSEUM_FIELDS, {}, "museum")
        check_localized(museums_src, {k: v for k, v in museum.items() if k != "exhibits"})
        check_photos(museums_src, museum, assets, used)
        check_bibliography(museums_src, museum)
        if museum.get("siteId") not in by_id:
            museums_src.error(museum_id, f"museum '{museum_id}' points to map site '{museum.get('siteId')}', which does not exist")
        for exhibit in museum.get("exhibits") or []:
            exhibit_id = exhibit.get("id", "?")
            if exhibit_id in exhibit_ids:
                museums_src.error(exhibit_id, f"exhibit id '{exhibit_id}' is used twice")
            exhibit_ids.add(exhibit_id)
            check_shape(museums_src, exhibit, EXHIBIT_FIELDS, EXHIBIT_OPTIONAL, "exhibit")
            check_localized(museums_src, exhibit)
            if not set(exhibit.get("eras") or []) <= EXHIBIT_ERAS:
                museums_src.error(exhibit_id, f"exhibit '{exhibit_id}' has unknown eras {exhibit.get('eras')}")
            if exhibit.get("kind") not in EXHIBIT_KINDS:
                museums_src.error(exhibit_id, f"exhibit '{exhibit_id}' has unknown kind '{exhibit.get('kind')}'")
            check_photos(museums_src, exhibit, assets, used)
            check_bibliography(museums_src, exhibit)
            found = exhibit.get("foundAt")
            if found is not None and found not in by_id:
                museums_src.error(exhibit_id, f"exhibit '{exhibit_id}' was found at '{found}', which is not on the map")
            if found is None and exhibit.get("findSpot") is None:
                museums_src.warning(exhibit_id, f"exhibit '{exhibit_id}' says nothing about where it was found")

    # Reference: routes, syllabary, chronology, glossary
    reference = reference_src.data
    for route in reference.get("routes", []):
        route_id = route.get("id", "?")
        check_localized(reference_src, route)
        stops = route.get("stops") or []
        if len(stops) < 2:
            reference_src.error(route_id, f"route '{route_id}' needs at least two stops")
        for stop in stops:
            if stop not in by_id:
                reference_src.error(route_id, f"route '{route_id}' stops at '{stop}', which does not exist")
        if len(stops) != len(set(stops)):
            reference_src.error(route_id, f"route '{route_id}' visits the same stop twice")
    # Undeciphered signs (B018, B019 and others) have no reading; the rest must be unique.
    readings = [sign.get("reading") for sign in reference.get("syllabary", []) if sign.get("reading")]
    for sign in reference.get("syllabary", []):
        if not sign.get("glyph") or not re.match(r"^B\d{3}$", sign.get("number", "")):
            report("error", reference_src.path, 1, f"Linear B sign {sign} lacks a glyph or a Bennett number like B008")
    if len(readings) != len(set(readings)):
        report("error", reference_src.path, 1, "two Linear B signs share a reading")
    for item in reference.get("chronology", []) + reference.get("glossary", []):
        check_localized(reference_src, {"id": "reference", **item})

    # Free online copies: every entry must be a source some page cites, with an https link.
    sources_src = Source("sources.json")
    cited = set()
    for record in sites + museums_src.data + [e for m in museums_src.data for e in m.get("exhibits", [])]:
        cited.update(record.get("bibliography") or [])
    for entry, url in (sources_src.data or {}).items():
        if entry not in cited:
            report("error", sources_src.path, 1, f"link for a source no page cites (check the exact spelling): {entry[:70]}")
        if not str(url).startswith("https://"):
            report("error", sources_src.path, 1, f"link is not https: {url}")

    # Visiting: official hours and tickets for sites that exist, in a shape the app can read.
    visiting_src = Source("visiting.json")
    visiting = visiting_src.data or {}
    import datetime
    checked = (visiting.get("rules") or {}).get("checked", "")
    try:
        age = (datetime.date.today() - datetime.date.fromisoformat(checked)).days
        if age > 180:
            report("warning", visiting_src.path, 1, f"hours and prices were last checked {age} days ago ({checked}); check them against hh.gr")
    except ValueError:
        report("error", visiting_src.path, 1, f"rules.checked is not a yyyy-MM-dd date: {checked!r}")
    day = re.compile(r"^(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$")
    clock = re.compile(r"^([01]\d|2[0-3]):[0-5]\d$")
    check_localized(visiting_src, {"id": "rules", **(visiting.get("rules") or {})})
    for site_id, info in (visiting.get("sites") or {}).items():
        check_localized(visiting_src, {**info, "id": site_id})
        for ticket in info.get("tickets") or []:
            check_localized(visiting_src, {**ticket, "id": site_id})
        if site_id not in by_id:
            report("error", visiting_src.path, 1, f"visiting hours for '{site_id}', which is not a site")
        if not str(info.get("source", "")).startswith("https://"):
            report("error", visiting_src.path, 1, f"'{site_id}' has no https source for its hours")
        for period in info.get("periods") or []:
            if not (day.match(period.get("from", "")) and day.match(period.get("to", ""))):
                report("error", visiting_src.path, 1, f"'{site_id}' has a period with a bad date: {period}")
            for t in (period.get("open"), period.get("close")):
                if t is not None and not clock.match(t):
                    report("error", visiting_src.path, 1, f"'{site_id}' has a bad time {t!r}")
            for own in period.get("days") or []:
                if not (own.get("on") and all(d in range(1, 8) for d in own["on"]) and clock.match(own.get("open", "")) and clock.match(own.get("close", ""))):
                    report("error", visiting_src.path, 1, f"'{site_id}' has bad hours for single weekdays: {own}")
            if any(d not in range(1, 8) for d in period.get("closed") or []):
                report("error", visiting_src.path, 1, f"'{site_id}' closes on a weekday outside 1–7")
        if not info.get("tickets"):
            report("error", visiting_src.path, 1, f"'{site_id}' has no ticket line (use one with full: null for free admission)")
        if not is_text(info.get("duration")):
            report("error", visiting_src.path, 1, f"'{site_id}' has no time needed in every language")

    # Pausanias: passages in the order of his books, each quoting a site on the map.
    pausanias_src = Source("pausanias.json")
    greek_quote = re.compile(r"^[\u0370-\u03ff\u1f00-\u1fff\s.,;·—’…⟨⟩\[\]]+$")
    last, seen = [], set()
    for passage in pausanias_src.data or []:
        ref = str(passage.get("ref", ""))

        def wrong(text):
            line = next((n for n, l in enumerate(pausanias_src.lines, 1) if f'"ref": "{ref}"' in l), 1)
            report("error", pausanias_src.path, line, f"Pausanias {ref or '?'}: {text}")

        if not re.match(r"^([1-9]|10)\.\d+\.\d+(–\d+)?$", ref):
            wrong("the reference must read like 2.16.5 or 2.16.6–7")
            continue
        place = [int(n) for n in ref.split("–")[0].split(".")]
        if place < last:
            wrong("out of order; passages follow his books")
        last = place
        if not isinstance(passage.get("page"), int) or not 1 <= passage["page"] <= 600:
            wrong("needs the page of Frazer's first volume")
        if not greek_quote.match(passage.get("greek", "")):
            wrong("the Greek text is empty or has letters of another alphabet")
        if not passage.get("english", "").strip() or re.search(r"[\u0370-\u03ff\u0400-\u04ff\u1f00-\u1fff]", passage.get("english", "")):
            wrong("the English translation is empty or has letters of another alphabet")
        for text in (passage.get("greek", ""), passage.get("english", "")):
            if text != text.strip() or "  " in text or any(text.count(x) != text.count(y) for x, y in ("[]", "⟨⟩", "()")):
                wrong("has a stray space or an unclosed bracket")
        places = passage.get("sites") or []
        if not places:
            wrong("belongs to no site")
        for site_id in places:
            if site_id not in by_id:
                wrong(f"quotes '{site_id}', which is not a site")
            if (passage.get("greek"), site_id) in seen:
                wrong(f"is quoted twice for '{site_id}'")
            seen.add((passage.get("greek"), site_id))
        for site_id, note in (passage.get("notes") or {}).items():
            if site_id not in places:
                wrong(f"has a note for '{site_id}', which it does not belong to")
            if is_text(note):
                check_localized(pausanias_src, {"id": f"{ref} {site_id}", "text": note})
            else:
                wrong(f"the note for '{site_id}' is not a text in every language")

    # The light on Greece on the map
    steps = (greece_src.data or {}).get("steps") or []
    if not steps or any(not rings or any(len(ring) < 3 for ring in rings) for rings in steps):
        report("error", greece_src.path, 1, "a step of the light has no ring, or a ring has fewer than three points")

    # Photos nobody shows still add to the app's size.
    for name, (folder, _) in sorted(assets.items()):
        if name not in used:
            report("warning", os.path.join(ASSETS, folder, name + ".imageset"), 1,
                   f"photo '{name}' is in the asset catalog but no page shows it")

    return finish(strict, counts=(len(sites), len(museum_ids), len(exhibit_ids), len(reference.get("routes", []))))


def finish(strict, counts=None):
    for line in errors + warnings:
        print(line)
    failed = bool(errors) or (strict and bool(warnings))
    if counts:
        summary = "Checked %d sites, %d museums, %d exhibits, %d routes" % counts
    else:
        summary = "Data check stopped early"
    print(f"{summary}: {len(errors)} errors, {len(warnings)} warnings.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
