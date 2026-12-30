#!/bin/bash
# Retakes the App Store screenshots in English, Ukrainian and Greek:
#   raw simulator shots   → appstore/raw/<lang>-<scene>-<light|dark>.png (not in git)
#   finished 1320 × 2868  → appstore/screenshots/<lang>/1.png … 10.png
# Build the Debug app for the iPhone 18 Pro Max simulator first (its screen is the 6.9″ size).
# Scenes are opened with the app's -screenshot argument (ArgolisGuide/Design/Screenshots.swift).
#
#   GROUND=white|black   page colour: white with the app in light mode, black with it in dark mode
#   OUT=<folder>         where the finished screenshots go (default appstore/screenshots)
#   SKIP_SHOTS=1         reuse the raw shots, only lay the pages out again
#   SCENES="a b"         shoot only these scenes, keep the other raw shots
#   LANGS="en uk el"     only these languages
set -euo pipefail
cd "$(dirname "$0")/.."
D=${SIMULATOR:-8F47AB90-BDD8-41CE-9A81-D0366073A5C6}
B=app.wanax.guide
APP=build/DerivedData/Build/Products/Debug-iphonesimulator/ArgolisGuide.app
FONT=ArgolisGuide/Resources/Fonts/PlayfairDisplay-Variable.ttf
R=appstore/raw
GROUND=${GROUND:-white}
OUT=${OUT:-appstore/screenshots}
TOOLS=$(mktemp -d)
swiftc -O -o "$TOOLS/compose" scripts/compose_screenshot.swift

# number | scene | other theme (1: the opposite of the page's own)
#        | label, headline, text in English | in Ukrainian | in Greek
SHOTS="1|map|0|Map|The Mycenaean world on one map|215 sites and museums in Greece and Anatolia. Most markers are Linear B signs.|Мапа|Увесь мікенський світ на одній мапі|215 пам’яток і музеїв Греції та Анатолії. Кожна мітка — знак лінійного письма Б.|Χάρτης|Ο μυκηναϊκός κόσμος σε έναν χάρτη|215 μνημεία και μουσεία στην Ελλάδα και την Ανατολία. Κάθε σημάδι είναι σημείο της Γραμμικής Β.
2|mycenae|0|Sites|Scholarly texts with sources|Dates, excavations and links to free copies of the literature.|Пам’ятки|Наукові тексти з бібліографією|Датування, історія розкопок і посилання на відкриті публікації.|Μνημεία|Επιστημονικά κείμενα με πηγές|Χρονολογήσεις, ανασκαφές και σύνδεσμοι προς ελεύθερες εκδόσεις.
3|plan|0|Up close|Every tomb, every gate|Zoom in and a group of markers opens up into tombs, gates and shrines.|Зблизька|Кожен толос і кожна брама|Наблизьте мапу, і група міток розкриється: гробниці, брами та святилища.|Από κοντά|Κάθε τάφος, κάθε πύλη|Μεγεθύνετε και η ομάδα ανοίγει σε τάφους, πύλες και ιερά.
4|visiting|0|Visiting|Opening hours and tickets|By season, with free days. Checked against Hellenic Heritage.|Відвідування|Години роботи та квитки|За сезонами, з безкоштовними днями. Звірено із сайтом Hellenic Heritage.|Επίσκεψη|Ώρες λειτουργίας και εισιτήρια|Ανά εποχή, με τις ημέρες ελεύθερης εισόδου. Έλεγχος με το Hellenic Heritage.
5|myPlaces|0|My places|Where you’ve been and want to go|Marks, your own folders and regions, kept only on your phone.|Мої місця|Де ви були й куди хочете поїхати|Позначки, власні папки та регіони. Усе зберігається лише на телефоні.|Τα μέρη μου|Πού έχετε πάει και πού θέλετε να πάτε|Σημειώσεις, δικοί σας φάκελοι και περιοχές, μόνο στο τηλέφωνό σας.
6|middleBronze|0|Periods|From the Bronze Age to Byzantium|Pick a period and the map keeps only its sites.|Епохи|Від бронзи до Візантії|Виберіть епоху, і на мапі лишаться пам’ятки цього часу.|Εποχές|Από την Εποχή του Χαλκού στο Βυζάντιο|Διαλέξτε εποχή και ο χάρτης κρατά μόνο τα μνημεία της.
7|panoply|0|Museums|Fourteen museums, from Athens to Crete|74 exhibits with their findspots and dates.|Музеї|Чотирнадцять музеїв, від Афін до Криту|74 експонати з місцем знахідки й датуванням.|Μουσεία|Δεκατέσσερα μουσεία, από την Αθήνα έως την Κρήτη|74 εκθέματα με τόπο εύρεσης και χρονολογία.
8|route|0|Routes|Five day routes|Mycenae, Tiryns, Argos, Epidaurus and the Byzantine Argolid.|Маршрути|П’ять маршрутів на день|Мікени, Тірінф, Аргос, Епідавр і візантійська Арголіда.|Διαδρομές|Πέντε ημερήσιες διαδρομές|Μυκήνες, Τίρυνθα, Άργος, Επίδαυρος και η βυζαντινή Αργολίδα.
9|syllabary|0|Reference|The signs of Linear B|Every sign with its sound value and Bennett number.|Довідник|Знаки лінійного письма Б|Кожен знак із читанням і номером за Беннеттом.|Αναφορά|Τα σημεία της Γραμμικής Β|Κάθε σημείο με τη φωνητική αξία και τον αριθμό Bennett.
10|chronology|0|Chronology|Twenty-eight periods, with dates|From the Neolithic to the Ottomans, with separate rows for Crete and the Cyclades.|Хронологія|Шістнадцять періодів із датами|Від неоліту до франків, Венеції та османів, мікенська доба — за фазами.|Χρονολόγιο|Δεκαέξι περίοδοι με χρονολογίες|Από τη Νεολιθική έως τους Φράγκους, τη Βενετία και τους Οθωμανούς, με τις μυκηναϊκές φάσεις αναλυτικά."

