import AppKit

let applicationMenu = NSMenu()
applicationMenu.addItem(
  withTitle: "Quit rustdown",
  action: #selector(NSApplication.terminate(_:)),
  keyEquivalent: "q"
)

let applicationMenuItem = NSMenuItem()
applicationMenuItem.submenu = applicationMenu

let mainMenu = NSMenu()
mainMenu.addItem(applicationMenuItem)

let application = NSApplication.shared
application.mainMenu = mainMenu
application.run()
