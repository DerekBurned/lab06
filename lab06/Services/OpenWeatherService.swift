import Foundation

// MARK: - Concrete implementation of WeatherService
// Uses native URLSession (no external libraries, as required by the lab).

final class OpenWeatherService: WeatherService {
    private let apiKey  = "afd3fcecd5ce4bc7f5607a2f6cd5bf36"
    private let baseURL = "https://api.openweathermap.org/data/2.5/forecast"

    func fetchForecast(for city: String, completion: @escaping (Result<[DayForecast], WeatherServiceError>) -> Void) {
        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            completion(.failure(.invalidCity))
            return
        }

        var components = URLComponents(string: baseURL)
        components?.queryItems = [
            URLQueryItem(name: "q",     value: trimmed),
            URLQueryItem(name: "appid", value: apiKey),
            URLQueryItem(name: "cnt",   value: "40"),
            URLQueryItem(name: "units", value: "metric"),
        ]

        guard let url = components?.url else {
            completion(.failure(.invalidCity))
            return
        }

        URLSession.shared.dataTask(with: url) { data, response, error in
            if error != nil {
                DispatchQueue.main.async { completion(.failure(.networkUnavailable)) }
                return
            }

            guard let httpResponse = response as? HTTPURLResponse else {
                DispatchQueue.main.async { completion(.failure(.invalidResponse)) }
                return
            }

            guard (200..<300).contains(httpResponse.statusCode) else {
                let failure: WeatherServiceError = httpResponse.statusCode == 404 ? .invalidCity : .invalidResponse
                DispatchQueue.main.async { completion(.failure(failure)) }
                return
            }

            guard let data = data else {
                DispatchQueue.main.async { completion(.failure(.decodingError)) }
                return
            }

            do {
                let decoded = try JSONDecoder().decode(WeatherAPIResponse.self, from: data)
                let forecasts = Self.groupByDay(decoded)
                DispatchQueue.main.async { completion(.success(forecasts)) }
            } catch {
                DispatchQueue.main.async { completion(.failure(.decodingError)) }
            }
        }.resume()
    }

    // Group 3-hour intervals by calendar day; pick the slot closest to noon as representative.
    private static func groupByDay(_ response: WeatherAPIResponse) -> [DayForecast] {
        let calendar = Calendar.current
        let sunrise = response.city.sunrise > 0 ? Date(timeIntervalSince1970: response.city.sunrise) : nil
        let sunset  = response.city.sunset  > 0 ? Date(timeIntervalSince1970: response.city.sunset)  : nil

        var groups: [Date: [ForecastListItem]] = [:]
        for item in response.list {
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: item.dt))
            groups[day, default: []].append(item)
        }

        return groups.map { day, items in
            let noonTimestamp = day.timeIntervalSince1970 + 43_200
            let representative = items.min(by: {
                abs($0.dt - noonTimestamp) < abs($1.dt - noonTimestamp)
            }) ?? items[0]

            return DayForecast(
                date:        day,
                tempMin:     items.map(\.main.tempMin).min() ?? representative.main.temp,
                tempMax:     items.map(\.main.tempMax).max() ?? representative.main.temp,
                feelsLike:   representative.main.feelsLike,
                pressure:    representative.main.pressure,
                humidity:    representative.main.humidity,
                windSpeed:   representative.wind.speed,
                windDeg:     representative.wind.deg,
                description: representative.weather.first?.description ?? "",
                iconCode:    representative.weather.first?.icon ?? "01d",
                sunrise:     sunrise,
                sunset:      sunset
            )
        }
        .sorted { $0.date < $1.date }
    }
}
