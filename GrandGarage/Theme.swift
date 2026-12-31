import SwiftUI
import UIKit

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self { case .system: return nil; case .light: return .light; case .dark: return .dark }
    }
}

/// Grand Garage — LAST-TRY redesign, ready-made pattern system.
/// Sources (patterns only, no assets/code copied): Fuelio + Drivvo
/// App Store dashboards (one summary card, timeline rows, fast add),
/// MIT SwiftUI finance templates (one dark card, big tabular number,
/// hairline list rows), Apple HIG native components.
/// Rules: white canvas, black ink, ONE charcoal card per screen,
/// yellow only as a tiny status accent, no poster art, no gloss,
/// no gradients, no caps tracking, no shadow stacks, 20pt margins,
/// sentence case, native tab bar. Simple is the premium signal.
enum Theme {
    static func dyn(_ light: Int, _ dark: Int) -> Color {
        Color(UIColor { traits in
            UIColor(hexInt: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
    static func hex(_ value: Int) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255,
              green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }

    static let bg = dyn(0xF2F2F7, 0x000000)
    static let surface = dyn(0xFFFFFF, 0x1C1C1E)
    static let surfaceMuted = dyn(0xF2F2F7, 0x2C2C2E)
    static let line = dyn(0xE5E5EA, 0x38383A)
    static let ink = dyn(0x111111, 0xFFFFFF)
    static let secondary = dyn(0x6E6E73, 0xAEAEB2)
    static let muted = secondary
    static let accent = dyn(0xF5B301, 0xFFC21F)
    static let accentText = dyn(0x111111, 0xFFC21F)
    static let accentDeep = accentText
    static let accentSoft = dyn(0xFFF4D6, 0x2E2508)
    static let onAccent = hex(0x171400)
    static let charcoal = hex(0x111111)
    static let primary = dyn(0x111111, 0xFFFFFF)
    static let onPrimary = dyn(0xFFFFFF, 0x111111)
    static let onCharcoal = hex(0xF5F6F8)
    static let silver = secondary
    static let red = dyn(0xD92D20, 0xFF6B5E)
    static let green = dyn(0x12805C, 0x3ECF8E)

    /// Flat fills only — gradients were the slop. Kept as
    /// LinearGradient so existing call sites compile unchanged.
    static var accentGradient: LinearGradient {
        LinearGradient(colors: [accent, accent], startPoint: .top, endPoint: .bottom)
    }
    static var panelGradient: LinearGradient {
        LinearGradient(colors: [surface, surface], startPoint: .top, endPoint: .bottom)
    }
    /// Strong bottom scrim: text block always sits in the dark zone.
    static var scrim: LinearGradient {
        LinearGradient(stops: [
            .init(color: .black.opacity(0.16), location: 0),
            .init(color: .clear, location: 0.30),
            .init(color: .black.opacity(0.34), location: 0.52),
            .init(color: .black.opacity(0.72), location: 0.76),
            .init(color: .black.opacity(0.92), location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }

    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
    }
    enum Radius {
        static let small: CGFloat = 12
        static let medium: CGFloat = 20
        static let large: CGFloat = 24
    }
    static let page: CGFloat = 20
    static let sectionGap: CGFloat = 24
    static let rowGap: CGFloat = 8

    static func display(_ size: CGFloat, arabic: Bool) -> Font {
        .system(size: size, weight: .heavy)
    }
    static func headline(_ size: CGFloat = 20, arabic: Bool = false) -> Font {
        .system(size: size, weight: .bold)
    }
    static func wordmark(_ size: CGFloat, arabic: Bool) -> Font {
        arabic ? .system(size: size, weight: .heavy)
               : .system(size: size, weight: .heavy).italic()
    }
    static let body = Font.system(size: 15)
    static let small = Font.system(size: 13)
    static let caption = Font.system(size: 12)
    static let microLabel = Font.system(size: 11, weight: .bold)
    static func tabular(_ size: CGFloat = 15, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// Tab bar left fully native: iOS 26 draws the Liquid Glass pill.
    @MainActor static func configureAppearance() {
        let bgUI = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0x0A0B0D) : UIColor(hexInt: 0xF3F4F6) }
        let inkUI = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0xF5F6F8) : UIColor(hexInt: 0x101216) }
        let accentUI = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0xFFC21F) : UIColor(hexInt: 0xA66E00) }
        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = bgUI
        nav.shadowColor = .clear
        nav.titleTextAttributes = [.foregroundColor: inkUI,
                                   .font: UIFont.systemFont(ofSize: 17, weight: .bold)]
        nav.largeTitleTextAttributes = [.foregroundColor: inkUI,
                                        .font: UIFont.systemFont(ofSize: 32, weight: .heavy)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = accentUI
        let surfaceUI = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0x16181E) : UIColor(hexInt: 0xFFFFFF) }
        UITableViewCell.appearance().backgroundColor = surfaceUI
    }
}

