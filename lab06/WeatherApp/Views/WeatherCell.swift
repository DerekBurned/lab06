import UIKit

/// Table-view cell showing one day's weather summary.
final class WeatherCell: UITableViewCell {

    static let reuseIdentifier = "WeatherCell"

    // MARK: - UI

    private let weatherIconView: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "cloud"))
        iv.tintColor   = .systemBlue
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    private let dateLabel: UILabel = {
        let label = UILabel()
        label.font      = UIFont.systemFont(ofSize: 16, weight: .semibold)
        label.textColor = .label
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let pressureLabel: UILabel = {
        let label = UILabel()
        label.font      = UIFont.systemFont(ofSize: 13, weight: .regular)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let tempLabel: UILabel = {
        let label = UILabel()
        label.font          = UIFont.systemFont(ofSize: 15, weight: .medium)
        label.textColor     = .label
        label.textAlignment = .right
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    // MARK: - Active image download

    private var iconTask: URLSessionDataTask?

    // MARK: - Init

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout

    private func setupUI() {
        accessoryType = .disclosureIndicator

        contentView.addSubview(weatherIconView)
        contentView.addSubview(dateLabel)
        contentView.addSubview(pressureLabel)
        contentView.addSubview(tempLabel)

        NSLayoutConstraint.activate([
            // Icon
            weatherIconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            weatherIconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            weatherIconView.widthAnchor.constraint(equalToConstant: 46),
            weatherIconView.heightAnchor.constraint(equalToConstant: 46),

            // Temperature (right-aligned, fixed width)
            tempLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -36),
            tempLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            tempLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 88),

            // Date
            dateLabel.leadingAnchor.constraint(equalTo: weatherIconView.trailingAnchor, constant: 12),
            dateLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
            dateLabel.trailingAnchor.constraint(lessThanOrEqualTo: tempLabel.leadingAnchor, constant: -8),

            // Pressure
            pressureLabel.leadingAnchor.constraint(equalTo: weatherIconView.trailingAnchor, constant: 12),
            pressureLabel.topAnchor.constraint(equalTo: dateLabel.bottomAnchor, constant: 4),
            pressureLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
            pressureLabel.trailingAnchor.constraint(lessThanOrEqualTo: tempLabel.leadingAnchor, constant: -8)
        ])
    }

    // MARK: - Configure

    func configure(with forecast: DailyForecast) {
        let df = DateFormatter()
        df.dateFormat = "EEEE, dd MMM"
        df.locale = Locale.current
        dateLabel.text = df.string(from: forecast.date)

        let min = Int(forecast.minTemp.rounded())
        let max = Int(forecast.maxTemp.rounded())
        tempLabel.text = "\(min)° / \(max)°C"

        let pressureKey = NSLocalizedString("pressure_label", comment: "")
        pressureLabel.text = "\(pressureKey): \(forecast.pressure) hPa"

        weatherIconView.image = UIImage(systemName: "cloud")
        loadIcon(code: forecast.weatherIcon)
    }

    // MARK: - Icon loading

    private func loadIcon(code: String) {
        iconTask?.cancel()
        guard let url = URL(string: "https://openweathermap.org/img/wn/\(code)@2x.png") else { return }
        iconTask = URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let image = UIImage(data: data) else { return }
            DispatchQueue.main.async { self?.weatherIconView.image = image }
        }
        iconTask?.resume()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        iconTask?.cancel()
        weatherIconView.image = UIImage(systemName: "cloud")
        dateLabel.text    = nil
        pressureLabel.text = nil
        tempLabel.text    = nil
    }
}
