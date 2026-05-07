import Foundation

// MARK: - Domain Model

struct DayForecast: Identifiable {
    let id = UUID()
    let date: Date
    let tempMin: Double
    let tempMax: Double
    let feelsLike: Double
    let pressure: Int
    let humidity: Int
    let windSpeed: Double
    let windDeg: Int
    let description: String
    let iconCode: String
    let sunrise: Date?
    let sunset: Date?
}

// MARK: - API Response Models (OpenWeatherMap 5-day / 3-hour forecast)

struct WeatherAPIResponse: Codable {
    let list: [ForecastListItem]
    let city: ForecastCity
}

struct ForecastListItem: Codable {
    let dt: TimeInterval
    let main: ForecastMain
    let weather: [ForecastWeather]
    let wind: ForecastWind
}

struct ForecastMain: Codable {
    let temp: Double
    let tempMin: Double
    let tempMax: Double
    let feelsLike: Double
    let pressure: Int
    let humidity: Int

    enum CodingKeys: String, CodingKey {
        case temp
        case tempMin = "temp_min"
        case tempMax = "temp_max"
        case feelsLike = "feels_like"
        case pressure
        case humidity
    }
}

struct ForecastWeather: Codable {
    let description: String
    let icon: String
}

struct ForecastWind: Codable {
    let speed: Double
    let deg: Int
}

struct ForecastCity: Codable {
    let name: String
    let sunrise: TimeInterval
    let sunset: TimeInterval
}
