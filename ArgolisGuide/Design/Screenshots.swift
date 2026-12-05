import SwiftUI

/// App Store screenshots: launching with `-screenshot <scene>` opens one screen directly.
/// Debug builds only; release builds always start on the map.
enum ScreenshotScene: String {
    case map, mycenae, plan, middleBronze, panoply, route, syllabary

    static let current: ScreenshotScene? = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-screenshot"), index + 1 < arguments.count else { return nil }
        return ScreenshotScene(rawValue: arguments[index + 1])
        #else
        return nil
        #endif
    }()

    /// The tab the scene lives in, in the order of `GuideView`.
    var tab: Int {
        switch self {
        case .map, .plan, .middleBronze: 0
        case .mycenae: 1
        case .panoply: 2
        case .route, .syllabary: 3
        }
    }
}

/// Reference pages that a screenshot scene opens by value.
enum ReferencePage: Hashable {
    case syllabary
}