extension UIColor {
    convenience init(hexInt value: Int) {
        self.init(red: CGFloat((value >> 16) & 0xFF) / 255,
                  green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 1).accessibilityHidden(true) }
}

/// Flat card: white, hairline border, no shadow, no gloss.
struct Panel: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = Theme.Radius.medium
    func body(content: Content) -> some View {
        content.padding(padding)
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1))
    }
}
extension View {
    func panel(padding: CGFloat = 16, radius: CGFloat = Theme.Radius.medium) -> some View {
        modifier(Panel(padding: padding, radius: radius))
    }
    func card() -> some View { panel() }
    func eyebrow() -> some View {
        font(.system(size: 13, weight: .medium))
            .foregroundStyle(Theme.secondary)
    }
    func screenBackground() -> some View {
        background(AppBackground())
            .scrollContentBackground(.hidden)
            .toolbarBackground(Theme.bg, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}

struct PosterPanel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.panelGradient)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 16, x: 0, y: 8)
    }
}
extension View { func posterPanel() -> some View { modifier(PosterPanel()) } }

/// Plain wordmark, sentence case, no italic, no two-tone caps.
struct Wordmark: View {
    @EnvironmentObject var store: Store
    var size: CGFloat = 24
    var onPhoto: Bool = false
    var body: some View {
        Text(store.t("Grand Garage"))
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(onPhoto ? .white : Theme.ink)
            .lineLimit(1).minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Plain section title, sentence case.
 ///    +    caps    label.
struct SectionTitle: View {
    @EnvironmentObject var store: Store
    let text: String
    var action: String? = nil
    var onAction: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .center) {
            Text(text)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.75)
            Spacer()
            if let action, let onAction {
                Button(action, action: onAction)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
                    .frame(minHeight: 36)
            }
        }
    }
}

/// Soft gray circle, ink glyph. No black dial, no lit ring.: black glass circle, yellow glyph, lit ring.
struct IconTile: View {
    let name: String
    var size: CGFloat = 48
    var body: some View {
        Image(systemName: name)
            .font(.system(size: size * 0.40, weight: .medium))
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Theme.surfaceMuted, in: Circle())
            .accessibilityHidden(true)
    }
}

struct RowIcon: View {
    let name: String
    var color: Color = Theme.accentText
    var body: some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 28)
    }
}

/// Stat card: caps label, huge tabular numeral.
struct StatCard: View {
    @EnvironmentObject var store: Store
    let icon: String
    let label: String
    let value: String
    var sub: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: Theme.Space.s) {
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(2).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.secondary)
            }
            Text(value)
                .font(Theme.tabular(22, weight: .bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            if let sub {
                Text(sub).font(Theme.caption).foregroundStyle(Theme.secondary)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 16)
    }
}

struct StatBlock: View {
    @EnvironmentObject var store: Store
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(Theme.tabular(22, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Theme.caption)
                .foregroundStyle(Theme.secondary)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Service ring: tick dial + thick round-cap yellow arc, real data.
struct RingGauge: View {
    let fraction: Double
    let centerValue: String
    let centerUnit: String
    var size: CGFloat = 132
    var overdue: Bool = false
    var body: some View {
        let clamped = min(max(fraction, 0), 1)
        ZStack {
            Circle().stroke(Theme.surfaceMuted, lineWidth: 10).padding(20)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(overdue ? Theme.red : Theme.accent,
                        style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(20)
            VStack(spacing: 2) {
                Text(centerValue)
                    .font(Theme.tabular(size * 0.20, weight: .heavy))
                    .foregroundStyle(overdue ? Theme.red : Theme.ink)
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Text(centerUnit)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(2).multilineTextAlignment(.center)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: size * 0.54)
        }
        .frame(width: size, height: size)
        .padding(4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(centerValue) \(centerUnit)")
    }
}

struct ProgressTrack: View {
    let fraction: Double
    var height: CGFloat = 8
    var overdue: Bool = false
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceMuted)
                Capsule()
                    .fill(overdue ? AnyShapeStyle(Theme.red)
                                  : AnyShapeStyle(Theme.accentGradient))
                    .frame(width: max(height, geo.size.width * min(max(fraction, 0), 1)))
            }
        }
        .frame(height: height)
    }
}