LANGS=${LANGS:-en uk el}
if [ "$GROUND" = black ]; then MODES=dark; else MODES=light; fi
for lang in $LANGS; do mkdir -p "$R" "$OUT/$lang"; done
if [ "${SKIP_SHOTS:-0}" != 1 ]; then
    xcrun simctl boot "$D" 2>/dev/null || true
    xcrun simctl bootstatus "$D" -b >/dev/null
    xcrun simctl status_bar "$D" override --time "9:41" --batteryState discharging --batteryLevel 100 \
        --cellularBars 4 --wifiBars 3 --operatorName ""
    xcrun simctl install "$D" "$APP"
    # The first launch after a boot is slow and would be shot with the launch screen still on.
    xcrun simctl launch --terminate-running-process "$D" "$B" -screenshot map >/dev/null
    sleep 10
    scenes=${SCENES:-$(cut -d'|' -f2 <<< "$SHOTS" | sort -u)}
    for lang in $LANGS; do
        for mode in $MODES; do
            xcrun simctl ui "$D" appearance "$mode"
            for scene in $scenes; do
                xcrun simctl launch --terminate-running-process "$D" "$B" -AppleLanguages "($lang)" \
                    -AppleLocale "${lang}_GR" -screenshot "$scene" >/dev/null
                # Map tiles take longest to arrive.
                case "$scene" in map|plan|middleBronze) sleep 16 ;; *) sleep 8 ;; esac
                xcrun simctl io "$D" screenshot "$R/$lang-$scene-$mode.png" >/dev/null 2>&1
                echo "shot $lang $mode $scene"
            done
        done
    done
    xcrun simctl ui "$D" appearance light
fi

black=0; [ "$GROUND" = black ] && black=1
while IFS='|' read -r number scene other en_label en_head en_text uk_label uk_head uk_text el_label el_head el_text; do
    for lang in $LANGS; do
        mode=light; [ "$black" = 1 ] && mode=dark
        if [ "$other" = 1 ]; then [ "$mode" = light ] && mode=dark || mode=light; fi
        l=${lang}_label h=${lang}_head t=${lang}_text; label=${!l} head=${!h} text=${!t}
        "$TOOLS/compose" "$FONT" "$R/$lang-$scene-$mode.png" "$OUT/$lang/$number.png" "$label" "$head" "$text" "$black"
    done
    echo "page $number $scene"
done <<< "$SHOTS"
