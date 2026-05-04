import UIKit

/// Detailed view for a single day's forecast.
final class DetailViewController: UIViewController {

    // MARK: - Data

    private let forecast: DailyForecast

    // MARK: - UI

    private let scrollView: UIScrollView = {
        let sv = UIScrollView()
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    private let contentView: UIView = {
        let v = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()

    private let headerCard: UIView = {
        let v = UIView()
        let gradient = CAGradientLayer()
        gradient.colors = [
            UIColor(red: 0.22, green: 0.46, blue: 0.87, alpha: 1).cgColor,
            UIColor(red: 0.10, green: 0.25, blue: 0.65, alpha: 1).cgColor
        ]
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint   = CGPoint(x: 1, y: 1)
        gradient.cornerRadius = 16
        v.layer.insertSublayer(gradient, at: 0)
        v.layer.cornerRadius = 16
        v.clipsToBounds = true
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()

    private let weatherIconImageView: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "cloud.sun.fill"))
        iv.tintColor    = .white
        iv.contentMode  = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    private let descriptionLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 20, weight: .semibold)
        label.textColor = .white
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let tempRangeLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 32, weight: .bold)
        label.textColor = .white
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let detailStack: UIStackView = {
        let sv = UIStackView()
        sv.axis    = .vertical
        sv.spacing = 12
        sv.translatesAutoresizingMaskIntoConstraints = false
        return sv
    }()

    // MARK: - Init

    init(forecast: DailyForecast) {
        self.forecast = forecast
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        populateContent()
        loadIcon()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Resize gradient in the header card
        if let gradient = headerCard.layer.sublayers?.first as? CAGradientLayer {
            gradient.frame = headerCard.bounds
        }
    }

    // MARK: - Setup

    private func setupUI() {
        view.backgroundColor = .systemGroupedBackground

        let df = DateFormatter()
        df.dateFormat = "EEEE, dd MMMM yyyy"
        df.locale = Locale.current
        title = df.string(from: forecast.date)

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(headerCard)
        headerCard.addSubview(weatherIconImageView)
        headerCard.addSubview(descriptionLabel)
        headerCard.addSubview(tempRangeLabel)
        contentView.addSubview(detailStack)

        let safe = view.safeAreaLayoutGuide

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: safe.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),

            // Header card
            headerCard.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            headerCard.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            headerCard.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            weatherIconImageView.topAnchor.constraint(equalTo: headerCard.topAnchor, constant: 24),
            weatherIconImageView.centerXAnchor.constraint(equalTo: headerCard.centerXAnchor),
            weatherIconImageView.widthAnchor.constraint(equalToConstant: 90),
            weatherIconImageView.heightAnchor.constraint(equalToConstant: 90),

            descriptionLabel.topAnchor.constraint(equalTo: weatherIconImageView.bottomAnchor, constant: 10),
            descriptionLabel.leadingAnchor.constraint(equalTo: headerCard.leadingAnchor, constant: 16),
            descriptionLabel.trailingAnchor.constraint(equalTo: headerCard.trailingAnchor, constant: -16),

            tempRangeLabel.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: 6),
            tempRangeLabel.leadingAnchor.constraint(equalTo: headerCard.leadingAnchor, constant: 16),
            tempRangeLabel.trailingAnchor.constraint(equalTo: headerCard.trailingAnchor, constant: -16),
            tempRangeLabel.bottomAnchor.constraint(equalTo: headerCard.bottomAnchor, constant: -24),

            // Detail rows
            detailStack.topAnchor.constraint(equalTo: headerCard.bottomAnchor, constant: 20),
            detailStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            detailStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            detailStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -24)
        ])
    }

    // MARK: - Content

    private func populateContent() {
        descriptionLabel.text = forecast.weatherDescription.capitalized
        let min = Int(forecast.minTemp.rounded())
        let max = Int(forecast.maxTemp.rounded())
        tempRangeLabel.text = "\(min)° / \(max)°C"

        addRow(
            icon: "thermometer",
            title: NSLocalizedString("detail_feels_like", comment: ""),
            value: "\(Int(forecast.feelsLike.rounded()))°C"
        )
        addRow(
            icon: "humidity.fill",
            title: NSLocalizedString("detail_humidity", comment: ""),
            value: "\(forecast.humidity)%"
        )
        addRow(
            icon: "wind",
            title: NSLocalizedString("detail_wind", comment: ""),
            value: String(format: "%.1f m/s %@", forecast.windSpeed, forecast.windDirectionString)
        )
        addRow(
            icon: "barometer",
            title: NSLocalizedString("detail_pressure", comment: ""),
            value: "\(forecast.pressure) hPa"
        )
        addRow(
            icon: "sunrise.fill",
            title: NSLocalizedString("detail_sunrise", comment: ""),
            value: unixToTime(forecast.sunrise, timezone: forecast.timezone)
        )
        addRow(
            icon: "sunset.fill",
            title: NSLocalizedString("detail_sunset", comment: ""),
            value: unixToTime(forecast.sunset, timezone: forecast.timezone)
        )
    }

    private func addRow(icon: String, title: String, value: String) {
        let container = UIView()
        container.backgroundColor = .secondarySystemGroupedBackground
        container.layer.cornerRadius = 12
        container.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor   = UIColor(red: 0.22, green: 0.46, blue: 0.87, alpha: 1)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text      = title
        titleLabel.font      = UIFont.systemFont(ofSize: 15, weight: .regular)
        titleLabel.textColor = .secondaryLabel
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let valueLabel = UILabel()
        valueLabel.text          = value
        valueLabel.font          = UIFont.systemFont(ofSize: 16, weight: .semibold)
        valueLabel.textColor     = .label
        valueLabel.textAlignment = .right
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(iconView)
        container.addSubview(titleLabel)
        container.addSubview(valueLabel)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            titleLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),

            valueLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            valueLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            valueLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 8),

            container.heightAnchor.constraint(equalToConstant: 58)
        ])

        detailStack.addArrangedSubview(container)
    }

    // MARK: - Icon

    private func loadIcon() {
        WeatherService.shared.fetchIcon(code: forecast.weatherIcon) { [weak self] image in
            DispatchQueue.main.async {
                if let image = image {
                    self?.weatherIconImageView.image = image
                }
            }
        }
    }

    // MARK: - Helpers

    private func unixToTime(_ timestamp: Int, timezone: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.timeZone   = TimeZone(secondsFromGMT: timezone)
        return formatter.string(from: date)
    }
}
