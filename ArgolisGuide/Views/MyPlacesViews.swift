import SwiftUI

// MARK: - On a site page

/// «Want to visit», «Been here» and «Add to folder» under a site's title.
struct PlaceMarkBar: View {
    @Environment(MyPlaces.self) private var places
    let site: Site
    @State private var choosingFolder = false

    var body: some View {
        let wants = places.wants(site)
        let visitDate = places.visitDate(site)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                MarkButton(title: String(localized: "Want to visit", bundle: .chosen),
                           symbol: wants ? "bookmark.fill" : "bookmark", isOn: wants) {
                    places.toggleWant(site)
                }
                MarkButton(title: String(localized: "Been here", bundle: .chosen),
                           symbol: visitDate == nil ? "checkmark.circle" : "checkmark.circle.fill", isOn: visitDate != nil) {
                    places.toggleVisited(site)
                }
                Button { choosingFolder = true } label: {
                    Image(systemName: "folder.badge.plus")
                        .font(.text(15, relativeTo: .footnote))
                        .foregroundStyle(.primary)
                        .frame(width: 40, height: 36)
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(Text("Add to folder"))
            }
            if let visitDate {
                Text("Been here on \(visitDate.formatted(date: .long, time: .omitted))")
                    .font(.label)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, 20)
        .sensoryFeedback(.selection, trigger: places.revision)
        .sheet(isPresented: $choosingFolder) {
            FolderPicker(site: site)
                .presentationDetents([.medium, .large])
        }
    }
}

