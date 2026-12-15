import Foundation

struct ServerConfiguration: Codable, Equatable, Identifiable {
    enum Kind: String, Codable {
        case command
        case builtIn
    }

    var id = UUID()
    var kind: Kind = .command
    var name = ""
    var command = ""
    var directory = ""
    var address = "http://127.0.0.1:8000"
    var startsAtLogin = true

    static var builtIn: Self {
        Self(kind: .builtIn, name: "ToolBox Local", address: LocalServer.url.absoluteString)
    }

    var browserURL: URL? {
        if kind == .builtIn { return LocalServer.url }
        guard let url = URL(string: address),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    var workingDirectory: String {
        directory.isEmpty ? NSHomeDirectory() : (directory as NSString).expandingTildeInPath
    }

    var validationError: String? {
        if name.isEmpty { return "Enter a name for this server." }
        guard kind == .command else { return nil }
        if command.isEmpty { return "Enter the command that starts this server." }
        if !workingDirectory.hasPrefix("/") { return "Enter an absolute folder path or one beginning with ~/." }
        if browserURL == nil { return "Enter a full HTTP or HTTPS address, including the port if required." }
        return nil
    }

    mutating func trimFields() {
        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        command = command.trimmingCharacters(in: .whitespacesAndNewlines)
        directory = directory.trimmingCharacters(in: .whitespacesAndNewlines)
        address = address.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
