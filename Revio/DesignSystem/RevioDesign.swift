import SwiftUI

/// Shared visual values. Prefer native SwiftUI metrics unless Revio needs a custom treatment.
enum RevioDesign {
    enum Colors {
        static let brand = Color("BlueBase")
        static let brandEdge = Color("BlueDark")
        static let premiumReviewPalette = [
            Color(red: 116 / 255, green: 146 / 255, blue: 248 / 255),
            Color(red: 192 / 255, green: 142 / 255, blue: 245 / 255),
            Color(red: 239 / 255, green: 138 / 255, blue: 235 / 255),
            Color(red: 241 / 255, green: 160 / 255, blue: 182 / 255),
            Color(red: 247 / 255, green: 203 / 255, blue: 70 / 255)
        ]
        static let incorrectAnswerFill = Color(red: 191.0 / 255, green: 36.0 / 255, blue: 29.0 / 255)
        static let incorrectAnswerBorder = Color(red: 1, green: 98.0 / 255, blue: 89.0 / 255)
        static let correctAnswer = Color("CorrectAnswer")
        static func partialAnswer(for colorScheme: ColorScheme) -> Color {
            colorScheme == .dark ? Color(red: 1, green: 184.0 / 255, blue: 77.0 / 255)
                : Color(red: 157.0 / 255, green: 108.0 / 255, blue: 34.0 / 255)
        }
        static let correctAnswerEdge = Color("CorrectAnswerEdge")
        static let correctAnswerBackground = Color("CorrectAnswerBackground")
        static let xpText = Color("XPText")
        /// The outer colour of the flame artwork.
        static let streak = Color(red: 1, green: 170.0 / 255, blue: 0)
        /// Marks questions that are asked again after a wrong answer.
        static let mistake = Color(red: 1, green: 150.0 / 255, blue: 31.0 / 255)
        static let mistakeEdge = Color(red: 201.0 / 255, green: 104.0 / 255, blue: 8.0 / 255)
        static let warning = Color.orange
        static let error = Color.red
        static let background = Color("AuthBackground")
        static let tabPageBackground = Color("TabPageBackground")
        static let lightProgressTrack = Color(white: 0.90)
        static let exerciseProgressFill = Color(red: 42.0 / 255, green: 230.0 / 255, blue: 107.0 / 255)
        static let exerciseProgressEdge = Color(red: 8.0 / 255, green: 127.0 / 255, blue: 109.0 / 255)
        static let comboFill = Color(red: 1, green: 204.0 / 255, blue: 10.0 / 255)
        static let comboEdge = Color(red: 214.0 / 255, green: 146.0 / 255, blue: 0)
        /// The pale yellow of the combo's lightning.
        static let comboLightning = Color(red: 1, green: 234.0 / 255, blue: 102.0 / 255)
        static let exerciseSessionBackground = Color("PracticeBackground")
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
        /// The question or sentence at the top of an exercise.
        static let exerciseQuestion = Font.custom("Sansation-Bold", size: 22, relativeTo: .title2)
        /// What an answer belongs to, on the same card.
        static let answerTitle = Font.custom("GeneralSans-Bold", size: 17, relativeTo: .body)
        /// A text with blanks in it, below the question.
        static let exercisePassage = Font.custom("GeneralSans-Medium", size: 19, relativeTo: .body)
        static let authAction = Font.custom("Sansation-Bold", size: 17, relativeTo: .body)
        static let conceptCardAction = Font.custom("Sansation-Bold", size: 16, relativeTo: .subheadline)
        static let authLink = Font.custom("Sansation-Bold", size: 17, relativeTo: .body)
        static let authPrompt = Font.custom("Sansation-Regular", size: 17, relativeTo: .body)
        /// Everything the learner picks, builds or types.
        static let answer = Font.custom("GeneralSans-Medium", size: 17, relativeTo: .body)
    }

    /// Every gap and padding. Pick the nearest step instead of a value in between.
    /// Only artwork and positions inside an animation use their own numbers.
    enum Spacing {
        /// Lines of text that belong together.
        static let xSmall: CGFloat = 4
        /// An icon and its text, or tiles in a row.
        static let small: CGFloat = 8
        /// Answers, and other items in a list.
        static let medium: CGFloat = 12
        /// The inside of cards and boxes.
        static let large: CGFloat = 16
        static let xLarge: CGFloat = 20
        static let xxLarge: CGFloat = 24
        /// Between the parts of a page.
        static let section: CGFloat = 32

        /// From the content to the sides of the screen.
        static let page = xLarge
    }

    enum Size {
        static let controlMinHeight: CGFloat = 44
        static let buttonMinHeight: CGFloat = 48
        static let buttonDepth: CGFloat = 4
        static let contentMaxWidth: CGFloat = 420
        static let providerIcon: CGFloat = 22
    }

    /// Every rounded corner that is not a capsule.
    enum Radius {
        /// Text fields, and shapes inside an answer.
        static let small: CGFloat = 8
        /// Word tiles and their container.
        static let tile: CGFloat = 10
        /// Answers and notices.
        static let medium: CGFloat = 12
        /// Banners and bottom panels.
        static let large: CGFloat = 16
        static let xLarge: CGFloat = 20
        /// Concept and profile cards, and other large tiles.
        static let card: CGFloat = 28
        /// Exercise covers and the details card below them.
        static let cover: CGFloat = 44
    }

    enum Border {
        static let standard: CGFloat = 1
        static let focused: CGFloat = 2
    }
}
