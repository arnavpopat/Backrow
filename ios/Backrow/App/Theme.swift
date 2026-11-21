import SwiftUI
import UIKit
import CoreText

// The whole look of Backrow lives here: neutral warm base, one accent used sparingly,
// Geist type, big light numbers, mono metadata, large soft cards, dark pill buttons.
// Views should only use these tokens, never their own colors or fonts.

enum Theme {
    // MARK: Colors

    /// Warm off-white screen background.
    static let paper = Color(red: 0.949, green: 0.937, blue: 0.918)
    /// Cards on the light screen.
    static let surface = Color.white
    /// Wells inside cards (progress tracks, quiz options).
    static let sunken = Color(red: 0.918, green: 0.906, blue: 0.886)
    /// Near-black for text and buttons.
    static let ink = Color(red: 0.082, green: 0.078, blue: 0.071)
    static let inkSecondary = Color(red: 0.400, green: 0.388, blue: 0.369)
    static let inkTertiary = Color(red: 0.600, green: 0.588, blue: 0.565)
    static let hairline = Color(red: 0.082, green: 0.078, blue: 0.071).opacity(0.08)
    /// The one accent. Use for a card-title dot, the primary action's icon, the latest mark.
    static let accent = Color(red: 1.000, green: 0.361, blue: 0.161)
    /// Dark hero card.
    static let hero = Color(red: 0.102, green: 0.098, blue: 0.090)
    static let onHero = Color.white
    static let onHeroSecondary = Color.white.opacity(0.6)
    static let onHeroTertiary = Color.white.opacity(0.38)
    static let onHeroLine = Color.white.opacity(0.12)
    /// Errors and destructive actions.
    static let danger = Color(red: 0.780, green: 0.220, blue: 0.180)
    /// "Correct" and "ready" status dot.
    static let ok = Color(red: 0.300, green: 0.750, blue: 0.450)

    // MARK: Shape and spacing

    enum Radius {
        static let card: CGFloat = 24
        static let inner: CGFloat = 18
        static let small: CGFloat = 12
    }

    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 28
        /// Side padding of every screen.
        static let screen: CGFloat = 20
    }

    /// Room to leave at the bottom of scrolling screens so the floating tab bar never covers content.
    static let tabBarClearance: CGFloat = 96
}

// MARK: - Type

enum GeistWeight {
    case light, regular, medium, semibold

    var postScriptName: String {
        switch self {
        case .light: return "Geist-Light"
        case .regular: return "Geist-Regular"
        case .medium: return "Geist-Medium"
        case .semibold: return "Geist-SemiBold"
        }
    }

    var systemWeight: Font.Weight {
        switch self {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        }
    }

    var uiWeight: UIFont.Weight {
        switch self {
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        }
    }
}

/// Registers the bundled Geist fonts once at first use, so no Info.plist entry is needed.
/// If a font file is missing, text falls back to SF Pro / SF Mono.
enum FontRegistry {
    static let available: Set<String> = {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        let names = ["Geist-Light", "Geist-Regular", "Geist-Medium", "Geist-SemiBold",
                     "GeistMono-Regular", "GeistMono-Medium"]
        return Set(names.filter { UIFont(name: $0, size: 12) != nil })
    }()

    static func register() {
        _ = available.count
    }
}

extension Font {
    /// Geist at a design size that still scales with Dynamic Type.
    static func geist(_ size: CGFloat, _ weight: GeistWeight = .regular,
                      relativeTo style: Font.TextStyle = .body) -> Font {
        if FontRegistry.available.contains(weight.postScriptName) {
            return .custom(weight.postScriptName, size: size, relativeTo: style)
        }
        return .system(size: size, weight: weight.systemWeight)
    }

    /// Geist Mono for metadata labels.
    static func geistMono(_ size: CGFloat, medium: Bool = false) -> Font {
        let name = medium ? "GeistMono-Medium" : "GeistMono-Regular"
        if FontRegistry.available.contains(name) {
            return .custom(name, size: size, relativeTo: .caption)
        }
        return .system(size: size, weight: medium ? .medium : .regular, design: .monospaced)
    }

    /// Big numbers: light weight, 44 to 80 pt.
    static func metric(_ size: CGFloat) -> Font {
        .geist(size, .light, relativeTo: .largeTitle)
    }

