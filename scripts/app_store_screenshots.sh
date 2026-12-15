#!/bin/bash
# Retakes the App Store screenshots in Russian and English:
#   raw simulator shots      → appstore/raw/<lang>-<scene>.png (not in git)
#   captioned 1320 × 2868     → appstore/screenshots/<lang>/1.png … 10.png
# Build the Debug app for the iPhone 18 Pro Max simulator first (its screen is the 6.9″ size).
# Scenes are opened with the app's -screenshot argument (ArgolisGuide/Design/Screenshots.swift).
set -euo pipefail
cd "$(dirname "$0")/.."
D=${SIMULATOR:-8F47AB90-BDD8-41CE-9A81-D0366073A5C6}
B=app.wanax.guide
APP=build/DerivedData/Build/Products/Debug-iphonesimulator/ArgolisGuide.app
FONT=ArgolisGuide/Resources/Fonts/PlayfairDisplay-Variable.ttf
R=appstore/raw
TOOLS=$(mktemp -d)
swiftc -O -o "$TOOLS/compose" scripts/compose_screenshot.swift

# number | scene | dark | Russian caption | English caption
SHOTS="1|map|0|Весь микенский мир на одной карте|The Mycenaean world on one map
2|mycenae|0|Научные тексты с библиографией|Scholarly texts with sources
3|plan|0|Каждый толос и каждые ворота|Every tomb, every gate
4|visiting|0|Часы работы, билеты и бесплатные дни|Hours, tickets and free days
5|myPlaces|0|Где вы были и куда хотите поехать|Where you’ve been and want to go
6|middleBronze|0|Шкала эпох от бронзы до Византии|From the Bronze Age to Byzantium
7|panoply|0|Музеи Микен, Нафплиона и Аргоса|Museums of Mycenae, Nafplio and Argos
8|route|0|Однодневные маршруты|Day routes
9|syllabary|0|Знаки линейного письма Б|Signs of Linear B
10|mycenae|1|Тёмная тема и работа без сети|Dark mode, works offline"

xcrun simctl boot "$D" 2>/dev/null || true
xcrun simctl bootstatus "$D" -b >/dev/null
xcrun simctl status_bar "$D" override --time "9:41" --batteryState discharging --batteryLevel 100 \
    --cellularBars 4 --wifiBars 3 --operatorName ""
xcrun simctl install "$D" "$APP"
mkdir -p "$R" appstore/screenshots/ru appstore/screenshots/en

for lang in ru en; do
    while IFS='|' read -r number scene dark ru en; do
        if [ "$dark" = 1 ]; then raw="$R/$lang-dark.png"; mode=dark; else raw="$R/$lang-$scene.png"; mode=light; fi
        xcrun simctl ui "$D" appearance "$mode"
        xcrun simctl launch --terminate-running-process "$D" "$B" -AppleLanguages "($lang)" \
            -AppleLocale "${lang}_GR" -screenshot "$scene" >/dev/null
        # Map tiles take longest to arrive.
        case "$scene" in map|plan|middleBronze) sleep 16 ;; *) sleep 8 ;; esac
        xcrun simctl io "$D" screenshot "$raw" >/dev/null 2>&1
        caption=$ru; [ "$lang" = en ] && caption=$en
        "$TOOLS/compose" "$FONT" "$raw" "appstore/screenshots/$lang/$number.png" "$caption" "$dark"
        echo "$lang $number $scene"
    done <<< "$SHOTS"
done
xcrun simctl ui "$D" appearance light
