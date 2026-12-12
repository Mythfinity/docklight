import Foundation
import IOKit.hid

enum Effect: UInt8, Codable, CaseIterable {
    case solid = 1, breathing = 2, spectrum = 3, wave = 4, starlight = 7, zones = 8
}

struct RGB: Codable, Equatable, Hashable {
    let r, g, b: UInt8
    init(_ hex: Int) {
        r = UInt8(truncatingIfNeeded: hex >> 16)
        g = UInt8(truncatingIfNeeded: hex >> 8)
        b = UInt8(truncatingIfNeeded: hex)
    }
    init(_ bytes: ArraySlice<UInt8>) {
        let i = bytes.startIndex
        r = bytes[i]; g = bytes[i+1]; b = bytes[i+2]
    }
    var bytes: [UInt8] { [r,g,b] }
    var hex: String { String(format: "%02X%02X%02X", r,g,b) }
}

struct Lighting: Codable, Equatable {
    var on = true
    var level: UInt8 = 255
    var effect: Effect = .spectrum
    var first = RGB(0x20E9B3), second = RGB(0x9860FF)
    var dual = false, reverse = false
    var speed: UInt8 = 2
    var zones = [0x23edbd,0x24e6df,0x16cdff,0x4193ff,0x5464ff,0x823bff,
                 0xae38ff,0xe739ff,0xfe56ad,0xff5d78,0xff9153,0xffbd5c].map(RGB.init)
    var valid: Bool { zones.count == 12 && (1...3).contains(speed) && level > 0 }

    // Built-in effects use the stored bank. Custom pixels use the live bank.
    var arguments: [UInt8] {
        guard on else { return [1,0,0,0,0,0] }
        let id = effect.rawValue
        switch effect {
        case .spectrum: return [1,0,id,0,0,0]
        case .solid: return [1,0,id,0,0,1] + first.bytes
        case .breathing, .starlight:
            let count: UInt8 = dual ? 2 : 1
            let mode: UInt8 = effect == .breathing ? count : 0
            let rate: UInt8 = effect == .starlight ? speed : 0
            return [1,0,id,mode,rate,count] + first.bytes + (dual ? second.bytes : [])
        case .wave: return [1,0,id,reverse ? 2 : 1,40,0]
        case .zones: return [0,0,id] + Array(repeating: 0, count: 9)
        }
    }

    mutating func update(effect a: [UInt8], brightness: UInt8) throws {
        guard a.count >= 6 else { throw DockError.invalid }
        on = a[2] != 0 && brightness > 0
        if brightness > 0 { level = brightness }
        if a[2] == 0 { return }
        guard let current = Effect(rawValue: a[2]) else { throw DockError.unknown }
        effect = current
        if current == .wave { reverse = a[3] == 2 }
        if current == .starlight { speed = min(3,max(1,a[4])) }
        if [.solid,.breathing,.starlight].contains(current) {
            if current != .solid { dual = a[5] == 2 }
            if a.count >= 9 && a[5] > 0 { first = RGB(a[6...8]) }
            if a.count >= 12 && a[5] == 2 { second = RGB(a[9...11]) }
        }
    }
}

enum DockError: LocalizedError {
    case missing, multiple, invalid, unknown, busy, mismatch, usb(IOReturn), rejected(UInt8)
    var errorDescription: String? {
        switch self {
        case .missing: return "Connect your Thunderbolt 4 Dock Chroma."
        case .multiple: return "Connect only one Razer Thunderbolt 4 Dock Chroma."
        case .invalid: return "The dock sent an incomplete or invalid reply. Try again."
        case .unknown: return "Unrecognized lighting effect. Select an effect to replace it."
        case .busy: return "The lighting controller is busy. Try again."
        case .mismatch: return "The dock reported a different setting. Try again."
        case .usb(let code): return String(format: "USB error 0x%08X. Close other lighting apps and retry.", code)
        case .rejected(let status): return "The dock declined this setting (status \(status))."
        }
    }
}

