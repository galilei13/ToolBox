import SwiftUI

struct ServerSettings: View {
    @ObservedObject var store: ServerStore
    @ObservedObject var login: LoginSettings
    let openLog: (ServerConfiguration) -> Void
    let checkForUpdates: () -> Void
    @State private var draft: ServerConfiguration?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Servers")
                    .font(.system(size: 22, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Check for Updates…", action: checkForUpdates)
                    .buttonStyle(ToolBoxButtonStyle(accented: false))
                Button("Add Server…") { draft = ServerConfiguration() }
                    .buttonStyle(ToolBoxButtonStyle())
                    .keyboardShortcut("n", modifiers: .command)
            }

            if store.servers.isEmpty {
                Text("Add a server to start it from the menu bar.")
                    .foregroundStyle(ToolBoxTheme.secondaryText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 9) {
                        ForEach(store.servers) { server in
                            serverRow(server)
                        }
                    }
                }
            }

            if !store.servers.contains(where: { $0.kind == .builtIn }) {
                Button("Add Built-in Server…") { draft = .builtIn }
                    .buttonStyle(ToolBoxButtonStyle())
            }

            VStack(alignment: .leading, spacing: 6) {
                if login.status == .requiresApproval {
                    Button("Approve ToolBox in Login Items Settings…", action: login.toggle)
                        .buttonStyle(ToolBoxButtonStyle())
                } else {
                    Toggle("Open ToolBox at login", isOn: Binding(get: { login.status == .enabled }, set: { _ in login.toggle() }))
                }
                Text("Only servers with Start at Login enabled start automatically when ToolBox opens.")
                    .font(.footnote)
                    .foregroundStyle(ToolBoxTheme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(ToolBoxTheme.surface, in: RoundedRectangle(cornerRadius: 15))

            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                Text("Version \(version)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(ToolBoxTheme.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(20)
        .frame(width: 570, height: 400)
        .foregroundStyle(.white)
        .tint(ToolBoxTheme.accent)
        .background(ToolBoxTheme.background)
        .preferredColorScheme(.dark)
        .sheet(item: $draft) { configuration in
            ServerEditor(configuration: configuration, isNew: !store.servers.contains(where: { $0.id == configuration.id })) {
                store.save($0)
                draft = nil
            } cancel: {
                draft = nil
            }
        }
    }

    private func serverRow(_ server: ServerConfiguration) -> some View {
        let status = store.status(for: server.id)
        let log = store.logURL(for: server.id)
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(server.name).fontWeight(.semibold).lineLimit(1)
                Text(status.title)
                    .font(.caption)
                    .foregroundStyle(ToolBoxTheme.secondaryText)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(server.browserURL?.absoluteString ?? server.name)

            Toggle("Start at Login", isOn: Binding(get: { server.startsAtLogin }, set: { enabled in
                var server = server
                server.startsAtLogin = enabled
                store.save(server)
            }))
            .accessibilityLabel("Start \(server.name) at login")

            if server.kind == .command {
                Button {
                    openLog(server)
                } label: {
                    Image(systemName: "doc.text")
                }
                .disabled(!FileManager.default.fileExists(atPath: log.path) && !status.hasFailed)
                .help("Open the log for \(server.name)")
                .accessibilityLabel("Open log for \(server.name)")
            }

            Button("Edit…") { draft = server }
                .accessibilityLabel("Edit \(server.name)")

            Button(role: .destructive) {
                store.remove(server)
            } label: {
                Image(systemName: "trash")
            }
            .help("Remove \(server.name)")
            .accessibilityLabel("Remove \(server.name)")
        }
        .buttonStyle(ToolBoxButtonStyle(accented: false))
        .padding(12)
        .background(ToolBoxTheme.surface, in: RoundedRectangle(cornerRadius: 15))
    }
}

private struct ServerEditor: View {
    @State var configuration: ServerConfiguration
    let isNew: Bool
    let save: (ServerConfiguration) -> Void
    let cancel: () -> Void
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(isNew ? "Add Server" : "Edit Server")
                .font(.system(size: 22, weight: .heavy))
                .accessibilityAddTraits(.isHeader)

            field("Name", hint: "This appears in the menu bar list.") {
                TextField("My website", text: $configuration.name)
            }

            if configuration.kind == .command {
                field("Run Command", hint: "Use the same command you run in Terminal and leave it running in the foreground.") {
                    TextField("npm run dev", text: $configuration.command)
                        .font(.system(.body, design: .monospaced))
                }

                field("Project Folder", hint: "ToolBox runs the command from this folder. Leave it empty to use your home folder.") {
                    HStack {
                        TextField("~/Projects/my-website", text: $configuration.directory)
                        Button("Choose…", action: chooseFolder)
                    }
                }

                field("Browser URL", hint: "Use the address and port printed by your server. OPEN uses this address.") {
                    TextField("http://127.0.0.1:8000", text: $configuration.address)
                }
            } else {
                field("Browser URL", hint: "This is the built-in ToolBox status server.") {
                    Text(LocalServer.url.absoluteString)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                }
            }

            Toggle("Start at Login", isOn: $configuration.startsAtLogin)
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancel", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button(isNew ? "Add Server" : "Save", action: submit)
                    .buttonStyle(ToolBoxButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .buttonStyle(ToolBoxButtonStyle(accented: false))
        .padding(22)
        .frame(width: 490)
        .foregroundStyle(.white)
        .tint(ToolBoxTheme.accent)
        .background(ToolBoxTheme.background)
        .preferredColorScheme(.dark)
    }

    private func field<Content: View>(_ title: String, hint: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).fontWeight(.semibold)
            content().accessibilityLabel(title)
            Text(hint).font(.footnote).foregroundStyle(ToolBoxTheme.secondaryText)
        }
    }

    private func submit() {
        configuration.trimFields()
        if let message = configuration.validationError {
            error = message
        } else {
            save(configuration)
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = URL(fileURLWithPath: configuration.workingDirectory)
        if panel.runModal() == .OK, let url = panel.url {
            configuration.directory = url.path
        }
    }
}
