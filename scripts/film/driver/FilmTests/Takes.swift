import XCTest

/// The film is one visit to the app: every section is reached the way a reader would reach it, by a tap on a
/// marker, a tab or the back button. It is filmed in three takes that meet on identical, still screens.
///
/// Everything is filmed in slow motion: system animations run ten times slower (scripts/film.sh switches
/// that on), pages are dragged slowly. The cut brings the speed back, so every frame of the film has several
/// recorded ones to choose from, and the pauses of the recorder shrink to nothing.
extension Film {
    var mycenaeGroup: XCUIElement { button("Mycenae and") }
    func button(_ start: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch }
    func tab(_ name: String) { tap(app.tabBars.buttons[name], "tab " + name) }
    func open(_ scene: String?, dark: Bool = false) {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        launch(scene); rest(8)
    }
    /// Drags the page until the heading stands under the bar, as far as the page lets it.
    func scroll(to heading: String) {
        let mark = app.staticTexts[heading].firstMatch
        XCTAssertTrue(mark.waitForExistence(timeout: 5), heading)
        for _ in 0..<8 {
            let away = (mark.frame.minY - 135) / screen.height
            guard away > 0.02 else { return }
            let step = min(0.72, away); drag(y: 0.84, to: 0.84 - step, seconds: max(2.5, 11 * step)); rest(0.3)
        }
    }
    func back() { tap(CGPoint(x: 42, y: 84), "back"); rest(8) }

    /// The map, its periods, a group opened down to a tomb, the tomb's page; then search, the page of Mycenae
    /// with its plan and opening hours, directions; the map again, turning dark; the museums.
    func testAtlas() {
        open("map"); roll("atlas"); rest(0.5)
        pinchOut(seconds: 12); rest(5)
        tap(mycenaeGroup, "group"); rest(12)

        tap(button("Early Bronze Age"), "early"); rest(6)
        drag(x: 0.97, to: 0.03, y: 0.092); rest(0.4); drag(x: 0.9, to: 0.67, y: 0.092, seconds: 4); rest(0.4)   // not past the end: it would spring back
        tap(button("Byzantium"), "byzantium"); rest(6)
        drag(x: 0.2, to: 0.78, y: 0.092, seconds: 8); rest(0.4)
        tap(button("Mycenaean, 1600"), "mycenaean"); rest(6)

        tap(mycenaeGroup, "group 1"); rest(11)
        if mycenaeGroup.exists { tap(mycenaeGroup, "group 2"); rest(11) }
        tap(app.buttons["Grave Circle A"].firstMatch, "pin"); rest(9)
        tap(app.buttons["Want to visit"].firstMatch, "want"); rest(4)
        dragSheet(y: 0.56, to: 0.2, seconds: 3); rest(9)   // let go on the move: the sheet's own spring takes it up
        drag(y: 0.8, to: 0.2); rest(0.5)
        drag(y: 0.64, to: 0.41, seconds: 6); rest(1)                          // from the text: a slow touch on a find below would open it
        dragSheet(y: 0.075, to: 0.9, seconds: 2.5); rest(9)
        shot("after-sheet")

        tab("Sites"); rest(6)
        tap(app.searchFields.firstMatch, "field"); rest(7)
        for c in "mycenae" { let key = app.keys[String(c)]; tap(key.exists ? key : app.keys[String(c).uppercased()], "key \(c)"); rest(0.15) }
        rest(2)
        tap(button("Mycenae,"), "result"); rest(9)
        scroll(to: "Plan"); shot("plan"); rest(1)
        scroll(to: "Visiting"); shot("hours"); rest(1)
        tap(app.buttons["Directions"].firstMatch, "directions"); rest(7)
        tap(CGPoint(x: 60, y: 300), "close"); rest(6)

        tab("Map"); rest(5)
        mark("dark"); XCUIDevice.shared.appearance = .dark; rest(8)
        tab("Museums"); rest(6); cut()
    }

    /// The museums and the reference pages, one after another through the back button and the tabs.
    /// A drag stops short of the end of its page: pulled past it, the page gives way and springs back.
    func testLibrary() {
        open("map", dark: true); app.tabBars.buttons["Museums"].tap(); rest(4)
        roll("library"); rest(0.5)
        tap(button("National Archaeological Museum"), "athens"); rest(8)
        scroll(to: "Exhibits"); shot("exhibits"); rest(1)
        tap(app.staticTexts["The Mask of Agamemnon"].firstMatch, "mask", up: 80); rest(9)
        drag(y: 0.78, to: 0.56, seconds: 8); rest(1); shot("mask")

        tab("Guide"); rest(6)
        tap(button("Mycenae and its tholoi"), "route"); rest(9)
        drag(y: 0.8, to: 0.44); rest(0.5); drag(y: 0.8, to: 0.3); rest(0.5); back()
        tap(app.buttons["Linear B"].firstMatch, "linear b"); rest(8)
        drag(y: 0.82, to: 0.2); rest(0.5); drag(y: 0.82, to: 0.296, seconds: 10); rest(1); shot("signs"); back()
        tap(app.buttons["Chronology"].firstMatch, "chronology"); rest(8)
        drag(y: 0.75, to: 0.615, seconds: 6); rest(1); shot("chronology"); cut()
    }

    /// From the chronology, where the last take ended, to the reader's own places, with a sample trip in them.
    func testPlaces() {
        open("myPlaces", dark: true); back(); app.tabBars.buttons["Guide"].tap(); rest(4)
        tap(app.buttons["Chronology"].firstMatch, "chronology"); rest(8)
        drag(y: 0.75, to: 0.615, seconds: 6); rest(2)
        roll("places"); rest(0.5)
        tab("Sites"); rest(6)
        tap(app.buttons["My places"].firstMatch, "my places"); rest(8)
        tap(app.buttons["Want to visit"].firstMatch, "want"); rest(6)
        tap(app.buttons["Folders"].firstMatch, "folders"); rest(6)
        tap(button("Peloponnese"), "folder"); rest(8); cut()
    }

    /// The launch screen: the logo stands still, only a moment of it is used.
    func testOpen() {
        XCUIDevice.shared.appearance = .light
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_GR"]
        app.terminate(); rest(1); roll("open"); app.launch(); rest(4); cut()
    }
}
