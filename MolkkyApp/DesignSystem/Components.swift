import SwiftUI

// MARK: - Screen scaffolding

/// Standard dark screen background used app-wide.
struct MolkkyBackground: View {
    var body: some View {
        Palette.forest.ignoresSafeArea()
    }
}

/// Every screen animates in: content fades + slides up ~15pt on appear.
/// (Tuned to ~280ms — a literal 2ms is imperceptible.)
struct ScreenEntrance: ViewModifier {
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 15)
            .onAppear {
                shown = false
                withAnimation(.easeOut(duration: 0.28)) { shown = true }
            }
    }
}

extension View {
    func screenEntrance() -> some View { modifier(ScreenEntrance()) }
}

/// Signature "writing on" reveal for Momo-script headers: a soft-edged
/// left-to-right wipe that unveils the script as if a pen were drawing it.
/// The feathered mask edge keeps the cursive letter-joins intact (splitting a
/// connected script per-character would break them). Replays on each appear;
/// snaps fully open under Reduce Motion.
struct MomoScriptReveal: ViewModifier {
    var duration: Double = 0.85
    var delay: Double = 0.1
    private let feather: CGFloat = 0.16   // the soft pen tip trailing the reveal edge
    // Momo's swashes and descenders draw outside the text's layout box, so the mask
    // has to reach past it or they get sliced off. Doesn't affect layout.
    private let overhang: CGFloat = 32
    @State private var progress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Fully revealed only once the feather has slid off the right edge — otherwise
    // the trailing letters stay parked under the fade and never become opaque.
    private var revealed: CGFloat { 1 + feather }

    func body(content: Content) -> some View {
        content
            .mask(
                GeometryReader { geo in
                    LinearGradient(
                        stops: [
                            .init(color: .white, location: 0),
                            .init(color: .white, location: min(max(progress - feather, 0), 1)),
                            .init(color: .clear, location: min(max(progress, 0.0001), 1)),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                .padding(-overhang)
            )
            .onAppear {
                guard !reduceMotion else { progress = revealed; return }
                progress = 0
                withAnimation(.easeInOut(duration: duration).delay(delay)) {
                    progress = revealed
                }
            }
    }
}

extension View {
    /// Reveal a Momo-script header as if it's being signed in.
    func momoScriptReveal(duration: Double = 0.85, delay: Double = 0.1) -> some View {
        modifier(MomoScriptReveal(duration: duration, delay: delay))
    }
}

extension String {
    /// Text clips glyphs at its own width, which shaves the exit stroke off Momo's last
    /// letter. A no-break space per line gives it room (both ends when centered).
    func momoTailRoom(centered: Bool = false) -> String {
        components(separatedBy: "\n")
            .map { (centered ? "\u{00A0}" : "") + $0 + "\u{00A0}" }
            .joined(separator: "\n")
    }
}

/// Big signature screen title + optional subtitle.
struct ScreenTitle: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.momoTailRoom())
                .font(.molkkyHeader(52))
                .lineLimit(1)                  // keep long titles (e.g. Wooden Bowling) on one line
                .minimumScaleFactor(0.5)       // …shrinking to fit instead of wrapping
                .foregroundStyle(Palette.cream)
                .momoScriptReveal()
            if let subtitle {
                Text(subtitle)
                    .font(.suseExtraLight(14))
                    .foregroundStyle(Palette.sage)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Buttons

struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.suseExtraBold(16))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .foregroundStyle(Palette.forest)
            .background(Palette.lime, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct GhostButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.suseSemiBold(15))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .foregroundStyle(Palette.cream)
                .background(Palette.cream.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Palette.cream.opacity(0.16), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Avatar

struct InitialsBadge: View {
    let name: String
    var highlighted: Bool = false
    var size: CGFloat = 40
    /// Optional per-player accent; nil uses brand lime (unchanged default).
    var tint: Color? = nil

    @Environment(\.self) private var environment

    private var accent: Color { tint ?? Palette.lime }

    private var luminance: Float {
        let c = accent.resolve(in: environment)
        return 0.2126 * c.linearRed + 0.7152 * c.linearGreen + 0.0722 * c.linearBlue
    }
    /// Dark accents (forest, teal) vanish as a tint on the dark rows, so they're always solid.
    private var isDark: Bool { luminance < 0.1 }
    private var isSolid: Bool { highlighted || isDark }
    /// Letter color on a solid accent: forest on light accents, cream on dark ones.
    private var onAccent: Color { luminance > 0.3 ? Palette.forest : Palette.cream }

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first }.map(String.init).joined().uppercased()
    }

    var body: some View {
        Text(initials)
            .font(.suseExtraBold(size * 0.36))
            .foregroundStyle(isSolid ? onAccent : accent)
            .frame(width: size, height: size)
            .background(
                Circle().fill(isSolid ? accent : accent.opacity(0.16))
                    .overlay(Circle().stroke(Palette.cream.opacity(isDark ? 0.18 : 0), lineWidth: 1))
            )
    }
}

// MARK: - Run-to-target meter

struct RunMeter: View {
    let score: Int
    let target: Int
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.forestDeep.opacity(0.6))
                Capsule()
                    .fill(Palette.lime)
                    .frame(width: geo.size.width * CGFloat(min(1, Double(score) / Double(max(target, 1)))))
            }
        }
        .frame(height: 9)
    }
}

// MARK: - Running on a Mac

/// When the iPhone app runs in a Mac window there's no on-screen keyboard, but the
/// system still lays its typing bar over the bottom of the window while a text field
/// is focused, without reporting it as a safe area. Reserve that strip ourselves so
/// the last row and the main button stay reachable. Does nothing on iPhone.
struct MacTypingBarRoom: ViewModifier {
    private static let isOnMac = ProcessInfo.processInfo.isiOSAppOnMac
    private let barHeight: CGFloat = 48
    @State private var typing = false

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.bottom, typing ? barHeight : 0)
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { _ in
                if Self.isOnMac { typing = true }
            }
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidEndEditingNotification)) { _ in
                typing = false
            }
    }
}

extension View {
    func macTypingBarRoom() -> some View { modifier(MacTypingBarRoom()) }
}
