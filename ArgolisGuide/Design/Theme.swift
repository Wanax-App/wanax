import SwiftUI

/// Shared look: system type with Dynamic Type, black and white, no custom chrome.
enum Theme {
    /// Default UI spring: critically damped, no overshoot (apple-design skill).
    static let spring = Animation.spring(response: 0.35, dampingFraction: 1)
}
