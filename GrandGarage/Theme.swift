import SwiftUI
import UIKit

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self { case .system: return nil; case .light: return .light; case .dark: return .dark }
    }
}

/// Grand Garage — Motive layout made ours (Abdulrahman's pick, v3).
/// Source: "Motive — Car Rental Mobile App UI Kit [FREE VERSION]"
/// by So6 Design, Figma Community, CC BY 4.0 (credit in Settings).
/// Applied in our identity: dark charcoal canvas, stock car photo
/// hero card, pill status tags, spec/stat row, white primary CTA
/// card, light pair included. Icons: Phosphor duotone (MIT).
/// Hero photo: AJ Ahamad via Pexels (free use); the user's own
/// vehicle photo overrides it. No drawn cars, no invented design.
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

    static let bg = dyn(0xF4F4F5, 0x18181B)
    static let surface = dyn(0xFFFFFF, 0x232329)
    static let surfaceMuted = dyn(0xECECF0, 0x2C2C33)
    static let line = dyn(0xE4E4E7, 0x34343C)
    static let ink = dyn(0x18181B, 0xFFFFFF)
    static let secondary = dyn(0x5F5F68, 0xA8A8B3)
    static let muted = secondary
    /// Motive accent is monochrome: white CTA on charcoal, charcoal
    /// CTA on light. Amber survives only as a service-status lamp.
    static let accent = dyn(0x18181B, 0xFFFFFF)
    static let accentText = dyn(0x18181B, 0xFFFFFF)
    static let accentDeep = accentText
    static let accentSoft = dyn(0xECECF0, 0x2C2C33)
    static let onAccent = dyn(0xFFFFFF, 0x18181B)
    static let charcoal = hex(0x232329)
    static let primary = dyn(0x18181B, 0xFFFFFF)
    static let onPrimary = dyn(0xFFFFFF, 0x18181B)
    static let onCharcoal = hex(0xFFFFFF)
    static let silver = secondary
    /// Grand Garage brand accent: champagne brass. Ours, not Motive's
    /// monochrome — used sparingly with meaning only: selected tab,
    /// current-month chart bar, best-value badge, wordmark dot,
    /// hero eyebrow. Never a fill for whole cards, never neon.
    static let brand = dyn(0x8A5A00, 0xE3B341)
    static let brandSoft = dyn(0xF5EAD2, 0x3A3220)
    static let amber = dyn(0xB45309, 0xF08C00)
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

    /// Motive chrome: charcoal nav/tab surfaces, white selected
    /// tab, quiet gray unselected. Light pair mirrors it.
    @MainActor static func configureAppearance() {
        let bgUI = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0x18181B) : UIColor(hexInt: 0xF4F4F5) }
        let inkUI = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0xFFFFFF) : UIColor(hexInt: 0x18181B) }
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
        UINavigationBar.appearance().tintColor = inkUI
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0x232329) : UIColor(hexInt: 0xFFFFFF) }
        tab.shadowColor = .clear
        let selected = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0xE3B341) : UIColor(hexInt: 0x8A5A00) } // brand brass selected tab
        let unselected = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0x8E8E99) : UIColor(hexInt: 0x8A8A93) }
        let tabFont = UIFont.systemFont(ofSize: 11, weight: .semibold)
        for item in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance,
                     tab.compactInlineLayoutAppearance] {
            item.selected.iconColor = selected
            item.selected.titleTextAttributes = [.foregroundColor: selected, .font: tabFont]
            item.normal.iconColor = unselected
            item.normal.titleTextAttributes = [.foregroundColor: unselected, .font: tabFont]
            item.selected.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: 0)
            item.normal.titlePositionAdjustment = UIOffset(horizontal: 0, vertical: 0)
        }
        // Segmented controls (language/region): one font, centred titles.
        let segFont = UIFont.systemFont(ofSize: 15, weight: .semibold)
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.font: segFont, .foregroundColor: inkUI], for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.font: segFont, .foregroundColor: inkUI], for: .selected)
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        let surfaceUI = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hexInt: 0x232329) : UIColor(hexInt: 0xFFFFFF) }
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

