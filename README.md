# Wanax — a guide to Mycenaean Greece

An iOS guide to the archaeological sites of the Argolid and of Mycenaean Greece and western
Anatolia, in Russian and English. Black and white, with Linear B signs as map markers.

- 174 sites and features on a map, with a timeline filter from the Early Bronze Age to Byzantium
- Site pages with scholarly descriptions, plans, photos and bibliography
- Guides to the museums of Mycenae, Argos and Nafplio
- Day routes, chronology, the Linear B syllabary and a glossary
- Reconstructed Mycenaean roads, the shoreline of about 1250 BC and the outline of the Argive plain

## Building

Open `ArgolisGuide.xcodeproj` in Xcode 27 or later and run the `ArgolisGuide` scheme on an
iOS 27 simulator or device. There are no package dependencies.

## Data check

`scripts/check_data.py` checks the bundled data: every field the app needs is present, links
between sites, features, museums, exhibits and routes point somewhere, every photo exists and is
credited under an open licence, coordinates lie on the map, and the Russian and English texts have
the same paragraphs. It runs on every Xcode build (the "Check data" phase stops the build on an
error) and on GitHub for every push.

    python3 scripts/check_data.py

## Licences

| Part | Licence |
|---|---|
| Source code | MIT, see [LICENSE](LICENSE) |
| Guide texts (`ArgolisGuide/Resources/*.json`) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| Photos (`Assets.xcassets/Photos`, `Museums`) | Wikimedia Commons, each under its own CC0, CC BY or CC BY-SA licence; author, licence and source are stored with each photo in the JSON files and shown in the app |
| Playfair Display font | SIL Open Font License 1.1, see `ArgolisGuide/Resources/Fonts/OFL-PlayfairDisplay.txt` |
| Shoreline and plain outline | Derived from Copernicus WorldDEM-30 © DLR e.V. 2010–2014 and © Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA |
| Site coordinates | Partly from Wikidata (CC0) |
| Claude Code skills in `.claude/skills` | MIT, see `.claude/skills/THIRD_PARTY_NOTICES.md` |

## Corrections

Found a wrong date, coordinate or reference? [Open an issue](https://github.com/Wanax-App/wanax/issues).

- [Privacy policy](https://wanax-app.github.io/wanax/privacy.html)
- [Support](https://wanax-app.github.io/wanax/)
