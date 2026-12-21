import SwiftUI

/// 온라인 LAN(테라코타). 안드로이드 `TerracottaScreen` 이식.
///
/// 방장은 LAN 월드를 열어 두면 방 코드가 나오고, 게스트는 그 코드로 붙는다.
///
/// ⚠️ iOS 에는 TUN 이 없다(Network Extension 권한이 무료 계정으로 서명되지 않는다).
///    EasyTier 의 no-TUN 모드는 **"접근받을 수는 있지만 먼저 걸 수는 없다"** 가 문서화된
///    제약이라, 방장 쪽은 그대로 되고 게스트 쪽은 주소를 직접 넣어 접속해야 한다.
///    그 사정을 화면에서 숨기지 않고 그대로 적는다 — 안 되는 걸 되는 척하면 더 나쁘다.
struct TerracottaView: View {
    @Environment(AuthStore.self) private var auth
    @State private var terracotta = Terracotta.shared
    @State private var roomInput = ""
    @FocusState private var roomFocused: Bool

    private var playerName: String? { auth.username }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                statusCard

                if let failure = terracotta.failure {
                    Label(failure, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(LuxeColor.primary)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .luxeCard(fill: LuxeColor.bgDark, radius: LuxeDesign.controlRadius)
                }

                switch terracotta.state {
                case .hostOK(let room):  hostPanel(room: room)
                case .guestOK(let url):  guestPanel(url: url)
                default:                 actionPanel
                }

                limitationNote
            }
            .padding(Sizing.isTablet ? 20 : 14)
        }
        .background(LuxeColor.bgDark)
        .navigationTitle(String(localized: "Online LAN"))
        .navigationBarTitleDisplayMode(.inline)
        .task { terracotta.start() }
        .onDisappear { terracotta.pausePolling() }
    }

    // MARK: - 상태

    private var statusCard: some View {
        HStack(spacing: 12) {
            Image(systemName: statusIcon)
                .font(.system(size: 18))
                .foregroundStyle(statusTint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(statusTitle)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                Text(statusDetail)
                    .font(.system(size: 12))
                    .foregroundStyle(LuxeColor.textSub)
            }
            Spacer(minLength: 8)
            if terracotta.state.isBusy {
                ProgressView().tint(LuxeColor.primary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .luxeCard(fill: LuxeColor.bgSurface, radius: 12)
    }

    private var statusIcon: String {
        switch terracotta.state {
        case .stopped:                    return "moon.zzz.fill"
        case .waiting:                    return "dot.radiowaves.left.and.right"
        case .hostScanning, .hostStarting: return "magnifyingglass"
        case .hostOK:                     return "antenna.radiowaves.left.and.right"
        case .guestConnecting, .guestStarting: return "arrow.triangle.2.circlepath"
        case .guestOK:                    return "checkmark.circle.fill"
        case .failed:                     return "exclamationmark.triangle.fill"
        }
    }

    private var statusTint: Color {
        switch terracotta.state {
        case .hostOK, .guestOK: return .green
        case .failed:           return LuxeColor.primary
        default:                return LuxeColor.textSub
        }
    }

    private var statusTitle: String {
        switch terracotta.state {
        case .stopped:          return String(localized: "Off")
        case .waiting:          return String(localized: "Waiting")
        case .hostScanning:     return String(localized: "Looking for a LAN world")
        case .hostStarting:     return String(localized: "Opening the room")
        case .hostOK:           return String(localized: "The room is open")
        case .guestConnecting:  return String(localized: "Connecting to the room")
        case .guestStarting:    return String(localized: "Getting the connection ready")
        case .guestOK:          return String(localized: "Connected")
        case .failed(let why):  return why
        }
    }

    private var statusDetail: String {
        switch terracotta.state {
        case .stopped:      return String(localized: "It starts on its own in a moment")
        case .waiting:      return String(localized: "Open a room, or join with a room code")
        case .hostScanning: return String(localized: "Open a world in the game and tap ‘Open to LAN’")
        case .hostOK:       return String(localized: "Give your friends the code below")
        case .guestOK:      return String(localized: "Connect to the address below from the game's server list")
        case .failed:       return String(localized: "Try again, or check the room code")
        default:            return String(localized: "Just a moment")
        }
    }

    // MARK: - 방장 / 게스트

    private func hostPanel(room: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Room code").font(.system(size: 11)).foregroundStyle(LuxeColor.textSub)
            HStack(spacing: 10) {
                Text(room)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(LuxeColor.textMain)
                    .textSelection(.enabled)
                Spacer(minLength: 8)
                Button {
                    UIPasteboard.general.string = room
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(LuxeColor.primary)
            }
            Button("Close the room") { Task { await terracotta.reset() } }
                .buttonStyle(LuxeButtonStyle(height: 42, radius: LuxeDesign.controlRadius))
                .font(.system(size: 14, weight: .bold))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .luxeCard(fill: LuxeColor.bgSurface, radius: 12)
    }

    private func guestPanel(url: String?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Address").font(.system(size: 11)).foregroundStyle(LuxeColor.textSub)
            HStack(spacing: 10) {
                Text(url ?? "Getting address…")
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(LuxeColor.textMain)
                    .textSelection(.enabled)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 8)
                if let url {
                    Button {
                        UIPasteboard.general.string = url
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(LuxeColor.primary)
                }
            }
            Button("Disconnect") { Task { await terracotta.reset() } }
                .buttonStyle(LuxeButtonStyle(height: 42, radius: LuxeDesign.controlRadius))
                .font(.system(size: 14, weight: .bold))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .luxeCard(fill: LuxeColor.bgSurface, radius: 12)
    }

    // MARK: - 조작

    @ViewBuilder
    private var actionPanel: some View {
        let disabled = terracotta.port == 0 || terracotta.state.isBusy

        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Open a room").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                Text("Open a world in the game, tap ‘Open to LAN’, then tap the button below.")
                    .font(.system(size: 11)).foregroundStyle(LuxeColor.textSub)
                Button("Open a room") { Task { await terracotta.host(player: playerName) } }
                    .buttonStyle(LuxeButtonStyle(height: 44, radius: LuxeDesign.controlRadius))
                    .font(.system(size: 14, weight: .bold))
                    .disabled(disabled)
            }

            Divider().overlay(LuxeColor.bgBorder)

            VStack(alignment: .leading, spacing: 8) {
                Text("Join a room").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                TextField(String(localized: "Room code"), text: $roomInput)
                    .focused($roomFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(LuxeColor.textMain)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .luxeCard(fill: LuxeColor.bgDark, radius: LuxeDesign.controlRadius)
                    .submitLabel(.join)
                    .onSubmit(join)
                Button("Join") { join() }
                    .buttonStyle(LuxeButtonStyle(height: 44, radius: LuxeDesign.controlRadius))
                    .font(.system(size: 14, weight: .bold))
                    .disabled(disabled || roomInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .luxeCard(fill: LuxeColor.bgSurface, radius: 12)
    }

    private func join() {
        let room = roomInput.trimmingCharacters(in: .whitespaces)
        guard !room.isEmpty else { return }
        roomFocused = false
        Task { await terracotta.join(room: room, player: playerName) }
    }

    // MARK: - 한계 안내

    private var limitationNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Limits on iOS", systemImage: "info.circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(LuxeColor.textMain)
            Text("""
                iOS 는 앱이 가상 네트워크 장치를 만드는 것을 허용하지 않습니다. \
                그래서 **방을 여는 쪽은 그대로 동작**하지만, 참가할 때는 서버 목록에 \
                자동으로 뜨지 않고 위에 나온 주소를 직접 입력해야 합니다.
                """)
                .font(.system(size: 11))
                .foregroundStyle(LuxeColor.textSub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .luxeCard(fill: LuxeColor.bgDark, radius: LuxeDesign.controlRadius)
    }
}