/// Bright poster art by body/model; user photo overrides.
enum PosterArt {
    static func name(for vehicle: Vehicle?) -> String {
        guard let vehicle else { return "PosterDesert" }
        let text = (vehicle.name + " " + vehicle.make + " " + vehicle.model + " " + vehicle.trim)
            .lowercased()
        if ["patrol", "armada", "yukon", "tahoe", "expedition", "sequoia"].contains(where: text.contains) {
            return "PosterCoast"
        }
        if ["cruiser", "prado", "fortuner", "wrangler", "defender", "hilux", "pickup"]
            .contains(where: text.contains) || vehicle.kind == .truck {
            return "PosterDesert"
        }
        if ["camry", "corolla", "accord", "civic", "altima", "sonata", "sedan", "model 3", "model s"]
            .contains(where: text.contains)
            || vehicle.kind == .electric || vehicle.kind == .hybrid {
            return "PosterCity"
        }
        switch vehicle.kind {
        case .motorcycle: return "PosterCoast"
        case .car, .other:
            let hash = vehicle.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            return ["PosterDesert", "PosterCoast", "PosterCity"][hash % 3]
        default: return "PosterDesert"
        }
    }
}

struct HeroImage: View {
    var height: CGFloat = 210
    var body: some View {
        Image("PosterDesert")
            .resizable().scaledToFill()
            .frame(height: height).frame(maxWidth: .infinity)
            .clipped()
            .accessibilityHidden(true)
    }
}

struct VehiclePoster: View {
    let photo: UIImage?
    var vehicle: Vehicle? = nil
    var height: CGFloat = 440
    var width: CGFloat? = nil
    var radius: CGFloat = Theme.Radius.medium
    var body: some View {
        Group {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Image(PosterArt.name(for: vehicle)).resizable().scaledToFill()
            }
        }
        .frame(width: width, height: height)
        .frame(maxWidth: width == nil ? .infinity : nil)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

struct HealthStars: View {
    let score: Double
    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: Double(i) <= score.rounded() ? "star.fill" : "star")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.accent)
            }
            Text(String(format: "%.1f", score))
                .font(Theme.tabular(13, weight: .bold))
                .foregroundStyle(Theme.secondary)
                .padding(.leading, 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: "%.1f", score))
    }
}

struct EmptyState: View {
    @EnvironmentObject var store: Store
    let icon: String; let title: String; let message: String
    var body: some View {
        VStack(spacing: 12) {
            IconTile(name: icon, size: 64)
            Text(title)
                .font(Theme.headline(18, arabic: store.data.settings.language == "ar"))
                .foregroundStyle(Theme.ink)
            if !message.isEmpty {
                Text(message).font(Theme.small)
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.xl)
        .padding(.horizontal, Theme.Space.l)
        .panel(padding: Theme.Space.l)
    }
}

struct PrimaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                if let icon { Image(systemName: icon).font(.system(size: 15, weight: .bold)) }
                Text(title).font(.system(size: 16, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(Theme.onPrimary)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.primary, in: Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

struct SecondaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.s) {
                if let icon { Image(systemName: icon).font(.system(size: 15, weight: .bold)) }
                Text(title).font(.system(size: 16, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct Chip: View {
    let text: String; let selected: Bool; let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .padding(.horizontal, 16).padding(.vertical, 9)
                .foregroundStyle(selected ? Theme.onPrimary : Theme.ink)
                .background(selected ? AnyShapeStyle(Theme.primary)
                                     : AnyShapeStyle(Theme.surface), in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? Color.clear : Theme.line,
                                                lineWidth: 1))
                .frame(minHeight: 40)
        }
        .buttonStyle(PressStyle())
    }
}

/// Glassy frosted readout chip over poster: real material blur.
struct GlassChip: View {
    let icon: String
    let label: String
    let value: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 1) {
                Text(label.uppercased())
                    .font(.system(size: 9, weight: .bold)).tracking(1.1)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
                Text(value)
                    .font(Theme.tabular(15, weight: .heavy))
                    .foregroundStyle(.white)
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(.ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(Color.black.opacity(0.28),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Color.white.opacity(0.28), lineWidth: 1))
    }
}

struct AppBackground: View {
    var body: some View {
        Theme.bg.ignoresSafeArea().accessibilityHidden(true)
    }
}
