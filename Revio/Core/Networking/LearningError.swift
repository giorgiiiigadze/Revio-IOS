import Foundation

func learningError(_ error: Error) -> String {
    if let api = error as? APIError { return api.message }
    if let url = error as? URLError {
        switch url.code {
        case .timedOut: return "The request timed out. Check the current status before trying again."
        case .notConnectedToInternet, .networkConnectionLost: return "Connection interrupted. Check your internet connection."
        case .cancelled: return "The request was interrupted. Check the current status."
        default: return "Could not connect to the server. Please try again."
        }
    }
    return "The server response could not be read. Please try again."
}