struct Packet {
    let bytes: [UInt8]
    init(_ id: UInt8, _ payload: [UInt8], group: UInt8 = 15) {
        precondition(payload.count <= 80)
        var b: [UInt8] = [0,31,0,0,0,UInt8(payload.count),group,id] + payload
        b += Array(repeating: 0, count: 90 - b.count)
        b[88] = b[2..<88].reduce(0,^)
        bytes = b
    }
    func validate(_ answer: [UInt8]) throws -> [UInt8] {
        guard answer.count == 90, answer[1...4] == bytes[1...4], answer[5] <= 80,
              answer[6...7] == bytes[6...7], answer[88] == answer[2..<88].reduce(0,^) else {
            throw DockError.invalid
        }
        if answer[0] == 1 { throw DockError.busy }
        guard answer[0] == 2 else { throw DockError.rejected(answer[0]) }
        return Array(answer[8..<(8+Int(answer[5]))])
    }
}

final class Dock {
    static var matching: CFDictionary {
        ["VendorID":0x1532, "ProductID":0x0F21, "PrimaryUsagePage":12, "PrimaryUsage":1] as CFDictionary
    }
    let device: IOHIDDevice
    init() throws {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault,0)
        IOHIDManagerSetDeviceMatching(manager,Self.matching)
        guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>,
              let d = devices.first, IOHIDDeviceGetProperty(d,"MaxFeatureReportSize" as CFString) as? Int == 90
        else { throw DockError.missing }
        guard devices.count == 1 else { throw DockError.multiple }
        device = d
        let result = IOHIDDeviceOpen(d,0)
        guard result == kIOReturnSuccess else { throw DockError.usb(result) }
    }
    deinit { IOHIDDeviceClose(device,0) }

    @discardableResult private func exchange(_ command: Packet) throws -> [UInt8] {
        let result = IOHIDDeviceSetReport(device,kIOHIDReportTypeFeature,0,command.bytes,90)
        guard result == kIOReturnSuccess else { throw DockError.usb(result) }
        for attempt in 0..<3 {
            usleep(40000)
            var reply = [UInt8](repeating:0,count:90), length = 90
            let status = IOHIDDeviceGetReport(device,kIOHIDReportTypeFeature,0,&reply,&length)
            guard status == kIOReturnSuccess else { throw DockError.usb(status) }
            guard length == 90 else { throw DockError.invalid }
            do { return try command.validate(reply) }
            catch DockError.busy where attempt < 2 { continue }
            catch DockError.invalid where attempt < 2 { continue }
        }
        throw DockError.busy
    }
    func firmware() throws -> String {
        let bytes = try exchange(Packet(0x81,[0,0],group:0))
        guard bytes.count >= 2 else { throw DockError.invalid }
        return "\(bytes[0]).\(bytes[1])"
    }
    private func brightness() throws -> UInt8 {
        let value = try exchange(Packet(0x84,[1,0,0]))
        guard value.count >= 3 else { throw DockError.invalid }
        return value[2]
    }
    private func effect() throws -> [UInt8] {
        try exchange(Packet(0x82,Array(repeating:0,count:12)))
    }
    func read(using previous: Lighting) throws -> Lighting {
        var current = previous
        try current.update(effect:effect(),brightness:brightness())
        return current
    }
    func apply(_ target: Lighting, previous: Lighting?) throws {
        guard target.valid else { throw DockError.invalid }
        let pixels = target.effect == .zones && target.on
        let changeMode = previous?.arguments != target.arguments
        let changeLevel = target.on && (previous?.level != target.level || previous?.on != true)
        let changePixels = pixels && (changeMode || target.zones != previous?.zones)
        if changeLevel { try exchange(Packet(4,[1,0,target.level])) }
        if changeMode { try exchange(Packet(2,target.arguments)) }
        if changePixels {
            let frame: [UInt8] = [0,0,0,0,11] + target.zones.flatMap(\.bytes)
            try exchange(Packet(3,frame))
        }
        if changeMode || changePixels {
            let live = try effect()
            let args = target.arguments
            let end = pixels ? 3 : args.count
            guard live.count >= end, live[2..<end] == args[2..<end] else { throw DockError.mismatch }
        }
        if changeLevel, try brightness() != target.level { throw DockError.mismatch }
    }
}
