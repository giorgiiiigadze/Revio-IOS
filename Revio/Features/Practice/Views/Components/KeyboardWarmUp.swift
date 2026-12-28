import UIKit

/// Loads the system keyboard before it is needed.
/// The first keyboard after launch can hold up the whole app for a moment, which would freeze the slide to a typed exercise.
enum KeyboardWarmUp {
    private static var isDone = false

    static func run() {
        guard !isDone, let window = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        isDone = true
        let field = UITextField()
        window.addSubview(field)
        UIView.performWithoutAnimation {
            // Given up in the same moment, so the keyboard is never seen.
            field.becomeFirstResponder()
            field.resignFirstResponder()
        }
        field.removeFromSuperview()
    }
}
