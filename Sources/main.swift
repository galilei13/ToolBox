import AppKit

let app = NSApplication.shared

// AppKit routes the standard editing shortcuts to the focused field editor.
let mainMenu = NSMenu()
let appMenuItem = mainMenu.addItem(withTitle: "", action: nil, keyEquivalent: "")
appMenuItem.submenu = NSMenu()
let editMenuItem = mainMenu.addItem(withTitle: "Edit", action: nil, keyEquivalent: "")
let editMenu = NSMenu(title: "Edit")
editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
editMenu.addItem(.separator())
editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
editMenuItem.submenu = editMenu
app.mainMenu = mainMenu

let delegate = ToolBoxApp()
app.delegate = delegate
app.run()
