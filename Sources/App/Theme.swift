import SwiftUI

/// Shared geometry for every interactive control. A single radius keeps all four
/// corners of buttons, pickers, and option rows consistent throughout Luxe.
enum LuxeDesign {
    static let controlRadius: CGFloat = 12
    static let surfaceRadius: CGFloat = 20
}

/// Obsidian, ivory, and champagne-gold palette for Luxe's refined interface.
enum LuxeColor {
    // Internal type name is retained for source compatibility; the visual system is Luxe.
    static let orange       = hex(0xD8B878)
    static let bgDim        = hex(0x090908, alpha: 0.68)
    static let luxe        = hex(0xC9A96E)
    static let bgDark       = hex(0x090908)
    static let bgSurface    = hex(0x171613)
    static let bgBorder     = hex(0x40382A)
    static let bgItem       = hex(0x11100E)
    static let textMain     = hex(0xF5F0E6)
    static let textSub      = hex(0xB9AE9A)
    static let green        = hex(0x8CC9A0)   // success state
    static let red          = hex(0xE87575)
    static let warnBg       = hex(0x2B1918)

    static var primary: Color {
        let selected = UserDefaults.standard.string(forKey: "design.accent") ?? "gold"
        return hex(LauncherAccent.rgb(from: selected) ?? LauncherAccent.defaultRGB)
    }
    static var onPrimary: Color {
        let value = LauncherAccent.rgb(from: UserDefaults.standard.string(forKey: "design.accent") ?? "gold") ?? LauncherAccent.defaultRGB
        func linear(_ component: UInt32) -> Double {
            let channel = Double(component) / 255
            return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear((value >> 16) & 255) + 0.7152 * linear((value >> 8) & 255) + 0.0722 * linear(value & 255)
        return luminance > 0.179 ? .black : .white
    }
    static let light        = hex(0xE6D2A6)
    static let dark         = hex(0x554321)
    static let accent       = hex(0xF2DDAF)

    static let tagRelease   = hex(0xD8B878)
    static let tagSnapshot  = hex(0xB19CCB)
    static let tagOld       = hex(0x8E897E)

    static func hex(_ rgb: UInt32, alpha: Double = 1) -> Color {
        Color(
            .sRGB,
            red:   Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue:  Double(rgb & 0xFF) / 255,
            opacity: alpha
        )
    }
}

// MARK: - 반응형 크기

/// Compose 쪽 `WindowSizeUtil` 대응. 안드로이드는 smallestScreenWidthDp 로 갈랐지만
/// iOS 에는 폴더블이 없으므로 idiom + 가로폭으로 충분하다.
enum Sizing {
    static var isTablet: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    /// iPhone SE / mini 처럼 좁은 화면. Compose 의 `isCompact()`(sw < 360dp) 대응.
    static var isCompact: Bool {
        !isTablet && UIScreen.main.bounds.width < 380
    }

    /// tablet / compact / 일반 폰 세 갈래로 값을 고르는 헬퍼.
    /// Compose 코드가 `if (tablet) 14.sp else if (compact) 10.sp else 12.sp` 를
    /// 도배하고 있어서, 그 패턴을 한 줄로 줄인다.
    static func pick<T>(_ tablet: T, _ phone: T, _ compact: T) -> T {
        if isTablet { return tablet }
        return isCompact ? compact : phone
    }
}

// MARK: - 공통 스타일

/// Compose 의 `background(BgSurface) + border(1.dp, BgBorder, RoundedCornerShape(r))` 조합.
/// 이 조합이 안드로이드 UI 전반에서 카드/버튼/입력창까지 전부를 만들고 있어서 하나로 뽑았다.
struct LuxeCard: ViewModifier {
    var fill: Color = LuxeColor.bgSurface
    var stroke: Color = LuxeColor.bgBorder
    var radius: CGFloat = LuxeDesign.controlRadius
    var lineWidth: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(stroke, lineWidth: lineWidth)
            )
    }
}

extension View {
    /// 버튼 **바깥**에 붙인 여백·카드까지 눌리게 한다.
    ///
    /// ⚠️ SwiftUI 의 Button 은 **라벨 모양**으로만 히트 테스트한다. `.padding()` 이나
    ///    `.luxeCard()` 를 버튼 바깥에 걸면 보이는 넓이만 커지고 탭 영역은 글자 그대로 남는다.
    ///    실제로 "이 인스턴스 삭제" 카드는 글자 양옆을 눌러도 아무 일도 일어나지 않았다.
    ///    카드처럼 보이는 것은 카드 전체가 눌려야 한다.
    func luxeTappable() -> some View { contentShape(Rectangle()) }

    func luxeCard(
        fill: Color = LuxeColor.bgSurface,
        stroke: Color = LuxeColor.bgBorder,
        radius: CGFloat = LuxeDesign.controlRadius,
        lineWidth: CGFloat = 1
    ) -> some View {
        modifier(LuxeCard(fill: fill, stroke: stroke, radius: radius, lineWidth: lineWidth))
    }

    /// 선택 상태에 따라 채움/테두리를 바꾸는 카드(목록 항목·탭 전용).
    func luxeSelectableCard(selected: Bool, radius: CGFloat = LuxeDesign.controlRadius) -> some View {
        luxeCard(
            fill: selected ? LuxeColor.dark : LuxeColor.bgSurface,
            stroke: selected ? LuxeColor.primary : LuxeColor.bgBorder,
            radius: radius,
            lineWidth: selected ? 1.5 : 1
        )
    }
}

/// 주황 채움 + 흰 글씨 + 비활성 시 테두리색 — 안드로이드의 Play/저장 버튼 스타일.
struct LuxeButtonStyle: ButtonStyle {
    var height: CGFloat = 48
    var radius: CGFloat = LuxeDesign.controlRadius
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .foregroundStyle(isEnabled ? LuxeColor.onPrimary : LuxeColor.textSub)
            .background(
                isEnabled ? LuxeColor.primary : LuxeColor.bgBorder,
                in: RoundedRectangle(cornerRadius: radius, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
