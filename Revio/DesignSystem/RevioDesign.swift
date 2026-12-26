import SwiftUI

/// Shared visual values. Prefer native SwiftUI metrics unless Revio needs a custom treatment.
enum RevioDesign {
    enum Colors {
        static let brand = Color("BlueBase")
        static let brandEdge = Color("BlueDark")
        static let green = Color(red: 0, green: 208.0 / 255, blue: 67.0 / 255)
        static let incorrectAnswerFill = Color(red: 191.0 / 255, green: 36.0 / 255, blue: 29.0 / 255)
        static let incorrectAnswerBorder = Color(red: 1, green: 98.0 / 255, blue: 89.0 / 255)
        static let success = Color(red: 40.0 / 255, green: 204.0 / 255, blue: 87.0 / 255)
        static let successEdge = Color(red: 20.0 / 255, green: 180.0 / 255, blue: 64.0 / 255)
        static let successBackground = Color(red: 1.0 / 255, green: 55.0 / 255, blue: 15.0 / 255)
        static let warning = brand
        static let error = brand
        static let background = Color("AuthBackground")
        static let tabPageBackground = Color("TabPageBackground")
        static let lightProgressTrack = Color(white: 0.90)
        static let exerciseProgressFill = Color(red: 42.0 / 255, green: 230.0 / 255, blue: 107.0 / 255)
        static let exerciseProgressEdge = Color(red: 8.0 / 255, green: 127.0 / 255, blue: 109.0 / 255)
        static let exerciseSessionBackground = tabPageBackground
        static let surface = Color("AuthSurface")
        static let textPrimary = Color.primary
        static let textSecondary = Color.secondary
        static let border = Color("ControlBorder")
        static let focus = Color.primary
        static let action = Color.white
        static let actionEdge = Color(white: 179.0 / 255.0)
        static let onAction = Color.black
    }

    enum Typography {
        static let sectionTitle: Font = Bundle.main.url(forResource: "GeneralSans-Bold", withExtension: "otf") != nil
            ? .custom("GeneralSans-Bold", size: 20, relativeTo: .title3)
            : .title3.bold()
        static let sectionDescription: Font = Bundle.main.url(forResource: "GeneralSans-Medium", withExtension: "otf") != nil
            ? .custom("GeneralSans-Medium", size: 16, relativeTo: .subheadline)
            : .subheadline.weight(.medium)
        static let pageTitle = Font.custom("Sansation-Bold", size: 17, relativeTo: .headline)
        static let authTitle = Font.custom("Sansation-Bold", size: 26, relativeTo: .title2)
        static let authAction = Font.custom("Sansation-Bold", size: 17, relativeTo: .body)
        static let conceptCardAction = Font.custom("Sansation-Bold", size: 16, relativeTo: .subheadline)
        static let authLink = Font.custom("Sansation-Bold", size: 17, relativeTo: .body)
        static let authPrompt = Font.custom("Sansation-Regular", size: 17, relativeTo: .body)
    }

    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 24
        static let section: CGFloat = 32
        static let authTitleBottom: CGFloat = 4
        static let authFooter: CGFloat = 20
    }

    enum Size {
        static let controlMinHeight: CGFloat = 44
        static let buttonMinHeight: CGFloat = 48
        static let buttonDepth: CGFloat = 4
        static let contentMaxWidth: CGFloat = 420
        static let providerIcon: CGFloat = 22
    }

    enum Radius {
        static let input: CGFloat = 8
    }

    enum Border {
        static let standard: CGFloat = 1
        static let focused: CGFloat = 2
    }
}
