import Foundation

struct PageLoadFailure: Equatable {
    let title: String
    let message: String
    var isOffline = false

    init(_ error: Error) {
        if let api = error as? APIError, api.status >= 500 {
            title = "Server unavailable"
            message = "We’re having trouble connecting to Revio. Please try again in a moment."
        } else if let url = error as? URLError {
            switch url.code {
            case .notConnectedToInternet, .networkConnectionLost:
                title = "Connection interrupted"
                message = "Check your internet connection and try again."
                isOffline = true
            default:
                title = "Server unavailable"
                message = "We couldn’t connect to Revio. Please try again in a moment."
            }
        } else {
            title = "Something went wrong"
            message = learningError(error)
        }
    }
}
