import SwiftUI
import OutlineManagerCore

/// A small catalog of friendly robot avatars, drawn as vector shapes so they stay
/// crisp at any size and in either appearance — no bundled image assets. Each
/// style mixes a colour palette with an eye / antenna / mouth variation, so the
/// batch reads as distinct faces. A server either picks one explicitly or shows a
/// stable default derived from its id.
struct RobotAvatarStyle: Identifiable, Hashable {
    let id: String
    let name: String
    let top: Color
    let bottom: Color
    let ink: Color
    let eyes: EyeStyle
    let antenna: AntennaStyle
    let mouth: MouthStyle

    enum EyeStyle { case round, square, visor, sleepy }
    enum AntennaStyle { case single, double }
    enum MouthStyle { case smile, grid, line, dot }
}

extension RobotAvatarStyle {
    /// The avatars offered in the picker, in display order.
    static let catalog: [RobotAvatarStyle] = [
        .init(id: "emerald", name: "Emerald", top: rgb(16, 201, 142), bottom: rgb(8, 120, 110),
              ink: rgb(7, 59, 52), eyes: .round, antenna: .single, mouth: .smile),
        .init(id: "ocean", name: "Ocean", top: rgb(56, 150, 255), bottom: rgb(27, 70, 190),
              ink: rgb(18, 40, 96), eyes: .visor, antenna: .double, mouth: .grid),
        .init(id: "grape", name: "Grape", top: rgb(168, 118, 255), bottom: rgb(104, 58, 196),
              ink: rgb(52, 28, 102), eyes: .square, antenna: .single, mouth: .line),
        .init(id: "sunset", name: "Sunset", top: rgb(255, 158, 74), bottom: rgb(222, 95, 54),
              ink: rgb(120, 48, 24), eyes: .round, antenna: .double, mouth: .smile),
        .init(id: "bubblegum", name: "Bubblegum", top: rgb(255, 128, 184), bottom: rgb(214, 70, 140),
              ink: rgb(120, 32, 74), eyes: .sleepy, antenna: .single, mouth: .dot),
        .init(id: "teal", name: "Teal", top: rgb(34, 196, 196), bottom: rgb(15, 120, 130),
              ink: rgb(10, 60, 66), eyes: .visor, antenna: .single, mouth: .grid),
        .init(id: "lime", name: "Lime", top: rgb(150, 214, 70), bottom: rgb(90, 160, 36),
              ink: rgb(46, 84, 18), eyes: .square, antenna: .double, mouth: .smile),
        .init(id: "ruby", name: "Ruby", top: rgb(255, 104, 110), bottom: rgb(206, 48, 72),
              ink: rgb(112, 22, 36), eyes: .round, antenna: .single, mouth: .line),
        .init(id: "slate", name: "Slate", top: rgb(126, 150, 180), bottom: rgb(70, 90, 120),
              ink: rgb(30, 42, 60), eyes: .visor, antenna: .double, mouth: .line),
        .init(id: "gold", name: "Gold", top: rgb(247, 198, 70), bottom: rgb(206, 150, 30),
              ink: rgb(110, 76, 12), eyes: .round, antenna: .single, mouth: .grid),
        .init(id: "indigo", name: "Indigo", top: rgb(110, 118, 240), bottom: rgb(62, 62, 170),
              ink: rgb(30, 30, 92), eyes: .square, antenna: .single, mouth: .smile),
        .init(id: "aqua", name: "Aqua", top: rgb(62, 214, 229), bottom: rgb(24, 150, 176),
              ink: rgb(12, 74, 90), eyes: .sleepy, antenna: .double, mouth: .dot),
    ]

    /// The style to show for a server: its explicit pick, or a stable default
    /// derived from its id so every server has a consistent face from the start.
    static func resolve(for server: StoredServer) -> RobotAvatarStyle {
        if let id = server.avatar, let found = catalog.first(where: { $0.id == id }) {
            return found
        }
        return catalog[stableIndex(server.id.uuidString, mod: catalog.count)]
    }

    /// A deterministic bucket from a string (FNV-1a), so a server's default avatar
    /// doesn't change between launches the way `String.hashValue` would.
    static func stableIndex(_ string: String, mod: Int) -> Int {
        var hash: UInt64 = 1469598103934665603
        for byte in string.utf8 {
            hash = (hash ^ UInt64(byte)) &* 1099511628211
        }
        return Int(hash % UInt64(max(mod, 1)))
    }

    static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: 1)
    }
}

/// Renders a ``RobotAvatarStyle`` at a given point size as a rounded tile.
struct RobotAvatarView: View {
    let style: RobotAvatarStyle
    var size: CGFloat = 40

