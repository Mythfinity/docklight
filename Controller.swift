import SwiftUI
import IOKit.hid

// All I/O runs on this actor. A pending slider edit replaces any unsent edit.
private actor Connection {
    var last: Lighting?
    func connect(seed: Lighting, restore: Bool) throws -> (Lighting,String) {
        last = nil
        let d = try Dock()
        let firmware = try d.firmware()
        let state: Lighting
        if restore {
            try d.apply(seed,previous:nil)
            state = seed
        } else {
            state = try d.read(using:seed)
        }
        last = state
        return (state,firmware)
    }
    func write(_ value: Lighting) throws {
        do {
            try Dock().apply(value,previous:last)
            last = value
        } catch { last = nil; throw error }
    }
}

@MainActor final class Controller: ObservableObject {
    @Published private(set) var state = Lighting()
    @Published private(set) var connected = false
    @Published private(set) var firmware = ""
    @Published private(set) var detail = "Looking for dock…"
    @Published private(set) var failure = false
    @Published var restore = UserDefaults.standard.bool(forKey:"restore") {
        didSet {
            UserDefaults.standard.set(restore,forKey:"restore")
            if restore && connected && !failure { save(state) }
        }
    }

    private let link = Connection()
    private var send: Task<Void,Never>?
    private var generation = 0
    private(set) var writing = false
    func finishWrite() async { await send?.value }
    private var manager = IOHIDManagerCreate(kCFAllocatorDefault,0)
    private var saved: Lighting? {
        guard let data = UserDefaults.standard.data(forKey:"lighting"),
              let s = try? JSONDecoder().decode(Lighting.self,from:data), s.valid else { return nil }
        return s
    }
    private func save(_ value: Lighting) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data,forKey:"lighting")
        }
    }

    func start() {
        state = saved ?? Lighting()
        IOHIDManagerSetDeviceMatching(manager,Dock.matching)
        let context = Unmanaged.passUnretained(self).toOpaque()
        let changed: IOHIDDeviceCallback = { ptr,_,_,_ in
            guard let ptr else { return }
            let controller = Unmanaged<Controller>.fromOpaque(ptr).takeUnretainedValue()
            Task { @MainActor in controller.refresh() }
        }
        IOHIDManagerRegisterDeviceMatchingCallback(manager,changed,context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager,changed,context)
        IOHIDManagerScheduleWithRunLoop(manager,CFRunLoopGetMain(),CFRunLoopMode.commonModes.rawValue)
        IOHIDManagerOpen(manager,0)
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(self,selector:#selector(wake),name:NSWorkspace.didWakeNotification,object:nil)
        refresh()
    }
    @objc private func wake() { refresh(delay:1000) }

    func refresh(delay: UInt64 = 220) {
        generation += 1
        let current = generation
        send?.cancel()
        writing = false; connected = false; detail = "Looking for dock…"; failure = false
        send = Task {
            try? await Task.sleep(nanoseconds:delay * 1_000_000)
            guard !Task.isCancelled else { return }
            let seed = saved
            do {
                let (profile,version) = try await link.connect(seed:seed ?? state,restore:restore && seed != nil)
                guard current == generation else { return }
                state = profile; firmware = version; connected = true; detail = "Connected"
            } catch {
                guard current == generation else { return }
                report(error)
            }
        }
    }

    private func report(_ error: Error) {
        failure = true
        switch error {
        case DockError.missing, DockError.multiple, DockError.usb: connected = false
        case DockError.unknown: connected = true
        default: break
        }
        detail = error.localizedDescription
    }
    func change(_ edit: (inout Lighting) -> Void) {
        guard connected else { return }
        var target = state
        edit(&target)
        guard target.valid else { return }
        state = target
        generation += 1
        let current = generation
        send?.cancel()
        writing = true; detail = "Applying…"; failure = false
        send = Task {
            try? await Task.sleep(nanoseconds:85_000_000)
            guard !Task.isCancelled else { return }
            defer { if current == generation { writing = false } }
            do {
                try await link.write(target)
                guard current == generation else { return }
                save(target); detail = "Connected"
            } catch {
                guard current == generation else { return }
                report(error)
            }
        }
    }
    func binding<T>(_ path: WritableKeyPath<Lighting,T>) -> Binding<T> {
        Binding(get: { self.state[keyPath:path] }, set: { v in self.change { $0[keyPath:path] = v } })
    }
}
