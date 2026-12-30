#!/bin/bash
# The English promo film: real recordings of the app in the simulator, laid out on a white, then a black page.
#
#   scripts/film.sh shoot [testName…]   records the takes to appstore/raw/film (not in git); all of them by default
#   scripts/film.sh cut                 renders appstore/video/wanax-4k.mp4 and wanax-1080p.mp4 (not in git)
#   scripts/film.sh draft               a quick small render to appstore/video/draft.mp4
#   scripts/film.sh check               looks for places where the page jumps between two pieces
#   scripts/film.sh sound               only the sound again, put to the pictures already rendered
#
# Takes are UI tests in scripts/film/driver: they tap through the app and ask this script to record.
# They are shot in slow motion, with system animations ten times slower, and speeded up again in the cut.
# Order, speed, captions: scripts/film/cut.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
D=${SIMULATOR:-8F47AB90-BDD8-41CE-9A81-D0366073A5C6}
R=appstore/raw/film
mkdir -p "$R" appstore/video

if [ "${1:-}" = shoot ]; then
    shift
    xcrun simctl boot "$D" 2>/dev/null || true
    xcrun simctl bootstatus "$D" -b >/dev/null
    xcrun simctl status_bar "$D" override --time "9:41" --batteryState discharging --batteryLevel 100 \
        --cellularBars 4 --wifiBars 3 --operatorName ""
    # The Debug configuration has the scenes the takes open; optimised, or the app itself stutters.
    xcodebuild -project ArgolisGuide.xcodeproj -scheme ArgolisGuide -destination "id=$D" -derivedDataPath build/Film \
        SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule ENABLE_DEBUG_DYLIB=NO build -quiet
    xcrun simctl install "$D" build/Film/Build/Products/Debug-iphonesimulator/ArgolisGuide.app
    slow() { xcrun simctl spawn "$D" notifyutil -s com.apple.UIKit.SimulatorSlowMotionAnimationState "$1" -p com.apple.UIKit.SimulatorSlowMotionAnimationState >/dev/null; }
    slow 1; trap 'slow 0' EXIT
    SYNC=$(mktemp -d)
    # The recorder: a test writes «start» with the name of a take, later «stop».
    (
        while [ ! -f "$SYNC/quit" ]; do
            if [ -f "$SYNC/start" ]; then
                name=$(cat "$SYNC/start"); rm "$SYNC/start"; rm -f "$SYNC/stop"
                : > "$SYNC/log"; xcrun simctl io "$D" recordVideo --codec=h264 --force "$R/$name.mov" > "$SYNC/log" 2>&1 &
                recorder=$!
                until grep -q "Recording started" "$SYNC/log"; do sleep 0.02; done
                perl -MTime::HiRes=time -e 'printf "%.3f", time' > "$SYNC/on"; mv "$SYNC/on" "$SYNC/$name.on"
                until [ -f "$SYNC/stop" ] || [ -f "$SYNC/quit" ]; do sleep 0.05; done
                rm -f "$SYNC/stop"; sleep 0.3; kill -INT $recorder; wait $recorder || true; touch "$SYNC/$name.off"
            fi
            sleep 0.05
        done
    ) &
    host=$!
    only=(); for t in "$@"; do only+=("-only-testing:FilmTests/Film/$t"); done
    TEST_RUNNER_FILM_SYNC="$SYNC" xcodebuild test -project scripts/film/driver/Driver.xcodeproj -scheme FilmTests \
        -destination "id=$D" -derivedDataPath build/FilmDriver ${only[@]+"${only[@]}"} > build/film.log 2>&1 || true
    grep -E "error:|Test Case.*(passed|failed)" build/film.log || true
    touch "$SYNC/quit"; wait $host
    # When each tap happened, in seconds of its take: handy for choosing the pieces in cut.swift.
    cp "$SYNC"/*.marks "$SYNC"/*.png "$R/" 2>/dev/null || true
    # Where the page really moves in each of them.
    swiftc -O -suppress-warnings -o "$SYNC/fit" scripts/film/fit.swift
    tests=" $* "; fits=()
    for t in Atlas Library Places; do
        if [ $# = 0 ] || [[ "$tests" == *" test$t "* ]]; then "$SYNC/fit" "$R" "$(echo $t | tr A-Z a-z)" & fits+=($!); fi
    done
    for f in ${fits[@]+"${fits[@]}"}; do wait "$f"; done
    exit 0
fi

WORK=$(mktemp -d); V=appstore/video
swiftc -O -suppress-warnings -swift-version 5 -o "$WORK/film" scripts/film/engine.swift scripts/film/cut.swift scripts/film/main.swift
swiftc -O -suppress-warnings -swift-version 5 -o "$WORK/sound" scripts/film/sound.swift
# The sound is made from the same list of scenes as the picture, so it needs no placing by hand.
sound() {
    "$WORK/film" cues "$WORK/cues.json"
    "$WORK/sound" render "$WORK/cues.json" "$V/sound.wav" music
    afconvert -f m4af -d aac -b 256000 -s 0 "$V/sound.wav" "$WORK/sound.m4a"
}
# The silent picture is kept, for changes of sound alone.
picture() { "$WORK/film" "$WORK/$1.mp4" "$2" "$3"; mv "$WORK/$1.mp4" "$V/silent-$1.mp4"; }
both() { rm -f "$WORK/$1.mp4"; "$WORK/sound" mux "$V/silent-$1.mp4" "$WORK/sound.m4a" "$WORK/$1.mp4"; mv "$WORK/$1.mp4" "$V/$1.mp4"; }
case "${1:-}" in
    draft) sound; picture draft 0.25 30; both draft ;;
    cut) sound; picture wanax-4k 1 60 & large=$!; picture wanax-1080p 0.5 60; wait $large; both wanax-4k; both wanax-1080p ;;
    check) "$WORK/film" joins ;;
    sound) sound; both wanax-4k; both wanax-1080p ;;
    *) sed -n 2,14p "$0" ;;
esac
