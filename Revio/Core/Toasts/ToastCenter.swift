import Foundation
import Observation

/// Holds the toasts waiting to be shown, one at a time.
@MainActor
@Observable
final class ToastCenter {
    private(set) var waiting: [Toast] = []
    /// True while a page that cannot show toasts is on top. They wait until it closes.
    var isCovered = false

    /// A problem stays on screen, so toasts that leave by themselves go ahead of it.
    var current: Toast? {
        waiting.first { !$0.staysUntilDismissed } ?? waiting.first
    }

    func show(_ toast: Toast) {
        if let index = waiting.firstIndex(where: { $0.topic == toast.topic }) {
            waiting[index] = toast
        } else {
            waiting.append(toast)
        }
    }

    func dismiss(_ id: Toast.ID) {
        waiting.removeAll { $0.id == id }
    }

    func dismiss(_ topic: Toast.Topic) {
        waiting.removeAll { $0.topic == topic }
    }
}
