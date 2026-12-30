import SwiftData
import SwiftUI

/// App Store screenshots: launching with `-screenshot <scene>` opens one screen directly.
/// Debug builds only; release builds always start on the map.
enum ScreenshotScene: String {
    case map, mycenae, plan, middleBronze, panoply, route, syllabary, chronology, visiting, myPlaces

    static let current: ScreenshotScene? = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-screenshot"), index + 1 < arguments.count else { return nil }
        return ScreenshotScene(rawValue: arguments[index + 1])
        #else
        return nil
        #endif
    }()

    /// The tab the scene lives in, by its value in `GuideView`.
    var tab: Int {
        switch self {
        case .map, .plan, .middleBronze: 0
        case .mycenae, .visiting, .myPlaces: 1
        case .panoply: 2
        case .route, .syllabary, .chronology: 3
        }
    }

    /// Screenshots show the sites as on a May weekday at 11:00 in Greece, so they read «open until 20:00»
    /// whatever the time of the shoot.
    static let demoDate: Date? = {
        guard current != nil else { return nil }
        return VisitInfo.athens.date(from: DateComponents(year: 2027, month: 5, day: 12, hour: 11))
    }()

    /// Screenshots never touch the marks stored in the simulator: they get a store in memory, which
    /// for «My places» holds a sample trip.
    func container() -> ModelContainer {
        let schema = Schema([PlaceMark.self, PlaceFolder.self])
        let container = try! ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
        guard self == .myPlaces else { return container }
        let context = container.mainContext
        let visited = ["mycenae", "tiryns", "midea", "argos", "heraion", "epidaurus", "asine", "lerna", "palamidi",
                       "nafplio-museum", "pylos", "athens-acropolis", "eleusis"]
        let wanted = ["gla", "orchomenos", "thebes-cadmea", "menelaion", "vapheio", "dimini", "phylakopi"]
        for (index, id) in visited.enumerated() {
            let mark = PlaceMark(siteID: id)
            mark.visitedOn = VisitInfo.athens.date(from: DateComponents(year: 2026, month: 5, day: 4 + index / 3))
            context.insert(mark)
        }
        for id in wanted {
            let mark = PlaceMark(siteID: id)
            mark.wantsToVisit = true
            context.insert(mark)
        }
        let spring = LocalizedText(en: "Peloponnese in May", uk: "Пелопоннес у травні", el: "Πελοπόννησος τον Μάιο")
        let autumn = LocalizedText(en: "Boeotia in the autumn", uk: "Беотія восени", el: "Βοιωτία το φθινόπωρο")
        let folders = [(spring.resolved, ["mycenae", "tiryns", "nafplio-museum", "epidaurus", "pylos"]),
                       (autumn.resolved, ["thebes-cadmea", "thebes-museum", "gla", "orchomenos"])]
        for (position, (name, ids)) in folders.enumerated() {
            let folder = PlaceFolder(name: name, position: position)
            folder.siteIDs = ids
            context.insert(folder)
        }
        try? context.save()
        return container
    }
}
