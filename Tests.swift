import Foundation

@main struct Tests {
    static func main() throws {
        let version = Packet(0x81,[0,0],group:0)
        precondition(version.bytes.count == 90 && version.bytes[88] == 0x83)
        var reply = version.bytes
        reply[0] = 2
        _ = try version.validate(reply)
        for pos in [1,5,6,7,9,88] {
            var damaged = reply
            damaged[pos] ^= 1
            if (try? version.validate(damaged)) != nil { fatalError("Corruption accepted") }
        }
        var configurations = [Lighting]()
        for effect in Effect.allCases {
            for alternate in [false,true] {
                var state = Lighting()
                state.effect = effect
                state.reverse = alternate
                state.dual = alternate
                state.level = 55
                var decoded = Lighting()
                try decoded.update(effect: state.arguments, brightness: state.level)
                precondition(decoded.arguments == state.arguments && decoded.level == state.level)
                configurations.append(state)
            }
        }
        var off = Lighting()
        off.on = false
        configurations.append(off)
        var bad = off
        bad.zones = []
        precondition(!bad.valid)
        print("Packet and profile tests passed")
        guard CommandLine.arguments.contains("--device") else { return }
        let dock = try Dock()
        let original = try dock.read(using:Lighting())
        print("Firmware",try dock.firmware(),"initial",original.arguments,original.level)
        guard original.effect == .spectrum && original.on && original.level == 255 else {
            print("Skipping writes because initial settings have changed")
            return
        }
        var prior = original
        do {
            for state in configurations {
                try dock.apply(state,previous:prior)
                print("Verified",state.arguments)
                prior = state
            }
        } catch {
            try dock.apply(original,previous:nil)
            print("Restored original after error",error.localizedDescription)
            throw error
        }
        try dock.apply(original,previous:nil)
        let final = try dock.read(using:original)
        precondition(final == original)
        print("Original profile restored")
    }
}
