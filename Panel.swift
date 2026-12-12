import SwiftUI

extension Effect {
    var name: String {
        switch self {
        case .solid: "Solid"
        case .wave: "Wave"
        case .spectrum: "Spectrum"
        case .breathing: "Breathing"
        case .starlight: "Starlight"
        case .zones: "Zones"
        }
    }
    var symbol: String {
        switch self {
        case .solid: "circle.fill"
        case .wave: "water.waves"
        case .spectrum: "rainbow"
        case .breathing: "wind"
        case .starlight: "sparkles"
        case .zones: "square.grid.3x2.fill"
        }
    }
}

struct Panel: View {
    @ObservedObject var model: Controller
    @State private var zone = 0
    @State private var second = false
    @State private var hex = ""
    @FocusState private var editing: Bool
    private let accent = RGB(0x5FE7CA).color
    private let palette = [0xFF475A,0xFF8A38,0xFFCD68,0x44FF28,0x20E9B3,0x22C5FF,0x4562FF,0x9860FF,0xFF50BB,0xFFFFFF].map(RGB.init)
    private var s: Lighting { model.state }
    private var multiple: Bool { [.breathing,.starlight].contains(s.effect) }
    private var rgb: RGB {
        if s.effect == .zones { return s.zones[zone] }
        return multiple && s.dual && second ? s.second : s.first
    }
    private func pick(_ color: RGB) {
        let custom = s.effect == .zones
        let alternate = multiple && s.dual && second
        model.change {
            if custom { $0.zones[zone] = color }
            else if alternate { $0.second = color }
            else { $0.first = color }
        }
        hex = color.hex
    }
    private func commitHex() {
        let digits = hex.trimmingCharacters(in:CharacterSet(charactersIn:" #\n"))
        if digits.count == 6, digits.allSatisfy(\.isHexDigit), let value = Int(digits,radix:16) {
            pick(RGB(value))
        } else { hex = rgb.hex }
        editing = false
    }
    private var header: some View {
        HStack {
            VStack(alignment:.leading,spacing:6) {
                Text("Thunderbolt 4 Dock Chroma").font(.system(size:20,weight:.semibold))
                HStack(spacing:6) {
                    Circle().fill(model.failure ? Color.orange : model.connected ? accent : .gray).frame(width:7,height:7)
                    Text(model.failure ? (model.connected ? "Check settings" : "Unavailable") : model.detail)
                    if model.connected && !model.firmware.isEmpty { Text("·  Firmware " + model.firmware) }
                }.font(.system(size:12)).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Lighting",isOn:model.binding(\.on)).labelsHidden().toggleStyle(.switch)
                .help("Switch the underglow on or off").disabled(!model.connected)
        }
    }
    private var brightness: some View {
        let percentage = max(1,Int((Double(s.level)*100/255).rounded()))
        return HStack(spacing:13) {
            Image(systemName:"sun.max.fill").font(.system(size:16))
            Slider(value:Binding(get:{ Double(percentage) },set:{ value in
                model.change { $0.level = UInt8((value*255/100).rounded()) }
            }),in:1...100).accessibilityLabel("Brightness")
            Text("\(percentage)%").monospacedDigit().frame(width:41,alignment:.trailing)
        }
    }
    private var effects: some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:9),count:3),spacing:9) {
            ForEach(Effect.allCases,id:\.self) { effect in
                let selected = s.effect == effect
                Button {
                    editing = false; second = false
                    model.change { $0.effect = effect }
                } label: {
                    VStack(spacing:7) {
                        Image(systemName:effect.symbol).font(.system(size:18,weight:.medium)).frame(height:22)
                        Text(effect.name).font(.system(size:12,weight:.medium))
                    }.frame(maxWidth:.infinity).frame(height:64)
                        .foregroundStyle(selected ? accent : .white.opacity(0.84))
                        .background(selected ? accent.opacity(0.12) : .white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
                        .overlay(RoundedRectangle(cornerRadius:12).stroke(selected ? accent.opacity(0.8) : .white.opacity(0.06)))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
    private var colorControls: some View {
        VStack(spacing:12) {
            HStack(spacing:9) {
                if multiple && s.dual {
                    Picker("Color",selection:$second) {
                        Text("First").tag(false); Text("Second").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:139)
                } else {
                    Text(s.effect == .zones ? "Zone \(zone+1)" : "Color").fontWeight(.medium)
                }
                Spacer()
                HStack(spacing:3) {
                    Text("#").foregroundStyle(.secondary)
                    TextField("RRGGBB",text:$hex).textFieldStyle(.plain).frame(width:58).focused($editing)
                        .onSubmit(commitHex).accessibilityLabel("Hex color. Press Return to apply.")
                }.font(.system(size:13,design:.monospaced)).padding(.horizontal,9).frame(height:27)
                    .background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:7))
                    .help("Enter six hex digits and press Return")
                ColorPicker("Choose color",selection:Binding(get:{rgb.color},set:{pick(RGB(color:$0))}),supportsOpacity:false).labelsHidden()
            }
            HStack(spacing:0) {
                ForEach(palette,id:\.self) { c in
                    if c != palette.first { Spacer(minLength:2) }
                    Button { pick(c) } label: {
                        Circle().fill(c.color).frame(width:23,height:23).padding(3)
                            .overlay(Circle().stroke(rgb == c ? .white : .clear,lineWidth:1.5))
                    }.buttonStyle(.plain).accessibilityLabel("Color " + c.hex)
                }
            }
        }.onAppear { hex = rgb.hex }
         .onChange(of:rgb) { _,v in hex = v.hex }
         .onChange(of:editing) { _,focused in if !focused { hex = rgb.hex } }
    }
    private var zoneControls: some View {
        HStack(spacing:4) {
            ForEach(0..<12,id:\.self) { i in
                Button { zone = i } label: {
                    RoundedRectangle(cornerRadius:5).fill(s.zones[i].color).frame(height:23).padding(3)
                        .overlay(RoundedRectangle(cornerRadius:7).stroke(zone == i ? .white : .clear,lineWidth:1.5))
                }.buttonStyle(.plain).help("Zone \(i+1)").accessibilityLabel("Zone \(i+1)")
            }
        }
    }
    @ViewBuilder private var options: some View {
        if !s.on {
            Label("Lighting is off",systemImage:"power").foregroundStyle(.secondary)
        } else if s.effect == .spectrum {
            Label("Cycles smoothly through all colors",systemImage:"arrow.triangle.2.circlepath").foregroundStyle(.secondary)
        } else if s.effect == .wave {
            Picker("Direction",selection:model.binding(\.reverse)) {
                Text("Forward").tag(false); Text("Reverse").tag(true)
            }.pickerStyle(.segmented)
        } else {
            VStack(spacing:12) {
                if s.effect == .zones { zoneControls }
                if multiple {
                    HStack {
                        Toggle("Two colors",isOn:model.binding(\.dual)).toggleStyle(.checkbox)
                        Spacer()
                        if s.effect == .starlight {
                            Picker("Speed",selection:model.binding(\.speed)) {
                                ForEach(1...3,id:\.self) { i in Text("\(i)").tag(UInt8(i)) }
                            }.pickerStyle(.segmented).frame(width:166)
                        }
                    }
                }
                colorControls
            }
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            header
            DockPreview(light:s,online:model.connected)
            VStack(spacing:18) {
                brightness
                effects
            }.disabled(!model.connected || !s.on).opacity(model.connected && s.on ? 1 : 0.4)
            if model.failure {
                HStack {
                    Text(model.detail).foregroundStyle(.orange).fixedSize(horizontal:false,vertical:true)
                    Spacer()
                    Button("Retry") { model.refresh() }
                }.frame(height:122)
            } else {
                options.frame(maxWidth:.infinity).frame(height:122).disabled(!model.connected || !s.on)
            }
            Divider()
            HStack {
                Toggle("Restore on launch, wake and reconnect",isOn:$model.restore)
                    .toggleStyle(.checkbox).font(.system(size:12))
                Spacer()
                Button { model.refresh() } label: { Image(systemName:"arrow.clockwise") }
                    .buttonStyle(.plain).help("Reconnect to dock").accessibilityLabel("Reconnect")
            }.foregroundStyle(.secondary)
        }.padding(.horizontal,24).padding(.top,16).padding(.bottom,21)
            .frame(width:432)
            .background(LinearGradient(colors:[RGB(0x1D2026).color,RGB(0x121418).color],startPoint:.top,endPoint:.bottom))
            .tint(accent).preferredColorScheme(.dark)
    }
}
