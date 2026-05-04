import Foundation

// MARK: - Weather Service Contract (Protocol)
// Following the same pattern as ContactStore in IOSLAB4 — protocol-based abstraction.

enum WeatherServiceError: Error, LocalizedError {
    case invalidCity
    case networkUnavailable
    case invalidResponse
    case apiError(String)
    case decodingError

    var errorDescription: String? {
        switch self {
        case .invalidCity:
            return NSLocalizedString("error_invalid_city", comment: "City was not found")
        case .networkUnavailable:
            return NSLocalizedString("error_no_internet", comment: "No internet connection")
        case .invalidResponse:
            return NSLocalizedString("error_invalid_response", comment: "Invalid response")
        case .apiError(let message):
            return message
        case .decodingError:
            return NSLocalizedString("error_decoding", comment: "Error decoding")
        }
    }
}

protocol WeatherService {
    func fetchForecast(for city: String, completion: @escaping (Result<[DayForecast], WeatherServiceError>) -> Void)
}
