import SwiftUI

@main
struct lab06App: App {
    @StateObject private var viewModel = WeatherViewModel(service: OpenWeatherService())

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WeatherSearchView()
            }
            .environmentObject(viewModel)
        }
    }
}
