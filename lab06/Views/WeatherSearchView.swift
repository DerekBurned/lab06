import SwiftUI

struct WeatherSearchView: View {
    @EnvironmentObject var viewModel: WeatherViewModel
    @State private var searchText = ""
    @State private var showError = false

    var body: some View {
        List {
            ForEach(viewModel.forecasts) { forecast in
                NavigationLink(value: forecast.id) {
                    WeatherDayRow(forecast: forecast)
                }
            }
        }
        .overlay {
            if viewModel.isLoading {
                ProgressView()
                    .scaleEffect(1.5)
            } else if viewModel.forecasts.isEmpty {
                Text(NSLocalizedString("empty_state", comment: ""))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(32)
            }
        }
        .navigationTitle(
            viewModel.cityName.map {
                String(format: NSLocalizedString("forecast_title_format", comment: ""), $0)
            } ?? NSLocalizedString("app_title", comment: "")
        )
        .searchable(
            text: $searchText,
            prompt: Text(NSLocalizedString("search_placeholder", comment: ""))
        )
        .onSubmit(of: .search) {
            viewModel.searchWeather(for: searchText)
        }
        .navigationDestination(for: UUID.self) { id in
            if let forecast = viewModel.forecasts.first(where: { $0.id == id }) {
                WeatherDetailView(forecast: forecast)
            }
        }
        .onChange(of: viewModel.errorMessage) {
            showError = viewModel.errorMessage != nil
        }
        .alert(
            NSLocalizedString("error_title", comment: ""),
            isPresented: $showError
        ) {
            Button(NSLocalizedString("ok", comment: ""), role: .cancel) {
                viewModel.errorMessage = nil
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
}
