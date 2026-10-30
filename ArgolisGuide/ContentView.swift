import SwiftUI

/// Prototype switch: three design directions until one is chosen.
/// Pick one with the launch argument `-designDirection maps|catalogue|plan`.
struct ContentView: View {
    enum Direction: String {
        case maps, catalogue, plan
    }

    private var direction: Direction {
        UserDefaults.standard.string(forKey: "designDirection").flatMap(Direction.init) ?? .maps
    }

    var body: some View {
        switch direction {
        case .maps: MapsDirection()
        case .catalogue: CatalogueDirection()
        case .plan: PlanDirection()
        }
    }
}

#Preview {
    ContentView()
        .environment(SiteStore())
}
