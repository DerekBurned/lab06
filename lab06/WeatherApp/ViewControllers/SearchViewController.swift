import UIKit

/// Main screen: city search field + 7-day forecast table.
final class SearchViewController: UIViewController {

    // MARK: - UI Elements

    private let searchTextField: UITextField = {
        let tf = UITextField()
        tf.placeholder      = NSLocalizedString("search_placeholder", comment: "")
        tf.borderStyle      = .roundedRect
        tf.returnKeyType    = .search
        tf.clearButtonMode  = .whileEditing
        tf.font             = UIFont.systemFont(ofSize: 16)
        tf.autocorrectionType     = .no
        tf.autocapitalizationType = .words
        tf.translatesAutoresizingMaskIntoConstraints = false
        return tf
    }()

    private let searchButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle(NSLocalizedString("search_button", comment: ""), for: .normal)
        btn.backgroundColor = UIColor(red: 0.22, green: 0.46, blue: 0.87, alpha: 1)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        btn.layer.cornerRadius = 8
        btn.translatesAutoresizingMaskIntoConstraints = false
        return btn
    }()

    private let cityNameLabel: UILabel = {
        let label = UILabel()
        label.font = UIFont.systemFont(ofSize: 18, weight: .semibold)
        label.textAlignment = .center
        label.textColor = .secondaryLabel
        label.isHidden = true
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private let tableView: UITableView = {
        let tv = UITableView()
        tv.register(WeatherCell.self, forCellReuseIdentifier: WeatherCell.reuseIdentifier)
        tv.rowHeight           = UITableView.automaticDimension
        tv.estimatedRowHeight  = 72
        tv.tableFooterView     = UIView()
        tv.separatorInset      = UIEdgeInsets(top: 0, left: 72, bottom: 0, right: 0)
        tv.translatesAutoresizingMaskIntoConstraints = false
        return tv
    }()

    private let activityIndicator: UIActivityIndicatorView = {
        let ai = UIActivityIndicatorView(style: .large)
        ai.hidesWhenStopped = true
        ai.translatesAutoresizingMaskIntoConstraints = false
        return ai
    }()

    private let emptyStateLabel: UILabel = {
        let label = UILabel()
        label.text          = NSLocalizedString("empty_state_message", comment: "")
        label.font          = UIFont.systemFont(ofSize: 16)
        label.textColor     = .tertiaryLabel
        label.textAlignment = .center
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    // MARK: - State

    private var forecasts: [DailyForecast] = []

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        configureNavigationBar()
        setupUI()
        setupActions()
    }

    // MARK: - Setup

    private func configureNavigationBar() {
        title = NSLocalizedString("app_name", comment: "")
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always
    }

    private func setupUI() {
        view.backgroundColor = .systemBackground

        view.addSubview(searchTextField)
        view.addSubview(searchButton)
        view.addSubview(cityNameLabel)
        view.addSubview(tableView)
        view.addSubview(activityIndicator)
        view.addSubview(emptyStateLabel)

        tableView.delegate   = self
        tableView.dataSource = self
        searchTextField.delegate = self

        let safe = view.safeAreaLayoutGuide

        NSLayoutConstraint.activate([
            // Search row
            searchTextField.topAnchor.constraint(equalTo: safe.topAnchor, constant: 16),
            searchTextField.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            searchTextField.trailingAnchor.constraint(equalTo: searchButton.leadingAnchor, constant: -8),
            searchTextField.heightAnchor.constraint(equalToConstant: 44),

            searchButton.topAnchor.constraint(equalTo: safe.topAnchor, constant: 16),
            searchButton.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            searchButton.heightAnchor.constraint(equalToConstant: 44),
            searchButton.widthAnchor.constraint(equalToConstant: 90),

            // City label
            cityNameLabel.topAnchor.constraint(equalTo: searchTextField.bottomAnchor, constant: 10),
            cityNameLabel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            cityNameLabel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),

            // Table
            tableView.topAnchor.constraint(equalTo: cityNameLabel.bottomAnchor, constant: 6),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            // Spinner
            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor),

            // Empty state
            emptyStateLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyStateLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 60),
            emptyStateLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            emptyStateLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40)
        ])
    }

    private func setupActions() {
        searchButton.addTarget(self, action: #selector(searchTapped), for: .touchUpInside)
    }

    // MARK: - Search

    @objc private func searchTapped() {
        performSearch()
    }

    private func performSearch() {
        let query = searchTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        guard query.count >= 1 else {
            showError(NSLocalizedString("error_empty_query", comment: ""))
            return
        }

        guard NetworkMonitor.shared.isConnected else {
            showError(NSLocalizedString("error_no_network", comment: ""))
            return
        }

        searchTextField.resignFirstResponder()
        setLoading(true)

        // Pass current locale language to get localised weather descriptions
        let lang = Locale.current.language.languageCode?.identifier ?? "en"

        WeatherService.shared.fetchForecast(city: query, language: lang) { [weak self] result in
            DispatchQueue.main.async {
                self?.setLoading(false)
                switch result {
                case .success(let days):
                    self?.forecasts = days
                    self?.tableView.reloadData()
                    self?.cityNameLabel.text = days.first.map { "📍 \($0.cityName)" }
                    self?.cityNameLabel.isHidden = days.isEmpty
                    self?.emptyStateLabel.isHidden = !days.isEmpty

                case .failure(let error):
                    self?.forecasts = []
                    self?.tableView.reloadData()
                    self?.cityNameLabel.isHidden = true
                    self?.emptyStateLabel.isHidden = false
                    self?.showError(error.localizedDescription ?? "")
                }
            }
        }
    }

    // MARK: - Helpers

    private func setLoading(_ loading: Bool) {
        if loading {
            activityIndicator.startAnimating()
            tableView.isHidden      = true
            emptyStateLabel.isHidden = true
        } else {
            activityIndicator.stopAnimating()
            tableView.isHidden = false
        }
        searchButton.isEnabled = !loading
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(
            title:   NSLocalizedString("error_title", comment: ""),
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("ok_button", comment: ""), style: .default))
        present(alert, animated: true)
    }
}

// MARK: - UITableViewDataSource

extension SearchViewController: UITableViewDataSource {

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return forecasts.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: WeatherCell.reuseIdentifier,
            for: indexPath
        ) as? WeatherCell else {
            return UITableViewCell()
        }
        cell.configure(with: forecasts[indexPath.row])
        return cell
    }
}

// MARK: - UITableViewDelegate

extension SearchViewController: UITableViewDelegate {

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let detailVC = DetailViewController(forecast: forecasts[indexPath.row])
        navigationController?.pushViewController(detailVC, animated: true)
    }
}

// MARK: - UITextFieldDelegate

extension SearchViewController: UITextFieldDelegate {

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        performSearch()
        return true
    }
}
