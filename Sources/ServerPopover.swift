import SwiftUI

struct ServerPopover: View {
    @ObservedObject var store: ServerStore
    @ObservedObject var antiSleep: AntiSleep
    let openSettings: () -> Void
    let openAddress: (URL) -> Void
    let openLog: (ServerConfiguration) -> Void
    let quit: () -> Void

    private let rowSpacing: CGFloat = 9
    private let rowHeight: CGFloat = 50

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("ToolBox")
                .font(.system(size: 20, weight: .heavy))
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: rowSpacing) {
                if store.servers.isEmpty {
                    Text("No servers added.")
                        .font(.system(size: 13))
                        .foregroundStyle(ToolBoxTheme.secondaryText)
                        .frame(maxWidth: .infinity, minHeight: rowHeight)
                } else if store.servers.count > 5 {
                    ScrollView {
                        rows
                    }
                    .frame(height: 5 * rowHeight + 4 * rowSpacing)
                } else {
                    rows
                }
                antiSleepRow
            }

            HStack {
                Button(action: openSettings) {
                    Label("Settings", systemImage: "gearshape")
                }
                .keyboardShortcut(",", modifiers: .command)
                Spacer()
                Button(action: quit) {
                    Label("Quit", systemImage: "power")
                }
                .keyboardShortcut("q", modifiers: .command)
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(ToolBoxTheme.accent)
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: 284)
        .background(ToolBoxTheme.background)
        .preferredColorScheme(.dark)
    }

    private var rows: some View {
        VStack(spacing: rowSpacing) {
            ForEach(store.servers) { server in
                row(server)
            }
        }
    }

    private var antiSleepRow: some View {
        HStack(spacing: 9) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Anti Sleep")
                    .font(.system(size: 14, weight: .semibold))
                if let error = antiSleep.errorMessage {
                    Text(error)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(ToolBoxTheme.accent)
                }
            }
            Spacer()
            let binding = Binding(get: { antiSleep.isEnabled }, set: antiSleep.setEnabled)
            Toggle("Anti Sleep", isOn: binding)
                .toggleStyle(AntiSleepToggleStyle())
                .help(antiSleep.isEnabled ? "Allow normal display and system sleep" : "Keep the display and Mac awake while idle")
        }
        .padding(.horizontal, 10)
        .frame(height: rowHeight)
        .background(ToolBoxTheme.surface, in: RoundedRectangle(cornerRadius: 15))
    }

    private func row(_ server: ServerConfiguration) -> some View {
        let status = store.status(for: server.id)
        let action = status.canStop ? "Stop" : "Start"

        return HStack(spacing: 9) {
            VStack(alignment: .leading, spacing: 2) {
                Text(server.name)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                    .accessibilityValue(status.title)
                if case .failed(let reason) = status {
                    Button { openLog(server) } label: {
                        Label("View Log", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(ToolBoxTheme.accent)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("View log for \(server.name)")
                    .help(reason)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .help("\(server.name) · \(status.title)")

            Button { store.toggle(server) } label: {
                Image(systemName: status.canStop ? "stop" : "play")
                    .font(.system(size: 15, weight: .medium))
            }
            .buttonStyle(ToolBoxButtonStyle(width: 49))
            .disabled(status == .stopping)
            .accessibilityLabel("\(action) \(server.name)")
            .help("\(action) \(server.name)")

            Button {
                if let url = server.browserURL { openAddress(url) }
            } label: {
                Text("OPEN")
                    .font(.system(size: 11, weight: .heavy))
            }
            .buttonStyle(ToolBoxButtonStyle(width: 49))
            .disabled(server.browserURL == nil)
            .accessibilityLabel("Open \(server.name) in browser")
            .help(server.browserURL?.absoluteString ?? "Set a browser address in Settings")
        }
        .padding(.horizontal, 10)
        .frame(height: rowHeight)
        .background(ToolBoxTheme.surface, in: RoundedRectangle(cornerRadius: 15))
    }
}

private struct AntiSleepToggleStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        let track = RoundedRectangle(cornerRadius: 10)
        let tint = ToolBoxTheme.accent
        Button {
            configuration.isOn.toggle()
        } label: {
            Text(isOn ? "ON" : "OFF")
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 27, height: 23)
                .background(Color(red: 0.20, green: 0.19, blue: 0.16), in: RoundedRectangle(cornerRadius: 7))
                .offset(x: isOn ? 8 : -8)
                .frame(width: 43, height: 29)
                .padding(.horizontal, 3)
                .background(isOn ? tint.opacity(0.3) : .black.opacity(0.24), in: track)
                .overlay(track.strokeBorder(isOn ? tint : .white.opacity(0.12), lineWidth: 0.8))
                .contentShape(track)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}
