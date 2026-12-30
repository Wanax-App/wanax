import Foundation
import Observation
import SwiftData
import SwiftUI

/// What the reader has marked for one site: wants to visit it, has been there.
///
/// Stored on the device with SwiftData. Every property has a default and nothing is unique, as
/// CloudKit requires, so the same store can later sync through the reader's own iCloud with one
/// setting and no server.
@Model final class PlaceMark {
    var siteID: String = ""
    var wantsToVisit: Bool = false
    var visitedOn: Date? = nil

    init(siteID: String) {
        self.siteID = siteID
    }
}

/// A reader's own folder of sites, such as «Peloponnese in June» or «Tholoi», in their order.
@Model final class PlaceFolder {
    var name: String = ""
    var created: Date = Date()
    var position: Int = 0
    var siteIDs: [String] = []

    init(name: String, position: Int) {
        self.name = name
        self.position = position
    }
}

/// The reader's marks and folders, loaded once and kept in step with the store.
@Observable
final class MyPlaces {
    private let context: ModelContext
    private(set) var marks: [String: PlaceMark] = [:]
    private(set) var folders: [PlaceFolder] = []
    /// Bumped on every change, so the map can recluster when a mark changes.
    private(set) var revision = 0

    init(context: ModelContext) {
        self.context = context
        let stored = (try? context.fetch(FetchDescriptor<PlaceMark>())) ?? []
        marks = Dictionary(stored.map { ($0.siteID, $0) }, uniquingKeysWith: { first, _ in first })
        folders = (try? context.fetch(FetchDescriptor<PlaceFolder>(sortBy: [SortDescriptor(\.position)]))) ?? []
    }

    // MARK: Marks

    func wants(_ site: Site) -> Bool { marks[site.id]?.wantsToVisit == true }
    func visitDate(_ site: Site) -> Date? { marks[site.id]?.visitedOn }
    func visited(_ site: Site) -> Bool { visitDate(site) != nil }

    /// Whether a site stays on the map under the choice made in its layers menu.
    func passes(_ filter: String, _ site: Site) -> Bool {
        switch filter {
        case "wanted": wants(site)
        case "visited": visited(site)
        case "notVisited": !visited(site)
        default: true
        }
    }

    func toggleWant(_ site: Site) {
        let mark = mark(for: site)
        mark.wantsToVisit.toggle()
        changed()
    }

    /// Marks a visit today, or clears it. A visited site no longer waits in «Want to visit».
    func toggleVisited(_ site: Site) {
        let mark = mark(for: site)
        if mark.visitedOn == nil {
            mark.visitedOn = Date()
            mark.wantsToVisit = false
        } else {
            mark.visitedOn = nil
        }
        changed()
    }

    func wanted(in sites: [Site]) -> [Site] { sites.filter(wants) }
    func visits(in sites: [Site]) -> [Site] { sites.filter(visited) }

    // MARK: Folders

    @discardableResult
    func createFolder(named name: String) -> PlaceFolder {
        let folder = PlaceFolder(name: name, position: (folders.map(\.position).max() ?? -1) + 1)
        context.insert(folder)
        folders.append(folder)
        changed()
        return folder
    }

    func rename(_ folder: PlaceFolder, to name: String) {
        folder.name = name
        changed()
    }

    func delete(_ folder: PlaceFolder) {
        context.delete(folder)
        folders.removeAll { $0 === folder }
        changed()
    }

    func moveFolders(from offsets: IndexSet, to destination: Int) {
        folders.move(fromOffsets: offsets, toOffset: destination)
        for (index, folder) in folders.enumerated() { folder.position = index }
        changed()
    }

    func contains(_ site: Site, in folder: PlaceFolder) -> Bool { folder.siteIDs.contains(site.id) }

    func toggle(_ site: Site, in folder: PlaceFolder) {
        if let index = folder.siteIDs.firstIndex(of: site.id) {
            folder.siteIDs.remove(at: index)
        } else {
            folder.siteIDs.append(site.id)
        }
        changed()
    }

    func removeSites(at offsets: IndexSet, from folder: PlaceFolder) {
        folder.siteIDs.remove(atOffsets: offsets)
        changed()
    }

    func moveSites(in folder: PlaceFolder, from offsets: IndexSet, to destination: Int) {
        folder.siteIDs.move(fromOffsets: offsets, toOffset: destination)
        changed()
    }

    // MARK: Store

    private func mark(for site: Site) -> PlaceMark {
        if let mark = marks[site.id] { return mark }
        let mark = PlaceMark(siteID: site.id)
        context.insert(mark)
        marks[site.id] = mark
        return mark
    }

    private func changed() {
        try? context.save()
        revision += 1
    }

    /// The store on the device; in memory only if the file cannot be opened, so the guide still works.
    static func makeContainer() -> ModelContainer {
        let schema = Schema([PlaceMark.self, PlaceFolder.self])
        // Switch to .automatic to sync through the reader's iCloud once the app has the iCloud capability.
        let onDisk = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        if let container = try? ModelContainer(for: schema, configurations: onDisk) { return container }
        return try! ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
    }
}
