import SwiftUI

/// 마인크래프트 부팅 중 표시되는 풀스크린 로딩 오버레이.
/// 안드로이드 `MinecraftBootOverlay` 이식 — 게임 표면 위에 얹혀 첫 프레임까지 화면을 가린다.
struct BootOverlayView: View {
    let modCount: Int
    let error: String?
    let onClose: () -> Void

    /// 모드팩이면 첫 실행이 오래 걸린다 — 모드 수로 대기 시간을 안내한다.
    private var maxDelayMinutes: Int { max(1, modCount / 25) }

    var body: some View {
        ZStack {
            LuxeColor.bgDark.opacity(0.96).ignoresSafeArea()

            VStack(alignment: .leading, spacing: 14) {
                if let error {
                    Text("⚠️ The game cannot start")
                        .font(.system(size: Sizing.isCompact ? 13 : 16, weight: .bold))
                        .foregroundStyle(LuxeColor.textMain)
                    ScrollView {
                        Text(error)
                            .font(.system(size: Sizing.isCompact ? 10 : 12))
                            .foregroundStyle(LuxeColor.textSub)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 220)
                    Button("Go back", action: onClose)
                        .buttonStyle(LuxeButtonStyle(height: 44))
                        .font(.system(size: 14, weight: .bold))
                } else {
                    HStack(spacing: Sizing.isCompact ? 10 : 18) {
                        ProgressView()
                            .controlSize(.large)
                            .tint(LuxeColor.luxe)
                        VStack(alignment: .leading, spacing: Sizing.isCompact ? 4 : 6) {
                            Text("Starting Minecraft")
                                .font(.system(size: Sizing.isCompact ? 12 : 16, weight: .bold))
                                .foregroundStyle(LuxeColor.textMain)
                            Text(modCount > 0
                                 ? String(localized: "Loading \(modCount) mods. The first launch may take up to \(maxDelayMinutes) minutes.")
                                 : String(localized: "Just a moment."))
                                .font(.system(size: Sizing.isCompact ? 9 : 12))
                                .foregroundStyle(LuxeColor.textSub)
                        }
                    }
                    Button("Cancel and leave", action: onClose)
                        .font(.system(size: 12))
                        .foregroundStyle(LuxeColor.textSub)
                }
            }
            .padding(.horizontal, Sizing.isCompact ? 14 : 24)
            .padding(.vertical, Sizing.isCompact ? 14 : 22)
            .frame(maxWidth: 420)
            .luxeCard(radius: 18)
            .padding(20)
        }
    }
}
