import SwiftUI

@main @MainActor final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = Controller()
    private var window: NSWindow!
    private var status: NSStatusItem!
    static func main() {
        let app = NSApplication.shared
        let delegate = App()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        let main = NSMenu()
        let appMenu = NSMenu(title:"Docklight")
        main.addItem(withTitle:"Docklight",action:nil,keyEquivalent:"").submenu = appMenu
        appMenu.addItem(withTitle:"About Docklight",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle:"Hide Docklight",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        appMenu.addItem(withTitle:"Quit Docklight",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file = NSMenu(title:"File")
        main.addItem(withTitle:"File",action:nil,keyEquivalent:"").submenu = file
        file.addItem(withTitle:"Close Window",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let edit = NSMenu(title:"Edit")
        main.addItem(withTitle:"Edit",action:nil,keyEquivalent:"").submenu = edit
        for (title,key,action) in [("Cut","x","cut:"),("Copy","c","copy:"),("Paste","v","paste:"),("Select All","a","selectAll:")] {
            edit.addItem(withTitle:title,action:NSSelectorFromString(action),keyEquivalent:key)
        }
        NSApp.mainMenu = main
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"light.strip.2",accessibilityDescription:"Docklight")
            ?? NSImage(systemSymbolName:"lightbulb",accessibilityDescription:"Docklight")
        status.button?.toolTip = "Docklight"
        let quick = NSMenu()
        quick.delegate = self
        quick.autoenablesItems = false
        status.menu = quick
        model.start()
        let content = NSHostingView(rootView:Panel(model:model))
        window = NSWindow(contentRect:NSRect(origin:.zero,size:content.fittingSize),
                          styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        window.title = "Docklight"
        window.appearance = NSAppearance(named:.darkAqua)
        window.isReleasedWhenClosed = false
        window.contentView = content
        window.center()
        window.setFrameAutosaveName("DocklightWindow")
        show()
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        func add(_ title:String,_ action:Selector) {
            menu.addItem(withTitle:title,action:action,keyEquivalent:"").target = self
        }
        add("Open Docklight…",#selector(show))
        menu.addItem(.separator())
        if model.connected {
            add(model.state.on ? "Turn Lighting Off" : "Turn Lighting On",#selector(power))
            for fx in Effect.allCases {
                add(fx.name,#selector(selectEffect(_:)))
                menu.items.last?.tag = Int(fx.rawValue)
                menu.items.last?.state = model.state.on && fx == model.state.effect ? .on : .off
            }
        } else { add("Reconnect",#selector(reconnect)) }
        menu.addItem(.separator())
        add("Quit Docklight",#selector(quit))
    }
    @objc func power() { model.change { $0.on.toggle() } }
    @objc func reconnect() { model.refresh() }
    @objc func selectEffect(_ sender:NSMenuItem) {
        if let effect = Effect(rawValue:UInt8(sender.tag)) {
            model.change { $0.effect = effect; $0.on = true }
        }
    }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func show() {
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
    }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        guard model.writing else { return .terminateNow }
        Task {
            await model.finishWrite()
            sender.reply(toApplicationShouldTerminate:true)
        }
        return .terminateLater
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        show()
        return true
    }
}
