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
}
