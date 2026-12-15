import Foundation
import Network

// Listener and connection callbacks run on the main queue with the app menu.
final class LocalServer {
    enum State {
        case starting
        case ready
        case failed(String)
    }

    private static let host = "127.0.0.1"
    private static let port: NWEndpoint.Port = 5050
    static let address = "\(host):\(port.rawValue)"
    static let url = URL(string: "http://\(address)/")!
    private static let allowedHosts: Set<String> = [host, address, "localhost", "localhost:\(port.rawValue)"]

    private static let headerEnd = Data("\r\n\r\n".utf8)
    private static let lineEnd = Data("\r\n".utf8)
    private static let headerLimit = 8_192
    private static let connectionLimit = 32

    var onStateChange: ((State) -> Void)?

    private var listener: NWListener?
    private var connections: [ObjectIdentifier: NWConnection] = [:]

    func start() {
        guard listener == nil else { return }
        onStateChange?(.starting)

        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: Self.port)

        do {
            let listener = try NWListener(using: parameters)
            self.listener = listener
            listener.stateUpdateHandler = { [weak self, weak listener] state in
                guard let self, let listener, self.listener === listener else { return }
                switch state {
                case .ready:
                    self.onStateChange?(.ready)
                case .failed(let error), .waiting(let error):
                    self.stop()
                    self.report(error)
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self, weak listener] connection in
                guard let self, let listener, self.listener === listener else {
                    connection.cancel()
                    return
                }
                self.accept(connection)
            }
            listener.start(queue: .main)
        } catch {
            report(error)
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        for connection in connections.values {
            connection.cancel()
        }
        connections.removeAll()
    }

    private func report(_ error: Error) {
        if let networkError = error as? NWError, networkError == .posix(.EADDRINUSE) {
            onStateChange?(.failed("Port \(Self.port.rawValue) is in use"))
        } else {
            onStateChange?(.failed(error.localizedDescription))
        }
    }

    private func accept(_ connection: NWConnection) {
        guard connections.count < Self.connectionLimit else {
            connection.cancel()
            return
        }

        let id = ObjectIdentifier(connection)
        connections[id] = connection
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection else { return }
            switch state {
            case .failed, .waiting, .cancelled:
                self.close(connection)
            default:
                break
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(5)) { [weak self, weak connection] in
            guard let self, let connection else { return }
            self.close(connection)
        }

        connection.start(queue: .main)
        receive(from: connection, buffer: Data())
    }

    private func close(_ connection: NWConnection) {
        guard connections.removeValue(forKey: ObjectIdentifier(connection)) != nil else { return }
        connection.cancel()
    }

    private func receive(from connection: NWConnection, buffer: Data) {
        let remaining = Self.headerLimit - buffer.count
        connection.receive(minimumIncompleteLength: 1, maximumLength: remaining) {
            [weak self, weak connection] data, _, isComplete, error in
            guard let self, let connection,
                  self.connections[ObjectIdentifier(connection)] != nil else { return }
            var request = buffer
            if let data { request.append(data) }

            if error != nil {
                self.close(connection)
            } else if let headerEnd = request.range(of: Self.headerEnd) {
                self.respond(to: connection, headers: request[..<headerEnd.upperBound])
            } else if request.count == Self.headerLimit {
                self.send(to: connection, status: "431 Request Header Fields Too Large", body: "Headers too large.\n")
            } else if isComplete {
                self.close(connection)
            } else {
                self.receive(from: connection, buffer: request)
            }
        }
    }

    private func respond(to connection: NWConnection, headers: Data) {
        guard let lineEnd = headers.range(of: Self.lineEnd),
              let line = String(data: headers[..<lineEnd.lowerBound], encoding: .ascii) else {
            send(to: connection, status: "400 Bad Request", body: "Bad request.\n")
            return
        }

        let fields = line.split(separator: " ", omittingEmptySubsequences: false)
        guard fields.count == 3, fields[2] == "HTTP/1.1" || fields[2] == "HTTP/1.0",
              fields[1].hasPrefix("/") else {
            send(to: connection, status: "400 Bad Request", body: "Bad request.\n")
            return
        }

        let method = fields[0]
        let hostHeaders = String(decoding: headers, as: UTF8.self)
            .components(separatedBy: "\r\n")
            .dropFirst()
            .compactMap { line -> String? in
                let pair = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
                guard pair.count == 2, pair[0].lowercased() == "host" else { return nil }
                return pair[1].trimmingCharacters(in: .whitespaces).lowercased()
            }
        let hasValidHost = hostHeaders.count == 1 && Self.allowedHosts.contains(hostHeaders[0])
        guard hasValidHost || (hostHeaders.isEmpty && fields[2] == "HTTP/1.0") else {
            send(to: connection, status: "421 Misdirected Request", body: "Local address required.\n",
                 includeBody: method != "HEAD")
            return
        }

        guard method == "GET" || method == "HEAD" else {
            send(to: connection, status: "405 Method Not Allowed", body: "Method not allowed.\n",
                 extraHeaders: "Allow: GET, HEAD\r\n")
            return
        }

        let path = fields[1].prefix { $0 != "?" }
        switch path {
        case "/":
            send(to: connection, status: "200 OK", body: "ToolBox is running.\n", includeBody: method == "GET")
        default:
            send(to: connection, status: "404 Not Found", body: "Not found.\n", includeBody: method == "GET")
        }
    }

    private func send(to connection: NWConnection, status: String, body: String, includeBody: Bool = true,
                      extraHeaders: String = "") {
        let headers = "HTTP/1.1 \(status)\r\n"
            + "Content-Type: text/plain; charset=utf-8\r\n"
            + "Cache-Control: no-store\r\n"
            + "Content-Length: \(body.utf8.count)\r\n"
            + "Connection: close\r\n"
            + extraHeaders + "\r\n"
        let response = Data((headers + (includeBody ? body : "")).utf8)
        connection.send(content: response, completion: .contentProcessed { [weak self, weak connection] _ in
            guard let self, let connection else { return }
            self.close(connection)
        })
    }
}
