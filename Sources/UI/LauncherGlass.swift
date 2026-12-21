import SwiftUI

/// Shared glass treatment for launcher cards, form rows, and navigation.
/// The user's appearance setting applies consistently on every screen.
struct LauncherGlass: ViewModifier {
    var radius: CGFloat = LuxeDesign.surfaceRadius
    var selected = false
    @AppStorage("design.glass") private var glass = true

    @ViewBuilder func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), glass {
            content
                .background(selected ? LuxeColor.primary.opacity(0.22) : .clear,
                            in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    @ViewBuilder private func fallback(_ content: Content) -> some View {
        if glass {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .background(selected ? LuxeColor.primary.opacity(0.22) : .clear,
                            in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(.white.opacity(0.12), lineWidth: 1))
        } else {
            content
                .background(selected ? LuxeColor.dark : LuxeColor.bgSurface,
                            in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(selected ? LuxeColor.primary : LuxeColor.bgBorder, lineWidth: 1))
        }
    }
}

extension View {
    func launcherGlass(radius: CGFloat = LuxeDesign.controlRadius, selected: Bool = false) -> some View {
        modifier(LauncherGlass(radius: radius, selected: selected))
    }
}

/// A translucent List/Form row lets the shared wallpaper show through on iPad.
struct LauncherFormRowBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: LuxeDesign.controlRadius, style: .continuous).fill(.clear)
            .launcherGlass(radius: LuxeDesign.controlRadius)
            .padding(.vertical, 1)
            .clipShape(RoundedRectangle(cornerRadius: LuxeDesign.controlRadius, style: .continuous))
    }
}

/// Uses the same saved wallpaper and readability overlay on root and detail pages.
struct LauncherBackdrop: View {
    @AppStorage("design.backgroundVersion") private var backgroundVersion = 0
    @AppStorage("design.accent") private var accent = "gold"
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topTrailing) {
                LuxeColor.bgDark
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped().accessibilityHidden(true)
                    Color.black.opacity(0.58)
                } else {
                    Circle().fill(LuxeColor.primary.opacity(0.12)).blur(radius: 100)
                        .frame(width: 400, height: 400).offset(x: 140, y: -220)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
        .ignoresSafeArea()
        .task(id: backgroundVersion) {
            image = UIImage(contentsOfFile: LauncherBackground.fileURL.path)
        }
        .accessibilityHidden(true)
    }
}
