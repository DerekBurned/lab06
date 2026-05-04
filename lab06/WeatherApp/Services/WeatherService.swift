import Foundation
import UIKit

// MARK: - Weather Error

enum WeatherError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case noData
    case decodingError
    case apiError(String)
    case networkUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return NSLocalizedString("error_invalid_url", comment: "")
        case .invalidResponse:
            return NSLocalizedString("error_invalid_response", comment: "")
        case .noData:
            return NSLocalizedString("error_no_data", comment: "")
        case .decodingError:
            return NSLocalizedString("error_decoding", comment: "")
        case .apiError(let msg):
            return msg
        case .networkUnavailable:
            return NSLocalizedString("error_no_network", comment: "")
        }
    }
}

// MARK: - Weather Service

final class WeatherService {

    static let shared = WeatherService()

    private let apiKey   = "afd3fcecd5ce4bc7f5607a2f6cd5bf36"
    private let baseURL  = "https://pro.openweathermap.org/data/2.5/forecast"
    private let iconBase = "https://openweathermap.org/img/wn"

    private init() {}

    // MARK: - Forecast

    /// Fetches a 7-day daily forecast for the given city.
    /// - Parameters:
    ///   - city:       City name to search (must be non-empty).
    ///   - language:   BCP-47 language code forwarded to the API (e.g. "en", "pl").
    ///   - completion: Called on an arbitrary queue with the result.
    func fetchForecast(
        city: String,
        language: String = "en",
        completion: @escaping (Result<[DailyForecast], WeatherError>) -> Void
    ) {
        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(.apiError(NSLocalizedString("error_empty_query", comment: ""))))
            return
        }

        var components = URLComponents(string: baseURL)
        components?.queryItems = [
            URLQueryItem(name: "q",     value: trimmed),
            URLQueryItem(name: "APPID", value: apiKey),
            URLQueryItem(name: "cnt",   value: "56"),      // 7 days × 8 three-hour slots
            URLQueryItem(name: "lang",  value: language),
            URLQueryItem(name: "units", value: "metric")
        ]

        guard let url = components?.url else {
            completion(.failure(.invalidURL))
            return
        }

        URLSession.shared.dataTask(with: url) { data, response, error in
            if error != nil {
                completion(.failure(.networkUnavailable))
                return
            }

            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(.invalidResponse))
                return
            }

            guard let data = data else {
                completion(.failure(.noData))
                return
            }

            guard httpResponse.statusCode == 200 else {
                let message = (try? JSONDecoder().decode(APIErrorResponse.self, from: data))?.message
                    ?? "HTTP \(httpResponse.statusCode)"
                completion(.failure(.apiError(message)))
                return
            }

            do {
                let response = try JSONDecoder().decode(ForecastResponse.self, from: data)
                let daily = Array(DailyForecast.from(items: response.list, city: response.city).prefix(7))
                completion(.success(daily))
            } catch {
                completion(.failure(.decodingError))
            }
        }.resume()
    }

    // MARK: - Icon

    /// Downloads a weather icon image asynchronously.
    func fetchIcon(code: String, completion: @escaping (UIImage?) -> Void) {
        let urlString = "\(iconBase)/\(code)@2x.png"
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }
        URLSession.shared.dataTask(with: url) { data, _, _ in
            let image = data.flatMap { UIImage(data: $0) }
            completion(image)
        }.resume()
    }
}