    private var s: CGFloat { size }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: s * 0.24, style: .continuous)
                .fill(LinearGradient(colors: [style.top, style.bottom],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))

            antenna

            // Side "ears".
            HStack {
                Capsule().fill(.white.opacity(0.85)).frame(width: s * 0.055, height: s * 0.16)
                Spacer()
                Capsule().fill(.white.opacity(0.85)).frame(width: s * 0.055, height: s * 0.16)
            }
            .frame(width: s * 0.66)
            .offset(y: s * 0.06)

            // Head with the face on it.
            RoundedRectangle(cornerRadius: s * 0.17, style: .continuous)
                .fill(.white.opacity(0.95))
                .frame(width: s * 0.6, height: s * 0.56)
                .overlay { face }
                .offset(y: s * 0.06)
        }
        .frame(width: s, height: s)
        .accessibilityLabel("\(style.name) robot avatar")
    }

    @ViewBuilder private var antenna: some View {
        switch style.antenna {
        case .single:
            VStack(spacing: 0) {
                Circle().fill(.white).frame(width: s * 0.1, height: s * 0.1)
                Capsule().fill(.white.opacity(0.9)).frame(width: s * 0.03, height: s * 0.08)
            }
            .offset(y: -s * 0.31)
        case .double:
            HStack(spacing: s * 0.22) {
                antennaStalk
                antennaStalk
            }
            .offset(y: -s * 0.31)
        }
    }

    private var antennaStalk: some View {
        VStack(spacing: 0) {
            Circle().fill(.white).frame(width: s * 0.08, height: s * 0.08)
            Capsule().fill(.white.opacity(0.9)).frame(width: s * 0.028, height: s * 0.07)
        }
    }

    @ViewBuilder private var face: some View {
        ZStack {
            eyes.offset(y: -s * 0.055)
            mouth.offset(y: s * 0.11)
        }
    }

    @ViewBuilder private var eyes: some View {
        switch style.eyes {
        case .round:
            HStack(spacing: s * 0.1) {
                Circle().fill(style.ink).frame(width: s * 0.11, height: s * 0.11)
                Circle().fill(style.ink).frame(width: s * 0.11, height: s * 0.11)
            }
        case .square:
            HStack(spacing: s * 0.1) {
                RoundedRectangle(cornerRadius: s * 0.02).fill(style.ink).frame(width: s * 0.1, height: s * 0.1)
                RoundedRectangle(cornerRadius: s * 0.02).fill(style.ink).frame(width: s * 0.1, height: s * 0.1)
            }
        case .visor:
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.07, style: .continuous)
                    .fill(style.ink).frame(width: s * 0.38, height: s * 0.15)
                HStack(spacing: s * 0.1) {
                    Circle().fill(style.top).frame(width: s * 0.06, height: s * 0.06)
                    Circle().fill(style.top).frame(width: s * 0.06, height: s * 0.06)
                }
            }
        case .sleepy:
            HStack(spacing: s * 0.1) {
                Capsule().fill(style.ink).frame(width: s * 0.13, height: s * 0.04)
                Capsule().fill(style.ink).frame(width: s * 0.13, height: s * 0.04)
            }
        }
    }

    @ViewBuilder private var mouth: some View {
        switch style.mouth {
        case .smile:
            Smile().stroke(style.ink, style: StrokeStyle(lineWidth: s * 0.035, lineCap: .round))
                .frame(width: s * 0.2, height: s * 0.09)
        case .grid:
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.025).fill(style.ink).frame(width: s * 0.22, height: s * 0.1)
                HStack(spacing: s * 0.035) {
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule().fill(.white.opacity(0.9)).frame(width: s * 0.014, height: s * 0.07)
                    }
                }
            }
        case .line:
            Capsule().fill(style.ink).frame(width: s * 0.18, height: s * 0.038)
        case .dot:
            Circle().fill(style.ink).frame(width: s * 0.07, height: s * 0.07)
        }
    }
}

/// A gentle downward-opening arc for a smile.
private struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                       control: CGPoint(x: rect.midX, y: rect.maxY + rect.height * 0.6))
        return p
    }
}

#Preview {
    let cols = [GridItem(.adaptive(minimum: 72))]
    return ScrollView {
        LazyVGrid(columns: cols, spacing: 16) {
            ForEach(RobotAvatarStyle.catalog) { style in
                VStack {
                    RobotAvatarView(style: style, size: 64)
                    Text(style.name).font(.caption2)
                }
            }
        }
        .padding()
    }
}
