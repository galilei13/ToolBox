import AppKit
import Combine

final class ServerStore: ObservableObject {
    enum Status: Equatable {
        case stopped
        case starting
        case running
        case stopping
        case failed(String)

        var title: String {
            switch self {
            case .stopped: return "Stopped"
            case .starting: return "Starting…"
            case .running: return "Running"
            case .stopping: return "Stopping…"
            case .failed(let reason): return reason
            }
        }

        var canStop: Bool { self == .starting || self == .running }

        var hasFailed: Bool {
            if case .failed = self { return true }
            return false
        }
    }

    @Published private(set) var servers: [ServerConfiguration]
    @Published private var statuses: [UUID: Status] = [:]
    private let defaults: UserDefaults
    private let storageKey = "ServerConfigurations"
    private let logDirectory: URL
    private var builtIn: LocalServer?
    private var commands: [UUID: ServerProcess] = [:]
    private var shutdownCompletion: (() -> Void)?

    init(
        defaults: UserDefaults = .standard,
        logDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/ToolBox", isDirectory: true)
    ) {
        self.defaults = defaults
        self.logDirectory = logDirectory
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([ServerConfiguration].self, from: data) {
            servers = saved
        } else {
            let initial = [ServerConfiguration.builtIn]
            servers = initial
            persist(initial)
        }
    }

    func status(for id: UUID) -> Status {
        statuses[id] ?? .stopped
    }

    func save(_ server: ServerConfiguration) {
        var updated = servers
        if let index = updated.firstIndex(where: { $0.id == server.id }) {
            updated[index] = server
        } else {
            updated.append(server)
        }
        persist(updated)
    }

    func remove(_ server: ServerConfiguration) {
        stop(server.id)
        persist(servers.filter { $0.id != server.id })
        statuses.removeValue(forKey: server.id)
    }

    private func persist(_ configurations: [ServerConfiguration]) {
        do {
            defaults.set(try JSONEncoder().encode(configurations), forKey: storageKey)
            servers = configurations
        } catch {
            NSLog("ToolBox could not save server settings: %@", error.localizedDescription)
        }
    }

    func startAtLogin() {
        for server in servers where server.startsAtLogin {
            start(server)
        }
    }

    func toggle(_ server: ServerConfiguration) {
        if status(for: server.id).canStop {
            stop(server.id)
        } else {
            start(server)
        }
    }

    func logURL(for id: UUID) -> URL {
        logDirectory.appendingPathComponent(id.uuidString + ".log")
    }

    func prepareToQuit(completion: @escaping () -> Void) -> Bool {
        builtIn?.stop()
        builtIn = nil
        guard !commands.isEmpty else { return false }
        shutdownCompletion = completion
        for id in Array(commands.keys) {
            stop(id)
        }
        return true
    }

    private func start(_ server: ServerConfiguration) {
        guard shutdownCompletion == nil, !status(for: server.id).canStop,
              status(for: server.id) != .stopping else { return }
        let id = server.id

        if server.kind == .builtIn {
            guard builtIn == nil else { return }
            let listener = LocalServer()
            builtIn = listener
            listener.onStateChange = { [weak self] state in
                switch state {
                case .starting: self?.statuses[id] = .starting
                case .ready: self?.statuses[id] = .running
                case .failed(let reason):
                    self?.statuses[id] = .failed(reason)
                    self?.builtIn = nil
                }
            }
            listener.start()
            return
        }

        guard commands[id] == nil else { return }
        statuses[id] = .starting
        do {
            commands[id] = try ServerProcess(configuration: server, logURL: logURL(for: id)) { [weak self] result in
                self?.commandExited(id, result: result)
            }
            statuses[id] = .running
        } catch {
            statuses[id] = .failed(error.localizedDescription)
        }
    }

    private func stop(_ id: UUID) {
        if let process = commands[id] {
            statuses[id] = .stopping
            process.stop()
        } else if servers.contains(where: { $0.id == id && $0.kind == .builtIn }) {
            builtIn?.stop()
            builtIn = nil
            statuses[id] = .stopped
        }
    }

    private func commandExited(_ id: UUID, result: ServerProcess.Exit) {
        commands.removeValue(forKey: id)
        if servers.contains(where: { $0.id == id }) {
            if status(for: id) == .stopping {
                statuses[id] = .stopped
            } else {
                switch result {
                case .code(0): statuses[id] = .stopped
                case .code(let code): statuses[id] = .failed("Command exited with code \(code).")
                case .signal(let signal): statuses[id] = .failed("Command terminated by signal \(signal).")
                case .unknown: statuses[id] = .failed("Couldn’t determine why the command exited.")
                }
            }
        } else {
            statuses.removeValue(forKey: id)
        }

        if commands.isEmpty, let completion = shutdownCompletion {
            shutdownCompletion = nil
            completion()
        }
    }
}
