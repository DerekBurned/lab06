import Foundation

// MARK: - Domain Model (what Views/ViewModels use)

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

// MARK: - API Response Models (Codable)
// These map to OpenWeatherMap's "One Call API 3.0" or similar.
// Adjust fields to match whichever API endpoint you choose.

struct WeatherAPIResponse: Codable {
    // TODO: Add fields matching your chosen API response
    // Example for OpenWeatherMap One Call:
    //   let lat: Double
    //   let lon: Double
    //   let daily: [DailyWeather]
    //
    // Example for free 5-day/3h forecast:
    //   let list: [ForecastItem]
    //   let city: City
    //
    // HINT: If using the free tier (api.openweathermap.org/data/2.5/forecast),
    //       you get 3-hour intervals for 5 days. Group them by day and pick
    //       min/max temps per day to build your [DayForecast].
    //
    // HINT: If using One Call API 3.0 (api.openweathermap.org/data/3.0/onecall),
    //       you get daily[] with 8 days directly. Needs a paid plan.
    //
    // HINT: Open-Meteo (api.open-meteo.com) is free, no key needed, gives 7 days.
}

// MARK: - Geocoding Response (to convert city name -> coordinates)

struct GeocodingResponse: Codable {
    // TODO: Map from OpenWeatherMap Geocoding API:
    //   GET http://api.openweathermap.org/geo/1.0/direct?q={city}&limit=1&appid={key}
    //
    // Fields: name, lat, lon, country, state
    //
    // HINT: You may need geocoding if your weather API requires lat/lon instead of city name.
    //       The free 5-day forecast accepts ?q=cityName directly, so geocoding is optional there.
}
