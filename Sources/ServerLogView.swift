import SwiftUI

struct ServerLogView: View {
    @ObservedObject var store: ServerStore
    let server: ServerConfiguration
    @State private var output = ""
    @State private var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(server.name)
                .font(.system(size: 22, weight: .heavy))
                .accessibilityAddTraits(.isHeader)
            if case .failed(let reason) = store.status(for: server.id) {
                Label(reason, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(ToolBoxTheme.accent)
                    .textSelection(.enabled)
            }

            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if let note {
                            Text(note).foregroundStyle(ToolBoxTheme.secondaryText)
                        }
                        if !output.isEmpty {
                            Text(output)
                                .font(.system(.body, design: .monospaced))
                                .textSelection(.enabled)
                        }
                        Color.clear.frame(height: 1).id("end").accessibilityHidden(true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                }
                .onChange(of: output) { _ in reader.scrollTo("end", anchor: .bottom) }
            }
            .background(ToolBoxTheme.surface, in: RoundedRectangle(cornerRadius: 12))

            HStack {
                Spacer()
                Button("Show File") {
                    NSWorkspace.shared.activateFileViewerSelecting([store.logURL(for: server.id)])
                }
                .disabled(server.kind == .builtIn || !FileManager.default.fileExists(atPath: store.logURL(for: server.id).path))
                Button("Refresh", action: load)
                    .disabled(server.kind == .builtIn)
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(output, forType: .string)
                }
                .disabled(output.isEmpty)
            }
            .buttonStyle(ToolBoxButtonStyle(accented: false))
        }
        .padding(20)
        .frame(minWidth: 470, minHeight: 300)
        .foregroundStyle(.white)
        .background(ToolBoxTheme.background)
        .preferredColorScheme(.dark)
        .onAppear(perform: load)
    }

    private func load() {
        output = ""
        if server.kind == .builtIn {
            note = "The built-in server reports startup errors above."
            return
        }

        do {
            let log = try ServerLog.read(from: store.logURL(for: server.id))
            output = log.output
            if output.isEmpty {
                note = "This server has not written any output yet."
            } else {
                note = log.isTruncated ? "Showing the most recent 64 KB. Use Show File for the full log." : nil
            }
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            note = "No log file was created for this server."
        } catch {
            note = "Couldn’t read the log. \(error.localizedDescription)"
        }
    }
}

struct ServerLog {
    let output: String
    let isTruncated: Bool

    static func read(from url: URL) throws -> Self {
        let limit = 64 * 1024
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let size = try file.seekToEnd()
        let isTruncated = size > UInt64(limit)
        try file.seek(toOffset: isTruncated ? size - UInt64(limit) : 0)
        let data = try file.read(upToCount: limit) ?? Data()
        let output = String(decoding: data, as: UTF8.self)
        return Self(output: output, isTruncated: isTruncated)
    }
}
