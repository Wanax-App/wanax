import Network
import Observation

/// Whether the device has a network path, for the offline hint on the map.
@Observable
final class NetworkStatus {
    private(set) var isOnline = true
    private let monitor = NWPathMonitor()

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "NetworkStatus"))
    }

    deinit {
        monitor.cancel()
    }
}
