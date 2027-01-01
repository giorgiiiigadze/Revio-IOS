import Foundation

/// What tapping a toast's button does.
enum ToastAction: Equatable {
    case openLearn
    case review(RecallScope)
    case retryRefresh
}

/// A short message about something the current page does not already show.
struct Toast: Identifiable, Equatable {
    enum Kind { case success, problem, info }

    /// Groups toasts about the same thing. A newer one replaces the older one.
    enum Topic: Equatable { case notes, exercises, brain, deletion, review, refresh }

    enum Icon: Equatable {
        case symbol(String)
        case brain
    }

    struct Button: Equatable {
        let title: String
        let action: ToastAction
    }

    let id = UUID()
    let topic: Topic
    let kind: Kind
    let icon: Icon
    let title: String
    var button: Button?

    /// Problems wait for the user. Everything else leaves by itself.
    var staysUntilDismissed: Bool { kind == .problem }

    static func conceptsReady(_ count: Int) -> Toast {
        Toast(topic: .notes, kind: .success, icon: .symbol("book.fill"),
              title: count == 1 ? "1 new concept ready" : "\(count) new concepts ready",
              button: Button(title: "View", action: .openLearn))
    }

    static var notesFailed: Toast {
        Toast(topic: .notes, kind: .problem, icon: .symbol("exclamationmark.circle.fill"),
              title: "Couldn’t process your notes", button: Button(title: "View", action: .openLearn))
    }

    static var exercisesReady: Toast {
        Toast(topic: .exercises, kind: .success, icon: .symbol("rectangle.stack.fill.badge.plus"),
              title: "More exercises are ready")
    }

    static func levelReached(_ level: Int) -> Toast {
        Toast(topic: .brain, kind: .success, icon: .brain, title: "You reached level \(level)!")
    }

    static var conceptDeleted: Toast {
        Toast(topic: .deletion, kind: .info, icon: .symbol("trash.fill"), title: "Concept deleted")
    }

    /// Nil when nothing is due.
    static func reviewsDue(_ concepts: [DueConcept]) -> Toast? {
        guard let first = concepts.first else { return nil }
        let isSingle = concepts.count == 1
        return Toast(topic: .review, kind: .info, icon: .symbol("clock.fill"),
                     title: isSingle ? "\(first.title) is due" : "\(concepts.count) reviews are due",
                     button: Button(title: "Review", action: .review(isSingle ? .concept(first.id) : .all)))
    }

    static var offline: Toast {
        Toast(topic: .refresh, kind: .problem, icon: .symbol("wifi.slash"), title: "You’re offline")
    }

    static func refreshFailed(_ title: String) -> Toast {
        Toast(topic: .refresh, kind: .problem, icon: .symbol("exclamationmark.circle.fill"),
              title: title, button: Button(title: "Retry", action: .retryRefresh))
    }
}

struct DueConcept: Equatable {
    let id: UUID
    let title: String
}
