import SwiftUI

struct WeatherDetailView: View {
    let forecast: DayForecast

    private static let titleFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .long
        f.timeStyle = .none
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Icon + description header
                VStack(spacing: 8) {
                    CachedAsyncImage(
                        url: "https://openweathermap.org/img/wn/\(forecast.iconCode)@2x.png"
                    )
                    .frame(width: 100, height: 100)

                    Text(forecast.description.capitalized)
                        .font(.title3.weight(.medium))
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 8)

                // Temperature section
                GroupBox(label: SectionLabel(icon: "thermometer.medium", title: NSLocalizedString("detail_temp_min", comment: ""))) {
                    VStack(spacing: 0) {
                        DetailRow(
                            title: NSLocalizedString("detail_temp_min", comment: ""),
                            value: String(format: "%.1f°C", forecast.tempMin)
                        )
                        DetailRow(
                            title: NSLocalizedString("detail_temp_max", comment: ""),
                            value: String(format: "%.1f°C", forecast.tempMax)
                        )
                        DetailRow(
                            title: NSLocalizedString("detail_feels_like", comment: ""),
                            value: String(format: "%.1f°C", forecast.feelsLike)
                        )
                    }
                }

                // Conditions section
                GroupBox(label: SectionLabel(icon: "wind", title: NSLocalizedString("detail_wind_speed", comment: ""))) {
                    VStack(spacing: 0) {
                        DetailRow(
                            title: NSLocalizedString("detail_humidity", comment: ""),
                            value: "\(forecast.humidity)%"
                        )
                        DetailRow(
                            title: NSLocalizedString("detail_pressure", comment: ""),
                            value: "\(forecast.pressure) hPa"
                        )
                        DetailRow(
                            title: NSLocalizedString("detail_wind_speed", comment: ""),
                            value: String(format: "%.1f m/s", forecast.windSpeed)
                        )
                        DetailRow(
                            title: NSLocalizedString("detail_wind_direction", comment: ""),
                            value: "\(forecast.windDeg)°"
                        )
                    }
                }

                // Sunrise / Sunset section
                if forecast.sunrise != nil || forecast.sunset != nil {
                    GroupBox(label: SectionLabel(icon: "sunrise.fill", title: NSLocalizedString("detail_sunrise", comment: ""))) {
                        VStack(spacing: 0) {
                            if let sunrise = forecast.sunrise {
                                DetailRow(
                                    title: NSLocalizedString("detail_sunrise", comment: ""),
                                    value: Self.timeFormatter.string(from: sunrise)
                                )
                            }
                            if let sunset = forecast.sunset {
                                DetailRow(
                                    title: NSLocalizedString("detail_sunset", comment: ""),
                                    value: Self.timeFormatter.string(from: sunset)
                                )
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(Self.titleFormatter.string(from: forecast.date))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Reusable Components (same pattern as SummaryRow/SectionLabel in IOSLAB4)

private struct DetailRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
        .padding(.vertical, 6)
    }
}

private struct SectionLabel: View {
    let icon: String
    let title: String

    var body: some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
    }
}
