import Foundation
import Network
import Combine

final class NetworkMonitor: ObservableObject {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "cu.personal.picta.network")

    @Published private(set) var isConnected = true
    @Published private(set) var interfaceLabel = "Comprobando conexión…"

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isConnected = path.status == .satisfied
                if path.usesInterfaceType(.wifi) {
                    self?.interfaceLabel = "Wi-Fi"
                } else if path.usesInterfaceType(.cellular) {
                    self?.interfaceLabel = "Datos móviles"
                } else if path.status == .satisfied {
                    self?.interfaceLabel = "Red"
                } else {
                    self?.interfaceLabel = "Sin conexión"
                }
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
