import Foundation
import Network

/// Passes connections on to the demo server until it is stopped. A test can't stop the server itself: it runs on the Mac.
final class Relay: @unchecked Sendable {
    private let server: NWEndpoint
    private let queue = DispatchQueue(label: "relay")
    private var listener: NWListener?
    private var connections: [NWConnection] = []
    /// Requests with any of these in them are cut off instead.
    private let refused: [String]
    /// Any free one at first, and the same one from then on.
    private var port = NWEndpoint.Port.any

    init(to url: URL, refusing refused: [String] = []) {
        self.refused = refused
        server = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: UInt16(url.port!))!)
    }

    var url: URL { URL(string: "http://localhost:\(port.rawValue)")! }

    func start() async throws {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: port)
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] in self?.accept($0) }
        try await listener.reach(.ready) { listener.start(queue: queue) }
        port = listener.port!
        self.listener = listener
    }

    /// From when this returns, connecting is refused.
    func stop() async {
        guard let listener else { return }
        self.listener = nil
        try? await listener.reach(.cancelled) { listener.cancel() }
        queue.sync {
            connections.forEach { $0.forceCancel() }
            connections = []
        }
    }

    private func accept(_ app: NWConnection) {
        let server = NWConnection(to: server, using: .tcp)
        connections += [app, server]
        pass(from: app, to: server)
        pass(from: server, to: app)
        app.start(queue: queue)
        server.start(queue: queue)
    }

    private func pass(from: NWConnection, to: NWConnection) {
        from.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [self] data, _, isComplete, error in
            if let data, refused.contains(where: String(decoding: data, as: UTF8.self).contains) {
                from.cancel()
                to.cancel()
                return
            }
            if let data { to.send(content: data, completion: .contentProcessed { _ in }) }
            if isComplete || error != nil {
                from.cancel()
                // Sends what is still waiting first.
                to.cancel()
            } else {
                pass(from: from, to: to)
            }
        }
    }
}

private extension NWListener {
    func reach(_ wanted: State, after action: () -> Void) async throws {
        let states = AsyncThrowingStream<State, any Error> { states in
            stateUpdateHandler = { state in
                if case .failed(let error) = state { states.finish(throwing: error) } else { states.yield(state) }
            }
        }
        action()
        for try await state in states where state == wanted { return }
    }
}