/// Motive card: flat charcoal/white fill, radius 20, no gloss.
struct Panel: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = Theme.Radius.medium
    func body(content: Content) -> some View {
        content.padding(padding)
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Theme.line.opacity(0.55), lineWidth: 1))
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
        // Our wordmark: heavy tight type + brass full stop.
        HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text(store.t("Grand Garage"))
                .font(.system(size: size, weight: .heavy))
                .tracking(-0.5)
                .foregroundStyle(onPhoto ? .white : Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Circle().fill(Theme.brand)
                .frame(width: size * 0.22, height: size * 0.22)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Plain section title, sentence case.
/// + caps label.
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

/// Phosphor duotone icon (MIT, asset catalog Ph* images, template
/// rendering). SF Symbol names map to Phosphor where we ship the
/// asset; anything unmapped falls back to the SF Symbol.
struct ReadyIcon: View {
    let systemName: String
    var size: CGFloat = 24
    static func asset(for name: String) -> String? {
        switch name {
        case "bell", "bell.fill": return "PhBell"
        case "fuelpump", "fuelpump.fill": return "PhGasPump"
        case "wrench.and.screwdriver", "wrench.and.screwdriver.fill": return "PhWrench"
        case "receipt", "receipt.fill": return "PhReceipt"
        case "doc.viewfinder", "scan": return "PhScan"
        case "wallet": return "PhWallet"
        case "list.bullet": return "PhListBullets"
        case "shield.check": return "PhShieldCheck"
        case "coins": return "PhCoins"
        case "calendar", "calendar.badge.clock": return "PhCalendarPlus"
        case "house", "house.fill": return "PhHouse"
        case "car", "car.fill": return "PhWarehouse"
        case "chart.bar", "chart.bar.fill": return "PhChartLine"
        case "gearshape", "gearshape.fill": return "PhGear"
        default: return nil
        }
    }
    var body: some View {
        Group {
            if let asset = Self.asset(for: systemName) {
                Image(asset)
                    .renderingMode(.template)
                    .interpolation(.high)
                    .resizable().scaledToFit()
            } else {
                Image(systemName: systemName)
                    .font(.system(size: size * 0.82, weight: .medium))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Motive icon tile: muted charcoal rounded square, white glyph.
struct IconTile: View {
    let name: String
    var size: CGFloat = 48
    var body: some View {
        ReadyIcon(systemName: name, size: size * 0.46)
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Theme.surfaceMuted,
                        in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct RowIcon: View {
    let name: String
    var color: Color = Theme.accentText
    var body: some View {
        ReadyIcon(systemName: name, size: 22)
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
        // Centring rule: icon, label, value and sub are each dead
        // centre in the box, fixed heights, nothing touches edges.
        VStack(alignment: .center, spacing: 6) {
            ReadyIcon(systemName: icon, size: 22)
                .foregroundStyle(Theme.secondary)
                .frame(height: 26)
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, minHeight: 18)
                .padding(.horizontal, 6)
            Text(value)
                .font(Theme.tabular(21, weight: .bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit().multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.45)
                .frame(maxWidth: .infinity, minHeight: 28)
                .padding(.horizontal, 6)
            if let sub {
                Text(sub).font(Theme.caption).foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, minHeight: 16)
                    .padding(.horizontal, 6)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 118)
        .panel(padding: 14)
    }
}

struct StatBlock: View {
    @EnvironmentObject var store: Store
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .center, spacing: 3) {
            Text(value)
                .font(Theme.tabular(22, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .monospacedDigit().multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, minHeight: 30)
                .padding(.horizontal, 6)
            Text(label).font(Theme.caption)
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, minHeight: 17)
                .padding(.horizontal, 6)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Service ring: amber status arc, real data.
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
                .stroke(overdue ? Theme.red : Theme.amber,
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
    var color: Color? = nil
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceMuted)
                Capsule()
                    .fill(overdue ? AnyShapeStyle(Theme.red)
                                  : AnyShapeStyle(color ?? Theme.amber))
                    .frame(width: max(height, geo.size.width * min(max(fraction, 0), 1)))
            }
        }
        .frame(height: height)
    }
}

/// Default hero: stock desert SUV photo (AJ Ahamad via Pexels,
/// free use). The user's own vehicle photo always overrides it.
/// No drawn cars anywhere.
enum PosterArt {
    static let hero = "HeroSUV"          // AJ Ahamad, Pexels
    static let sunset = "DesertSunset"   // Stephane Hurbe, Pexels 2417260
    static let twilight = "DesertTwilight" // Christian Alemu, Pexels 20169382
    static func name(for vehicle: Vehicle?) -> String { hero }
}

struct HeroImage: View {
    var height: CGFloat = 210
    var asset: String = PosterArt.hero
    var body: some View {
        Image(asset)
            .resizable().scaledToFill()
            .frame(height: height).frame(maxWidth: .infinity)
            .clipped()
            .accessibilityHidden(true)
    }
}

struct VehiclePoster: View {
    let photo: UIImage?
    var vehicle: Vehicle? = nil
    /// Stock fallback when the user has no photo of their own.
    var fallbackAsset: String = PosterArt.hero
    var height: CGFloat = 440
    var width: CGFloat? = nil
    var radius: CGFloat = Theme.Radius.medium
    var body: some View {
        Group {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Image(fallbackAsset).resizable().scaledToFill()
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
                    .foregroundStyle(Theme.amber)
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
        VStack(spacing: 14) {
            ReadyIcon(systemName: icon, size: 34)
                .foregroundStyle(Theme.brand)
                .frame(width: 76, height: 76)
                .background(Theme.brandSoft,
                            in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .accessibilityHidden(true)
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
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: Theme.Space.s) {
                if let icon { ReadyIcon(systemName: icon, size: 20) }
                Text(title).font(.system(size: 16, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(Theme.onPrimary)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Theme.primary,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressStyle())
    }
}

struct SecondaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            HStack(spacing: Theme.Space.s) {
                if let icon { ReadyIcon(systemName: icon, size: 20) }
                Text(title).font(.system(size: 16, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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
        Button { Haptics.tap(); action() } label: {
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .foregroundStyle(selected ? Theme.onPrimary : Theme.ink)
                .background(selected ? AnyShapeStyle(Theme.primary)
                                     : AnyShapeStyle(Theme.surfaceMuted), in: Capsule())
        }
        .buttonStyle(PressStyle())
    }
}

/// Motive status pill: white selected pill / muted pill, centred.
struct StatusPill: View {
    let text: String
    var selected: Bool = false
    /// Status lamp colour, only ever with meaning:
    /// green all good, amber due soon, red overdue.
    var dot: Color? = nil
    var body: some View {
        HStack(spacing: 7) {
            if let dot {
                Circle().fill(dot).frame(width: 9, height: 9)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(selected ? Theme.onPrimary : Theme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.62)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(selected ? Theme.primary : Theme.surfaceMuted, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// Centred stat box: label over value, both dead centre in a
/// fixed-height muted box. Long Arabic labels and big SAR
/// values scale down inside the padding, never touch edges.
struct CentredStatBox: View {
    let label: String
    let value: String
    var valueColor: Color = Theme.ink
    var body: some View {
        VStack(alignment: .center, spacing: 3) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 17)
            Text(value)
                .font(Theme.tabular(16, weight: .bold))
                .foregroundStyle(valueColor)
                .monospacedDigit().multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.45)
                .frame(maxWidth: .infinity, minHeight: 23)
        }
        .padding(.horizontal, 8).padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 68)
        .background(Theme.surfaceMuted,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }
}

struct AppBackground: View {
    var body: some View {
        Theme.bg.ignoresSafeArea().accessibilityHidden(true)
    }
}

// MARK: - Haptics
/// Subtle, consistent haptics. On by default; respects the
/// "hapticsEnabled" preference wherever a settings toggle exists.
enum Haptics {
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: "hapticsEnabled") == nil
            || UserDefaults.standard.bool(forKey: "hapticsEnabled")
    }
    static func tap() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
    }
    static func medium() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }
    static func selection() {
        guard enabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func warning() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
    static func error() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

/// iPad / large-screen content column: never a stretched phone.
/// Content caps at 880pt and centres; phones are unaffected.
struct ContentColumn: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: 880)
            .frame(maxWidth: .infinity)
    }
}
extension View {
    func contentColumn() -> some View { modifier(ContentColumn()) }
}

/// Centred value box for forms (v5 Add fuel): label above, big
/// tabular value dead centre inside a fixed-height surface box.
/// Unit sits centred under the value, never crowding the digits.
struct CentredValueField: View {
    let label: String
    @Binding var value: Double
    var unit: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.secondary)
                .lineLimit(1).minimumScaleFactor(0.7)
            VStack(alignment: .center, spacing: 2) {
                TextField("0", value: $value, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(Theme.tabular(24, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, minHeight: 34)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 17)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1))
        }
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}
