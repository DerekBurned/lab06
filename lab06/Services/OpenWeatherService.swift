import Foundation

// MARK: - Concrete implementation of WeatherService
// Uses native URLSession (no external libraries, as required by the lab).

final class OpenWeatherService: WeatherService {
    private let apiKey   = "afd3fcecd5ce4bc7f5607a2f6cd5bf36"
    private let baseURL  = "https://pro.openweathermap.org/data/2.5/forecast"
    private let iconBase = "https://openweathermap.org/img/wn"
    func fetchForecast(for city: String, completion: @escaping (Result<[DayForecast], WeatherServiceError>) -> Void) {
        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(.apiError(NSLocalizedString("error_empty_query", comment: ""))))
            return
        }
        // HINT 1: Build your URL with URLComponents
           var components = URLComponents(string: baseURL)
           components?.queryItems = [
            URLQueryItem(name: "q",     value: trimmed),
            URLQueryItem(name: "APPID", value: apiKey),
            URLQueryItem(name: "cnt",   value: "56"), 
            URLQueryItem(name: "units", value: "metric"),
            URLQueryItem(name: "lang", value: Locale.current.language.languageCode?.identifier ?? "en")
           ]
        guard let url = components?.url else {
            completion(.failure(.invalidCity))
        return
        }
        
        

        
        completion(.failure(.apiError("Service not implemented yet")))
    }
}