/// A capsule toggle in the guide's black-and-white style: outlined when off, filled when on.
private struct MarkButton: View {
    let title: String
    let symbol: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button {
            withAnimation(Theme.spring) { action() }
        } label: {
            Label(title, systemImage: symbol)
                .font(.text(13, relativeTo: .footnote))
                .labelStyle(.titleAndIcon)
                .lineLimit(1)
                .foregroundStyle(isOn ? Color(uiColor: .systemBackground) : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(isOn ? Color.primary : Color.clear))
                .overlay(Capsule().strokeBorder(Color.primary.opacity(isOn ? 0 : 0.3), lineWidth: 1))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Small mark beside a site in lists: a bookmark or a tick.
struct PlaceStatusMark: View {
    @Environment(MyPlaces.self) private var places
    let site: Site

    var body: some View {
        if places.visited(site) {
            Image(systemName: "checkmark.circle.fill")
                .font(.footnote)
                .accessibilityLabel(Text("Been here"))
        } else if places.wants(site) {
            Image(systemName: "bookmark.fill")
                .font(.footnote)
                .accessibilityLabel(Text("Want to visit"))
        }
    }
}

/// Folders with a tick for those that hold this site; a new folder can be made here too.
struct FolderPicker: View {
    @Environment(MyPlaces.self) private var places
    @Environment(\.dismiss) private var dismiss
    let site: Site
    @State private var naming = false
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(places.folders) { folder in
                    Button {
                        withAnimation(Theme.spring) { places.toggle(site, in: folder) }
                    } label: {
                        HStack {
                            Text(folder.name).font(.rowTitle)
                            Spacer()
                            if places.contains(site, in: folder) {
                                Image(systemName: "checkmark").fontWeight(.semibold)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    newName = ""
                    naming = true
                } label: {
                    Label(String(localized: "New folder", bundle: .chosen), systemImage: "folder.badge.plus")
                        .font(.rowTitle)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .displayTitle(String(localized: "Add to folder", bundle: .chosen))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done", bundle: .chosen)) { dismiss() }
                }
            }
            .alert(String(localized: "New folder", bundle: .chosen), isPresented: $naming) {
                TextField(String(localized: "Folder name", bundle: .chosen), text: $newName)
                Button(String(localized: "Create", bundle: .chosen)) {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    let folder = places.createFolder(named: name)
                    places.toggle(site, in: folder)
                }
                Button(String(localized: "Cancel", bundle: .chosen), role: .cancel) {}
            }
        }
        .tint(.primary)
    }
}

// MARK: - The «My places» tab

/// Sites the reader wants to visit and has visited, grouped by region, and their own folders.
struct MyPlacesTab: View {
    enum Part: String, CaseIterable, Identifiable {
        case wanted, visited, folders
        var id: String { rawValue }
        var title: LocalizedStringResource {
            switch self {
            case .wanted: "Want to visit"
            case .visited: "Been here"
            case .folders: "Folders"
            }
        }
    }

    @Environment(SiteStore.self) private var store
    @Environment(MyPlaces.self) private var places
    @SceneStorage("myPlacesPart") private var part = Part.wanted
    @State private var naming = false
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker(String(localized: "My places", bundle: .chosen), selection: $part.animation(Theme.spring)) {
                        ForEach(Part.allCases) { Text($0.title.chosen).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowSeparator(.hidden)
                }
                switch part {
                case .wanted: wanted
                case .visited: visited
                case .folders: folderList
                }
            }
            .listStyle(.plain)
            .overlay { emptyState }
            .displayTitle(String(localized: "My places", bundle: .chosen))
            .toolbar {
                if part == .folders {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { newName = ""; naming = true } label: { Image(systemName: "folder.badge.plus") }
                            .accessibilityLabel(Text("New folder"))
                    }
                }
            }
            .navigationDestination(for: FolderLink.self) { FolderView(folder: $0.folder) }
            .onAppear { if ScreenshotScene.current == .myPlaces { part = .visited } }
            .guideDestinations()
            .alert(String(localized: "New folder", bundle: .chosen), isPresented: $naming) {
                TextField(String(localized: "Folder name", bundle: .chosen), text: $newName)
                Button(String(localized: "Create", bundle: .chosen)) {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty { places.createFolder(named: name) }
                }
                Button(String(localized: "Cancel", bundle: .chosen), role: .cancel) {}
            }
        }
    }

    @ViewBuilder private var wanted: some View {
        ForEach(groups(places.wanted(in: store.sites)), id: \.title) { group in
            Section {
                ForEach(group.sites) { site in
                    NavigationLink(value: site) { SiteListRow(site: site) }
                        .swipeActions {
                            Button(String(localized: "Remove", bundle: .chosen), role: .destructive) {
                                withAnimation(Theme.spring) { places.toggleWant(site) }
                            }
                        }
                }
            } header: { header(group.title, count: group.sites.count, of: nil) }
        }
    }

    @ViewBuilder private var visited: some View {
        let visits = places.visits(in: store.sites)
        if !visits.isEmpty {
            Section {
                Text("Visited \(visits.count) of \(store.sites.count) places")
                    .font(.detail)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }
        }
        ForEach(groups(visits), id: \.title) { group in
            Section {
                ForEach(group.sites) { site in
                    NavigationLink(value: site) {
                        SiteListRow(site: site)
                    }
                    .swipeActions {
                        Button(String(localized: "Remove", bundle: .chosen), role: .destructive) {
                            withAnimation(Theme.spring) { places.toggleVisited(site) }
                        }
                    }
                }
            } header: { header(group.title, count: group.sites.count, of: group.total) }
        }
    }

    @ViewBuilder private var folderList: some View {
        ForEach(places.folders) { folder in
            NavigationLink(value: FolderLink(folder: folder)) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(folder.name).font(.rowTitle)
                    Text("\(folder.siteIDs.count) places")
                        .font(.detail)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
        .onMove { places.moveFolders(from: $0, to: $1) }
        .onDelete { offsets in offsets.map { places.folders[$0] }.forEach(places.delete) }
    }

    @ViewBuilder private var emptyState: some View {
        switch part {
        case .wanted where places.wanted(in: store.sites).isEmpty:
            ContentUnavailableView(String(localized: "Nothing saved yet", bundle: .chosen), systemImage: "bookmark",
                                   description: Text("Tap “Want to visit” on a site’s page."))
        case .visited where places.visits(in: store.sites).isEmpty:
            ContentUnavailableView(String(localized: "No visits yet", bundle: .chosen), systemImage: "checkmark.circle",
                                   description: Text("Tap “Been here” on a site’s page when you visit it."))
        case .folders where places.folders.isEmpty:
            ContentUnavailableView(String(localized: "No folders yet", bundle: .chosen), systemImage: "folder",
                                   description: Text("Make a folder for a trip or a theme, such as “Peloponnese in June” or “Tholoi”."))
        default:
            EmptyView()
        }
    }

    private func header(_ title: String, count: Int, of total: Int?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.sectionTitle).foregroundStyle(.primary)
            Spacer()
            Text(total.map { "\(count) / \($0)" } ?? "\(count)")
                .font(.label)
                .foregroundStyle(.secondary)
        }
        .textCase(nil)
    }

    /// The Argolid first, then the other regions in the guide's order. `total` counts every site
    /// of the region, for «5 / 85».
    private func groups(_ sites: [Site]) -> [(title: String, sites: [Site], total: Int)] {
        func region(_ site: Site) -> Region? { site.region ?? store.parent(of: site)?.region }
        var result: [(String, [Site], Int)] = []
        let argolid = sites.filter { region($0) == nil }
        if !argolid.isEmpty {
            result.append((String(localized: "Argolid", bundle: .chosen), argolid, store.sites.filter { region($0) == nil }.count))
        }
        for item in Region.allCases {
            let inRegion = sites.filter { region($0) == item }
            if !inRegion.isEmpty {
                result.append((String(localized: item.title.chosen), inRegion, store.sites.filter { region($0) == item }.count))
            }
        }
        return result.map { (title: $0.0, sites: $0.1, total: $0.2) }
    }
}

