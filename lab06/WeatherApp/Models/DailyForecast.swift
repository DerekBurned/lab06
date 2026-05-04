import Foundation

// MARK: - Aggregated Daily Forecast

struct DailyForecast {
    let date: Date
    let minTemp: Double
    let maxTemp: Double
    let pressure: Int
    let humidity: Int
    let feelsLike: Double
    let weatherDescription: String
    let weatherIcon: String
    let windSpeed: Double
    let windDeg: Int
    let sunrise: Int       // Unix timestamp
    let sunset: Int        // Unix timestamp
    let timezone: Int      // Offset in seconds from UTC
    let cityName: String

    // MARK: - Computed

    /// Cardinal/intercardinal wind direction abbreviation
    var windDirectionString: String {
        let directions = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let index = Int((Double(windDeg) + 22.5) / 45.0) % 8
        return directions[index]
    }

    // MARK: - Factory

    /// Groups a flat list of 3-hour ForecastItems into daily aggregates.
    static func from(items: [ForecastItem], city: City) -> [DailyForecast] {
        // Group items by calendar date string (first 10 chars of dt_txt: "yyyy-MM-dd")
        var dayGroups: [String: [ForecastItem]] = [:]
        for item in items {
            let key = String(item.dtTxt.prefix(10))
            dayGroups[key, default: []].append(item)
        }

        let sortedKeys = dayGroups.keys.sorted()

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")

        return sortedKeys.compactMap { key -> DailyForecast? in
            guard let dayItems = dayGroups[key], !dayItems.isEmpty else { return nil }

            let date = dateFormatter.date(from: key) ?? Date()
            let minTemp = dayItems.map { $0.main.tempMin }.min() ?? 0
            let maxTemp = dayItems.map { $0.main.tempMax }.max() ?? 0
            let avgPressure = Int(dayItems.map { Double($0.main.pressure) }.reduce(0, +) / Double(dayItems.count))
            let avgHumidity = Int(dayItems.map { Double($0.main.humidity) }.reduce(0, +) / Double(dayItems.count))
            let avgFeelsLike = dayItems.map { $0.main.feelsLike }.reduce(0, +) / Double(dayItems.count)
            let avgWindSpeed = dayItems.map { $0.wind.speed }.reduce(0, +) / Double(dayItems.count)
            let avgWindDeg = Int(dayItems.map { Double($0.wind.deg) }.reduce(0, +) / Double(dayItems.count))

            // Prefer midday reading for the representative weather condition
            let representativeItem =
                dayItems.first(where: { $0.dtTxt.contains("12:00:00") })
                ?? dayItems.first(where: { $0.dtTxt.contains("15:00:00") })
                ?? dayItems[dayItems.count / 2]

            return DailyForecast(
                date: date,
                minTemp: minTemp,
                maxTemp: maxTemp,
                pressure: avgPressure,
                humidity: avgHumidity,
                feelsLike: avgFeelsLike,
                weatherDescription: representativeItem.weather.first?.description ?? "",
                weatherIcon: representativeItem.weather.first?.icon ?? "01d",
                windSpeed: avgWindSpeed,
                windDeg: avgWindDeg,
                sunrise: city.sunrise,
                sunset: city.sunset,
                timezone: city.timezone,
                cityName: city.name
            )
        }
    }
}
