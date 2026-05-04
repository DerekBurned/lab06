import Foundation
internal import Combine

// MARK: - WeatherViewModel
// Same pattern as ContactsViewModel in IOSLAB4 — ObservableObject with @Published state.

final class WeatherViewModel: ObservableObject {
    // MARK: - Published State
    @Published var forecasts: [DayForecast] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var cityName: String?

    // Dependency-injected service (protocol, not concrete type)
    private let service: WeatherService

    // MARK: - Init

    init(service: WeatherService) {
        self.service = service
    }

    // MARK: - Validation

    static func validateSearchQuery(_ query: String) -> String? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return NSLocalizedString("validation_empty_search", comment: "")
        }
        if trimmed.count < 2 {
            return NSLocalizedString("validation_too_short", comment: "")
        }
        return nil
    }

    // MARK: - Actions

    func searchWeather(for city: String) {
        if let error = Self.validateSearchQuery(city) {
            self.errorMessage = error
            return
        }

        isLoading = true
        errorMessage = nil

        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)

        service.fetchForecast(for: trimmed) { [weak self] result in
            guard let self = self else { return }
            self.isLoading = false

            switch result {
            case .success(let forecasts):
                self.forecasts = forecasts
                self.cityName = trimmed
                self.errorMessage = nil
            case .failure(let error):
                self.forecasts = []
                self.errorMessage = error.localizedDescription
            }
        }
    }
}