    /// Screen titles, 28 medium.
    static var screenTitle: Font { .geist(28, .medium, relativeTo: .title) }
    /// Hero titles, 24 medium.
    static var heroTitle: Font { .geist(24, .medium, relativeTo: .title2) }
    /// Card and section titles.
    static var cardTitle: Font { .geist(16, .medium, relativeTo: .headline) }
    static var bodyText: Font { .geist(16, .regular, relativeTo: .body) }
    static var bodyStrong: Font { .geist(16, .medium, relativeTo: .body) }
    static var smallText: Font { .geist(14, .regular, relativeTo: .callout) }
    static var smallStrong: Font { .geist(14, .medium, relativeTo: .callout) }
    static var fineText: Font { .geist(13, .regular, relativeTo: .footnote) }
    /// Reading text: larger and looser, for explanations and flashcards.
    static var readingText: Font { .geist(19, .regular, relativeTo: .body) }
    /// Reading headings.
    static var readingTitle: Font { .geist(30, .medium, relativeTo: .title) }
}

extension UIFont {
    static func geist(_ size: CGFloat, _ weight: GeistWeight) -> UIFont {
        UIFont(name: weight.postScriptName, size: size) ?? .systemFont(ofSize: size, weight: weight.uiWeight)
    }
}

// MARK: - Small building blocks

/// Monospaced uppercase metadata label: "SCIENCE · 5 MIN".
struct MetaLabel: View {
    let text: String
    let color: Color

    init(_ text: String, color: Color = Theme.inkSecondary) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text)
            .font(.geistMono(11))
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}

/// Card title with the small accent square in front.
struct CardTitle: View {
    let text: String
    let color: Color

    init(_ text: String, color: Color = Theme.ink) {
        self.text = text
        self.color = color
    }

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Theme.accent)
                .frame(width: 8, height: 8)
            Text(text)
                .font(.cardTitle)
                .foregroundStyle(color)
        }
    }
}

/// Big light number with a small unit beside it: "12 days".
struct MetricText: View {
    let value: String
    var unit: String? = nil
    var size: CGFloat = 64
    var color: Color = Theme.ink
    var unitColor: Color = Theme.inkSecondary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value)
                .font(.metric(size))
                .tracking(-size * 0.03)
                .monospacedDigit()
                .foregroundStyle(color)
            if let unit {
                Text(unit)
                    .font(.geist(max(13, size * 0.22), .regular, relativeTo: .footnote))
                    .foregroundStyle(unitColor)
            }
        }
    }
}

/// The small circular "↗" in a card's top-right corner.
struct ArrowBadge: View {
    var onHero: Bool = false

    var body: some View {
        Image(systemName: "arrow.up.right")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(onHero ? Theme.onHero : Theme.ink)
            .frame(width: 28, height: 28)
            .overlay(Circle().strokeBorder(onHero ? Theme.onHeroLine : Theme.hairline, lineWidth: 1))
    }
}

/// Small status dot, as in "● READY".
struct StatusDot: View {
    var color: Color = Theme.ok

    var body: some View {
        Circle().fill(color).frame(width: 6, height: 6)
    }
}

// MARK: - Buttons

/// Dark pill. With an icon it gets the accent circle on the left; `status` shows in mono on the right.
struct PrimaryButtonStyle: ButtonStyle {
    var icon: String? = nil
    var status: String? = nil
    /// White pill, for dark screens.
    var inverted: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonBody(configuration: configuration, icon: icon, status: status, inverted: inverted)
    }
}

private struct PrimaryButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let icon: String?
    let status: String?
    let inverted: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.accent))
            }
            if icon == nil && status == nil {
                configuration.label
                    .font(.bodyStrong)
                    .foregroundStyle(inverted ? Theme.ink : Theme.onHero)
                    .frame(maxWidth: .infinity)
            } else {
                configuration.label
                    .font(.bodyStrong)
                    .foregroundStyle(inverted ? Theme.ink : Theme.onHero)
                Spacer(minLength: 8)
            }
            if let status {
                MetaLabel(status, color: inverted ? Theme.inkSecondary : Theme.onHeroSecondary)
                    .lineLimit(1)
                    .padding(.trailing, 8)
            }
        }
        .padding(.leading, icon == nil ? 20 : 9)
        .padding(.trailing, icon == nil ? 20 : 12)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(Capsule().fill(inverted ? Theme.onHero : Theme.ink))
        .contentShape(Capsule())
        .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.35)
        .scaleEffect(configuration.isPressed ? 0.985 : 1)
        .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Outlined white pill on light screens.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.bodyStrong)
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(Theme.surface))
            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

