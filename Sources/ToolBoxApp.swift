import AppKit
import Sparkle
import SwiftUI

final class ToolBoxApp: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let store = ServerStore()
    private let login = LoginSettings()
    private let antiSleep = AntiSleep()
    private lazy var updater = SPUStandardUpdaterController(
        startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil
    )
    private let popover = NSPopover()
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var logWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configurePopover()
        // Start Sparkle's scheduler even when Settings is never opened.
        _ = updater
        login.registerOnFirstLaunch()
        store.startAtLogin()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        login.refresh()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        antiSleep.setEnabled(false)
        let isStopping = store.prepareToQuit {
            sender.reply(toApplicationShouldTerminate: true)
        }
        return isStopping ? .terminateLater : .terminateNow
    }

    func popoverDidClose(_ notification: Notification) {
        statusItem.button?.highlight(false)
    }

    private func configurePopover() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let button = statusItem.button
        let image = NSImage(systemSymbolName: "wrench.and.screwdriver", accessibilityDescription: "ToolBox")
        image?.isTemplate = true
        button?.image = image
        button?.toolTip = "ToolBox"
        button?.setAccessibilityLabel("ToolBox")
        button?.target = self
        button?.action = #selector(togglePopover)

        popover.behavior = .transient
        popover.delegate = self
        popover.appearance = NSAppearance(named: .darkAqua)
        popover.contentViewController = NSHostingController(rootView: ServerPopover(
            store: store,
            antiSleep: antiSleep,
            openSettings: { [weak self] in self?.showSettings() },
            openAddress: { [weak self] url in
                self?.popover.performClose(nil)
                NSWorkspace.shared.open(url)
            },
            openLog: { [weak self] server in self?.showLog(for: server) },
            quit: { NSApp.terminate(nil) }
        ))
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else if let content = popover.contentViewController {
            // AppKit places the popover using its size at the time of show().
            let view = content.view
            view.layoutSubtreeIfNeeded()
            popover.contentSize = view.fittingSize
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            button.highlight(true)
        }
    }

    private func showSettings() {
        popover.performClose(nil)
        login.refresh()
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 570, height: 400),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered,
                defer: false
            )
            window.title = "ToolBox Settings"
            applyWindowTheme(window)
            window.contentViewController = NSHostingController(rootView: ServerSettings(
                store: store, login: login,
                openLog: { [weak self] server in self?.showLog(for: server) },
                checkForUpdates: { [weak self] in self?.updater.checkForUpdates(nil) }
            ))
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func showLog(for server: ServerConfiguration) {
        popover.performClose(nil)
        if logWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 650, height: 420),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            applyWindowTheme(window)
            window.center()
            logWindow = window
        }
        guard let logWindow else { return }
        logWindow.title = "Server Log"
        logWindow.contentViewController = NSHostingController(rootView: ServerLogView(store: store, server: server))
        NSApp.activate(ignoringOtherApps: true)
        logWindow.makeKeyAndOrderFront(nil)
    }

    private func applyWindowTheme(_ window: NSWindow) {
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(ToolBoxTheme.background)
    }
}
