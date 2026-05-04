import SwiftUI

struct WeatherDayRow: View {
    let forecast: DayForecast

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .full
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        HStack(spacing: 12) {
            CachedAsyncImage(
                url: "https://openweathermap.org/img/wn/\(forecast.iconCode)@2x.png"
            )
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(Self.dateFormatter.string(from: forecast.date))
                    .font(.system(size: 16, weight: .semibold))

                Text(String(
                    format: NSLocalizedString("cell_temp_format", comment: ""),
                    forecast.tempMin, forecast.tempMax
                ))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)

                Text(String(
                    format: NSLocalizedString("cell_pressure_format", comment: ""),
                    forecast.pressure
                ))
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}
