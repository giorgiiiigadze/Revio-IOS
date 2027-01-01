import SwiftUI

// Stable badge colors shared by covers, badges, and exercise actions.
enum RevioBadgePalette: String, CaseIterable {
    case blue = "Blue"

    case coral = "Coral"
    case purple = "Purple"
    case cyan = "Cyan"

    static func forConcept(at index: Int) -> Self {
        allCases[index % allCases.count]
    }

    var base: Color { Color(rawValue + "Soft") }
    var dark: Color { Color(rawValue + "Strong") }
    var foreground: Color { .black }
    /// Small text on the page. The brand blue is too dark to read there in dark mode.
    var text: Color { self == .blue ? Color("BlueText") : base }
    /// The light at the bottom of a page. Blue's edge color is too dark to glow.
    var glow: Color { self == .blue ? base : dark }
}
