import Darwin
import Foundation

// Each command has its own process group so stop also reaches child processes.
final class ServerProcess {
    enum Exit {
        case code(Int32)
        case signal(Int32)
        case unknown
    }

    private let pid: pid_t
    private let exitSource: DispatchSourceProcess
    private let onExit: (Exit) -> Void
    private var forceStopTask: DispatchWorkItem?

    init(configuration: ServerConfiguration, logURL: URL, onExit: @escaping (Exit) -> Void) throws {
        self.onExit = onExit
        pid = try Self.spawn(configuration: configuration, logURL: logURL)
        exitSource = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)
        exitSource.setEventHandler { [weak self] in
            guard let self, self.forceStopTask == nil else { return }
            self.collectExit()
        }
        exitSource.activate()
    }

    func stop() {
        guard forceStopTask == nil else { return }
        kill(-pid, SIGTERM)
        let task = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.forceStopTask = nil
            self.collectExit()
        }
        forceStopTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(1), execute: task)
    }

    private func collectExit() {
        // Keep the leader unreaped until after signaling its process group.
        kill(-pid, SIGKILL)
        var status: Int32 = 0
        var result: pid_t
        repeat {
            result = waitpid(pid, &status, WNOHANG)
        } while result == -1 && errno == EINTR
        guard result != 0 else { return }
        exitSource.cancel()
        guard result == pid else {
            onExit(.unknown)
            return
        }
        // Darwin's wait status stores the signal in the low seven bits and the
        // exit code in the next byte. Only terminal events are collected here.
        let signal = status & 0x7f
        let code = (status >> 8) & 0xff
        onExit(signal == 0 ? .code(code) : .signal(signal))
    }

    private static func spawn(configuration: ServerConfiguration, logURL: URL) throws -> pid_t {
        try FileManager.default.createDirectory(at: logURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])

        var actions: posix_spawn_file_actions_t?
        try check(posix_spawn_file_actions_init(&actions))
        defer { posix_spawn_file_actions_destroy(&actions) }
        try check(posix_spawn_file_actions_addopen(&actions, STDIN_FILENO, "/dev/null", O_RDONLY, 0))
        try check(posix_spawn_file_actions_addopen(
            &actions, STDOUT_FILENO, logURL.path, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW, 0o600
        ))
        try check(posix_spawn_file_actions_adddup2(&actions, STDOUT_FILENO, STDERR_FILENO))

        var attributes: posix_spawnattr_t?
        try check(posix_spawnattr_init(&attributes))
        defer { posix_spawnattr_destroy(&attributes) }
        try check(posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP)))
        try check(posix_spawnattr_setpgroup(&attributes, 0))

        // Pass the folder as data and evaluate only the command entered by the user.
        let shell = "/bin/zsh"
        let script = """
            export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
            printf '\n[%s] ToolBox starting command\n' "$(/bin/date '+%Y-%m-%d %H:%M:%S %z')"
            cd -- "$1" || exit 1
            eval "$2"
            """
        let arguments = [shell, "-lc", script, "ToolBox", configuration.workingDirectory, configuration.command]
        var argv = arguments.map { strdup($0) }
        var envp = ProcessInfo.processInfo.environment.map { strdup("\($0.key)=\($0.value)") }
        defer {
            argv.forEach { free($0) }
            envp.forEach { free($0) }
        }
        guard argv.allSatisfy({ $0 != nil }), envp.allSatisfy({ $0 != nil }) else { throw POSIXError(.ENOMEM) }
        argv.append(nil)
        envp.append(nil)

        var pid: pid_t = 0
        try check(posix_spawn(&pid, shell, &actions, &attributes, &argv, &envp))
        return pid
    }

    private static func check(_ code: Int32) throws {
        guard code == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(code)) }
    }
}