// MARK: - Cards

extension View {
    /// White card with a large radius and a hairline edge. No shadow, no glow.
    func cardStyle(padding: CGFloat = Theme.Space.xl) -> some View {
        self
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1))
    }

    /// The one dark card on a light screen, with a faint dot grid.
    func heroCardStyle(padding: CGFloat = Theme.Space.xl) -> some View {
        self
            .padding(padding)
            .background(
                ZStack {
                    Theme.hero
                    DotGrid(color: Theme.onHero.opacity(0.07))
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            )
    }

    /// Paper background behind a whole screen.
    func screenBackground() -> some View {
        self.background(Theme.paper.ignoresSafeArea())
    }
}

/// Faint dot grid used behind hero elements.
struct DotGrid: View {
    var color: Color = Theme.ink.opacity(0.06)
    var spacing: CGFloat = 14

    var body: some View {
        Canvas { context, size in
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x - 0.9, y: y - 0.9, width: 1.8, height: 1.8)),
                                 with: .color(color))
                    x += spacing
                }
                y += spacing
            }
        }
        .allowsHitTesting(false)
    }
}

/// Screen header: mono metadata line over a medium title.
struct ScreenHeader: View {
    let meta: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            MetaLabel(meta)
            Text(title)
                .font(.screenTitle)
                .foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - App-wide appearance

enum AppAppearance {
    /// Registers fonts and gives pushed screens' navigation bars Geist titles on paper.
    static func apply() {
        FontRegistry.register()
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Theme.paper)
        appearance.shadowColor = .clear
        appearance.titleTextAttributes = [.font: UIFont.geist(17, .medium),
                                          .foregroundColor: UIColor(Theme.ink)]
        appearance.largeTitleTextAttributes = [.font: UIFont.geist(32, .medium),
                                               .foregroundColor: UIColor(Theme.ink)]
        let button = UIBarButtonItemAppearance()
        button.normal.titleTextAttributes = [.font: UIFont.geist(16, .regular),
                                             .foregroundColor: UIColor(Theme.ink)]
        appearance.buttonAppearance = button
        appearance.doneButtonAppearance = button
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().compactAppearance = appearance
    }
}

/// Dates for header metadata, e.g. "Wed · 18 Nov".
enum MetaDate {
    static var today: String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEE d MMM")
        return formatter.string(from: Date()).replacingOccurrences(of: ",", with: " ·")
    }

    /// "18 Nov" for list rows.
    static func short(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("d MMM")
        return formatter.string(from: date)
    }
}

// MARK: - Progress and levels

/// Thin accent progress line.
struct ProgressBar: View {
    let value: Double
    var onHero = true

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(onHero ? Theme.onHeroLine : Theme.hairline)
                Capsule().fill(Theme.accent)
                    .frame(width: max(0, min(1, value)) * proxy.size.width)
            }
        }
        .frame(height: 4)
        .animation(.easeOut(duration: 0.3), value: value)
    }
}

/// Recent microphone levels as thin bars. The newest bar is the accent; the rest are quiet.
struct LevelBars: View {
    /// 0 to 1, oldest first.
    let levels: [Float]
    var onHero = true

    var body: some View {
        GeometryReader { proxy in
            let count = max(levels.count, 1)
            let gap: CGFloat = 3
            let width = max(1.5, (proxy.size.width - gap * CGFloat(count - 1)) / CGFloat(count))
            HStack(alignment: .center, spacing: gap) {
                ForEach(Array(levels.enumerated()), id: \.offset) { index, level in
                    Capsule()
                        .fill(index == levels.count - 1 ? Theme.accent : (onHero ? Theme.onHeroSecondary : Theme.inkTertiary))
                        .frame(width: width, height: max(3, CGFloat(level) * proxy.size.height))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        }
        .accessibilityHidden(true)
    }
}

/// "52:07" or "1:02:07".
enum TimeText {
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    /// "52 min", "1 h 4 min".
    static func short(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }
}
