# UI prototype: map and site page

Brief: black-and-white guide to the Argolid, Russian and English. Must have: a detailed map of
every site and feature (tholoi, gates, cemeteries), site pages with photos, search, directions.
The typewriter look was rejected as "too AI".

## Variations explored (stage 1)

Each was a separate root view with a named `#Preview`, switchable by launch argument.

| Preview | Organizing idea | Type | Verdict |
|---|---|---|---|
| Maps | Apple Maps pattern: full-screen map, persistent sheet with search, list and pages | SF Pro | ✅ chosen by the owner |
| Catalogue | Museum catalogue: long scroll of photo cards, map in a second tab | New York serif | ✗ not chosen; code removed |
| Plan | Excavation plan: one site at a time, numbered points and a legend | SF Pro + SF Mono numerals | ✗ not chosen; code removed |

## Chosen direction and remix (stage 2)

- Base: *Maps* (`Views/GuideView.swift`), with no remix.
- Tapping a feature on the map opens it under its parent site, so Back goes to the site page.
- Main sites always show; features appear below 0.12° of map width.
- Added: a location button that asks for permission on first tap, not at launch.
- Edge cases: empty search shows `ContentUnavailableView.search`; long names wrap; sites without a photo show their kind symbol.
