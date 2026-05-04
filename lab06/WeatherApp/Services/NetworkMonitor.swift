import Foundation
import Network

/// Continuously monitors network reachability using NWPathMonitor.
/// Access the current status via `NetworkMonitor.shared.isConnected`.
final class NetworkMonitor {

    static let shared = NetworkMonitor()

    private let monitor = NWPathMonitor()
    private let queue   = DispatchQueue(label: "com.weatherapp.networkmonitor", qos: .utility)

    private(set) var isConnected: Bool = true

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            self?.isConnected = (path.status == .satisfied)
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
