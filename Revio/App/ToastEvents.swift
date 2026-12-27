import SwiftUI

/// Decides when the app's events become toasts.
struct ToastEvents: ViewModifier {
    let toasts: ToastCenter
    let learn: LearnModel
    let homeModel: ExerciseHomeModel
    /// Learn shows its own results, so its toasts are only for people who left the page.
    let isLearnVisible: Bool

    func body(content: Content) -> some View {
        content
            // Runs here rather than in Learn, so it continues after that page closes.
            .task(id: learn.additionalExercisesSourceID) { await learn.waitForAdditionalExercises() }
            .onChange(of: learn.lastOutcome) { _, outcome in
                guard let outcome, !isLearnVisible else { return }
                if let count = outcome.conceptCount {
                    if count > 0 { toasts.show(.conceptsReady(count)) }
                } else {
                    toasts.show(.notesFailed)
                }
            }
            .onChange(of: learn.finishedAdditionalExercises) {
                if !isLearnVisible { toasts.show(.exercisesReady) }
            }
            .onChange(of: isLearnVisible) { _, isVisible in
                if isVisible { toasts.dismiss(.notes) }
            }
            .onChange(of: homeModel.xpTotal) { old, new in
                // The first total to load is not a gain.
                guard let old, let new, XP.filledBrains(total: new) > XP.filledBrains(total: old) else { return }
                toasts.show(.brainFilled)
            }
            .onChange(of: homeModel.newlyDue) { _, concepts in
                if let toast = Toast.reviewsDue(concepts) { toasts.show(toast) }
            }
            .onChange(of: homeModel.dueConceptIDs) { _, due in
                // Nothing left to review, so a waiting reminder is out of date.
                if due.isEmpty { toasts.dismiss(.review) }
            }
            .onChange(of: homeModel.error, initial: true) {
                if let toast = homeModel.refreshFailureToast {
                    toasts.show(toast)
                } else {
                    toasts.dismiss(.refresh)
                }
            }
    }
}

extension ExerciseHomeModel {
    /// Nil before the first load, when a full page explains the failure instead.
    var refreshFailureToast: Toast? {
        guard loaded, let error else { return nil }
        return error.isOffline ? .offline : .refreshFailed(refreshErrorTitle)
    }
}
