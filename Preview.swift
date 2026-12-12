import SwiftUI

extension RGB {
    var color: Color { Color(.sRGB,red:Double(r)/255,green:Double(g)/255,blue:Double(b)/255) }
    init(color: Color) {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .white
        func byte(_ f:CGFloat) -> Int { Int((min(1,max(0,f))*255).rounded()) }
        self.init((byte(c.redComponent)<<16) + (byte(c.greenComponent)<<8) + byte(c.blueComponent))
    }
}

struct DockPreview: View {
    let light: Lighting
    let online: Bool
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    private func glow(_ time: Double) -> [Color] {
        let t = time.truncatingRemainder(dividingBy:120)
        let a = light.first.color
        let b = light.dual ? light.second.color : a
        switch light.effect {
        case .solid: return [a,a]
        case .zones: return light.zones.map(\.color)
        case .spectrum:
            let c = Color(hue:(t/15).truncatingRemainder(dividingBy:1),saturation:0.84,brightness:1)
            return [c,c]
        case .wave:
            let shift = (light.reverse ? 1.0 : -1.0)*t/8
            return (0...12).map { i in
                let h = (20 + Double(i)/16 + shift).truncatingRemainder(dividingBy:1)
                return Color(hue:h,saturation:0.84,brightness:1)
            }
        case .breathing:
            let c = sin(t*1.6) > 0 ? a : b
            return Array(repeating:c.opacity(0.1+0.9*abs(sin(t*1.6))),count:2)
        case .starlight:
            return (0..<12).map { i in
                let phase = Double(i)*7.87 + t*Double(4-Int(light.speed))*(1+Double(i)/20)
                return (i%2 == 0 ? a : b).opacity(0.1+0.9*pow(abs(sin(phase)),6))
            }
        }
    }

    private var face: some View {
        ZStack {
            RoundedRectangle(cornerRadius:8)
                .fill(LinearGradient(colors:[.white.opacity(0.26),.white.opacity(0.13),.white.opacity(0.16),.white.opacity(0.23)],startPoint:.leading,endPoint:.trailing))
                .background(.black,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(.white.opacity(0.18),lineWidth:0.8))
            HStack(spacing:16) {
                Circle().fill(online ? Color.green : .gray).frame(width:3,height:3)
                Capsule().fill(.black).frame(width:19,height:7).overlay(Capsule().stroke(.gray,lineWidth:1))
                Spacer()
                Circle().fill(.black).frame(width:9,height:9).overlay(Circle().stroke(.gray,lineWidth:1))
                Capsule().fill(.black).frame(width:44,height:3)
            }.padding(.horizontal,21)
        }.frame(width:298,height:37)
    }
    var body: some View {
        let lit = online && light.on
        let paused = !lit || reduceMotion || [.solid,.zones].contains(light.effect)
        ZStack {
            if lit {
                TimelineView(.animation(minimumInterval:1.0/12,paused:paused)) { tick in
                    let colors = glow(reduceMotion ? 1 : tick.date.timeIntervalSinceReferenceDate)
                    let paint = LinearGradient(colors:colors,startPoint:.leading,endPoint:.trailing)
                    ZStack {
                        Capsule().fill(paint).frame(width:302,height:27).blur(radius:22).opacity(0.55)
                        Capsule().fill(paint).frame(width:284,height:9).blur(radius:6)
                        Capsule().fill(paint).frame(width:283,height:4)
                    }.opacity(0.1 + 0.9 * Double(light.level)/255).offset(y:25)
                }
            }
            Path { p in
                p.move(to:CGPoint(x:1,y:27))
                p.addLine(to:CGPoint(x:24,y:3))
                p.addQuadCurve(to:CGPoint(x:32,y:0),control:CGPoint(x:27,y:0))
                p.addLine(to:CGPoint(x:266,y:0))
                p.addQuadCurve(to:CGPoint(x:274,y:3),control:CGPoint(x:271,y:0))
                p.addLine(to:CGPoint(x:297,y:27))
                p.closeSubpath()
            }.fill(LinearGradient(colors:[Color(white:0.19),Color(white:0.31)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .frame(width:298,height:27).offset(y:-19)
            face.offset(y:5)
        }.frame(maxWidth:.infinity).frame(height:108).accessibilityHidden(true)
    }
}