/// Navigation value for a folder; folders are reference types, so they are wrapped by identity.
struct FolderLink: Hashable {
    let folder: PlaceFolder
    static func == (a: FolderLink, b: FolderLink) -> Bool { a.folder === b.folder }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(folder)) }
}

/// One folder: its places in the reader's order, a route through them, rename and delete.
struct FolderView: View {
    @Environment(SiteStore.self) private var store
    @Environment(MyPlaces.self) private var places
    @Environment(\.dismiss) private var dismiss
    let folder: PlaceFolder
    @State private var renaming = false
    @State private var newName = ""
    @State private var confirmingDelete = false

    private var sites: [Site] { folder.siteIDs.compactMap(store.site(id:)) }

    var body: some View {
        List {
            if !sites.isEmpty {
                Section {
                    RouteLinks(stops: sites)
                        .padding(.vertical, 6)
                        .listRowSeparator(.hidden)
                }
            }
            Section {
                ForEach(sites) { site in
                    NavigationLink(value: site) { SiteListRow(site: site) }
                }
                .onMove { places.moveSites(in: folder, from: $0, to: $1) }
                .onDelete { places.removeSites(at: $0, from: folder) }
            }
        }
        .listStyle(.plain)
        .overlay {
            if sites.isEmpty {
                ContentUnavailableView(String(localized: "This folder is empty", bundle: .chosen), systemImage: "folder",
                                       description: Text("Add sites with the folder button on their pages."))
            }
        }
        .displayTitle(folder.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(String(localized: "Rename", bundle: .chosen), systemImage: "pencil") {
                        newName = folder.name
                        renaming = true
                    }
                    Button(String(localized: "Delete folder", bundle: .chosen), systemImage: "trash", role: .destructive) {
                        confirmingDelete = true
                    }
                } label: { Image(systemName: "ellipsis") }
            }
        }
        .alert(String(localized: "Rename", bundle: .chosen), isPresented: $renaming) {
            TextField(String(localized: "Folder name", bundle: .chosen), text: $newName)
            Button(String(localized: "Save", bundle: .chosen)) {
                let name = newName.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { places.rename(folder, to: name) }
            }
            Button(String(localized: "Cancel", bundle: .chosen), role: .cancel) {}
        }
        .confirmationDialog(String(localized: "Delete this folder? The places stay in the guide.", bundle: .chosen),
                            isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button(String(localized: "Delete folder", bundle: .chosen), role: .destructive) {
                places.delete(folder)
                dismiss()
            }
        }
    }
}
