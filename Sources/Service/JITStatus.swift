import Foundation
import Observation
import UIKit

/// JIT 상태와 활성화 흐름. PojavLauncher iOS 의 `invokeAfterJITEnabled:` 에 해당한다.
///
/// 게임을 띄우기 전에 반드시 `enable()` 이 true 를 돌려줘야 한다. JIT 없이 JVM 을 띄우면
/// 코드 캐시를 잡지 못해 부팅 중에 죽거나, 떠도 5 FPS 도 안 나온다.
@Observable
@MainActor
final class JITStatus {
    static let shared = JITStatus()

    /// 어떤 경로로 JIT 를 켤 수 있는지.
    enum Method {
        /// 이미 켜져 있다 (Xcode 실행 중 / 탈옥 / dynamic-codesigning).
        case alreadyOn
        /// TrollStore 가 URL 스킴으로 켜준다.
        case trollStore
        /// 같은 Wi-Fi 의 AltServer 에 붙어 켠다.
        case altServer
        /// StikDebug / SideStore 를 URL 스킴으로 불러 자동으로 켠다.
        /// (Amethyst 의 `invokeAfterJITEnabled:` 와 같은 방식)
        case debugger
        /// 자동 호출이 실패했다 — 사용자가 직접 붙여야 한다.
        case manual
        /// 서명에 get-task-allow 가 없어 어떤 방법으로도 못 켠다.
        case impossible
        /// 디버거는 붙었지만 커널이 실행 권한을 내주지 않는 상태(iOS 26.6 실측).
        case blocked

        var title: String {
            switch self {
            case .alreadyOn:   return String(localized: "JIT is on")
            case .trollStore:  return String(localized: "Enable JIT with TrollStore")
            case .altServer:   return String(localized: "Enable JIT with AltServer")
            case .debugger:    return String(localized: "Turning JIT on")
            case .manual:      return String(localized: "Waiting for the debugger")
            case .impossible:  return String(localized: "JIT cannot be enabled with this signature")
            case .blocked:     return String(localized: "JIT is not available on this device")
            }
        }

        var detail: String {
            switch self {
            case .alreadyOn:
                return String(localized: "You can start right away.")
            case .trollStore:
                return String(localized: "It switches to TrollStore and comes back on its own. Nothing else to do.")
            case .altServer:
                return String(localized: "You need to be on the same Wi-Fi as AltServer on your computer. Looking…")
            case .debugger:
                return String(localized: "Switching to the JIT helper. Return to Luxe after enabling JIT.")
            case .manual:
                return String(localized: "Open StikDebug or SideInstaller and enable JIT for Luxe, then return here. SideInstaller may relaunch the app. On iOS 26 devices requiring debugger-assisted JIT, use StikDebug with the bundled script instead.")
            case .impossible:
                return String(localized: "This app was signed without get-task-allow. Re-sign it with a development certificate or install it with TrollStore.")
            case .blocked:
                return String(localized: "The debugger is no longer attached and executable memory is unavailable. Re-enable JIT with StikDebug and keep the debugger attached, or use TrollStore or a jailbreak.")
            }
        }
    }

    private(set) var isEnabled = false
    private(set) var isWorking = false
    /// 자동 경로가 실패했을 때 그 사유. 기다리기는 계속한다.
    private(set) var failureMessage: String?

    private(set) var installType = "Unknown"
    private(set) var isDebuggable = false
    private(set) var method: Method = .manual

    var diagnostics: String { LuxeNativeDiagnostics() }

    private var waiter: Task<Bool, Never>?

    private init() {
        refresh()
        // 앱이 다시 활성화될 때마다 다시 읽는다. StikDebug 를 다녀온 직후가 여기고,
        // 백그라운드에 오래 있으면 디버거가 떨어져 CS_DEBUGGED 가 풀리기도 한다.
        // 그 상태로 게임을 띄우면 코드 캐시 첫 명령에서 SIGBUS 로 죽는다.
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(
                named: UIApplication.didBecomeActiveNotification) {
                await self?.refresh()
            }
        }
    }

    /// CS_DEBUGGED 는 켜졌는데 커널이 실행 권한을 안 주는 상태.
    /// 이때 진행하면 JVM 이 반드시 SIGBUS 로 죽으므로 실행을 **막는다**.
    private(set) var mayBeBlocked = false

    func refresh() {
        // ⚠️ CS_DEBUGGED 만 보고 "켜짐" 이라고 하면 안 된다. iOS 26.6 에서는 플래그가
        //    서 있어도 커널이 실행 권한을 내주지 않는다(실측) — 그대로 진행하면 JVM 이
        //    코드 캐시 첫 명령에서 SIGBUS 로 죽는다. 실제 권한까지 확인해야 한다.
        let flagOn = LuxeNativeIsJITEnabled()
        let canExecute = LuxeNativeHasExecutableMemory()
        isEnabled = flagOn && canExecute
        mayBeBlocked = flagOn && !canExecute
        installType = LuxeNativeInstallType()
        isDebuggable = LuxeNativeIsDebuggable()

        method = {
            if isEnabled { return .alreadyOn }
            // 디버거는 붙었는데 실행 권한이 없다 — 기다려도 달라지지 않는다.
            if mayBeBlocked { return .blocked }

            if LuxeNativeHasTrollStoreJIT() { return .trollStore }
            if !isDebuggable { return .impossible }
            // ⚠️ 우리 도우미가 **AltServer 보다 먼저**다. 아이패드처럼 AltStore 가 깔린
            //    기기에서는 AltServer 경로가 먼저 걸려 버리는데, 그건 컴퓨터가 같은
            //    Wi-Fi 에 있어야 하고 iOS 18 에서는 JIT 를 못 켠다 — 실측: 그 상태로
            //    "JIT 가 필요합니다" 화면에서 멈췄다. 도우미는 기기 안에서 끝난다.
            if LuxeNativeLuxeJITAvailable() { return .debugger }
            if LuxeNativeAltServerAvailable() { return .altServer }
            // ⚠️ 예전에는 여기서 바로 .manual 이었다 — 사용자가 StikDebug 를 열고 앱을
            //    고르고 스크립트를 지정하는 걸 매번 손으로 해야 했다.
            //    URL 스킴으로 부르면 그 과정이 통째로 사라진다.
            return .debugger
        }()

        LuxeNativeJITNote("refresh: 경로=\(method) 플래그=\(flagOn) 실행권한=\(canExecute) "
                           + "디버그가능=\(isDebuggable) 설치=\(installType)")
    }

    /// JIT 가 켜질 때까지 기다린다. 자동으로 켤 수 있는 경로가 있으면 먼저 시도한다.
    /// - Returns: 켜졌으면 true, 취소했으면 false.
    /// - Parameter deadline: 여기까지도 안 켜지면 포기한다. nil 이면 사용자가 취소할 때까지 기다린다
    ///   (게임 실행 게이트는 화면에 사유를 띄워 두고 기다리는 게 맞다).
    func enable(deadline: ContinuousClock.Instant? = nil) async -> Bool {
        refresh()
        if isEnabled { return true }

        // 기다린다고 풀리는 상태가 아니다 — 권한 자체가 없다.
        if method == .blocked || method == .impossible { return false }

        isWorking = true
        failureMessage = nil
        defer { isWorking = false }

        // ⚠️ iOS 는 **비활성 상태의 openURL 을 조용히 버린다.** 앱이 막 떴을 때가 정확히
        //    그 타이밍이라, 런처를 껐다 켜면 JIT 요청이 나가지도 않고 사라졌다
        //    (그래서 "종종" 안 붙었다 — 뜨는 속도에 따라 갈렸다).
        //    실패해도 에러가 없어서 화면에는 그냥 스피너만 돈다.
        await waitUntilActive()

        LuxeNativeJITNote("경로=\(method) 플래그=\(LuxeNativeIsJITEnabled()) 실행권한=\(LuxeNativeHasExecutableMemory()) 디버그가능=\(isDebuggable)")

        switch method {
        case .trollStore:
            _ = LuxeNativeRequestTrollStoreJIT()
        case .altServer:
            await requestAltServer()
        case .debugger:
            if !LuxeNativeRequestDebuggerJIT() {
                method = .manual
                failureMessage = String(localized: "Could not open a JIT helper. Open StikDebug or SideInstaller and enable JIT for Luxe manually.")
            }
        case .manual, .impossible, .blocked, .alreadyOn:
            break
        }

        // 어떤 경로든 결국 CS_DEBUGGED 가 서기를 기다린다.
        // (TrollStore 는 앱 전환 후, AltServer 는 응답 후, 수동은 사용자가 붙인 뒤)
        let task = Task { await waitUntilEnabled(deadline: deadline) }
        waiter = task
        let result = await task.value
        waiter = nil
        refresh()
        return result
    }

    /// 앱이 foreground-active 가 될 때까지 기다린다(최대 5초).
    /// 여기서 막히면 어차피 URL 도 못 열고 사용자도 화면을 못 본다.
    private func waitUntilActive() async {
        let limit = ContinuousClock.now.advanced(by: .seconds(5))
        while UIApplication.shared.applicationState != .active, ContinuousClock.now < limit {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    /// 런처가 뜰 때 **미리 한 번** 확보해 둔다.
    ///
    /// ⚠️ 예전에는 게임 부팅 시점에만 요청했다. 그런데 설치가 끝나면 곧바로 실행으로
    ///    이어지기 때문에(installAndPlay), 다운로드가 막 끝난 순간 앱이 StikDebug 로
    ///    튀어나갔다 — 설치 흐름 한가운데서 화면이 바뀌어 버린다.
    ///    시작할 때 미리 켜 두면 실행 시점에는 이미 .alreadyOn 이라 아무 일도 안 일어난다.
    ///
    /// 자동으로 켤 수 없는 상태(수동·차단·불가)면 **아무것도 하지 않는다** —
    /// 런처를 열자마자 설명 없는 팝업이 뜨는 게 더 나쁘다. 그건 실행할 때 게이트가 맡는다.
    func prepareAtLaunch() async {
        refresh()
        guard !isEnabled, method == .debugger || method == .trollStore else { return }
        // 30초 안에 안 붙으면 접는다. 실행할 때 게이트가 화면과 함께 다시 시도한다.
        _ = await enable(deadline: .now.advanced(by: .seconds(30)))
    }

    /// 사용자가 "다시 확인"을 눌렀을 때 — 자동 경로를 한 번 더 시도한다.
    func retry() async {
        refresh()
        guard !isEnabled else { return }
        if method == .altServer {
            isWorking = true
            await requestAltServer()
            isWorking = false
        } else if method == .trollStore {
            _ = LuxeNativeRequestTrollStoreJIT()
        } else if method == .debugger {
            _ = LuxeNativeRequestDebuggerJIT()
        }
        refresh()
    }

    func cancel() {
        waiter?.cancel()
        waiter = nil
        LuxeNativeStopAltServerDiscovery()
    }

    private func requestAltServer() async {
        let message: String? = await withCheckedContinuation { continuation in
            LuxeNativeRequestAltServerJIT { success, message in
                continuation.resume(returning: success ? nil : (message ?? String(localized: "Could not reach AltServer")))
            }
        }
        failureMessage = message
    }

    /// 200ms 마다 확인한다 — PojavLauncher iOS 와 같은 주기.
    /// 폴링인 이유: 어느 경로로 켜지든 커널 플래그가 서는 시점을 알려주는 알림이 없다.
    private func waitUntilEnabled(deadline: ContinuousClock.Instant?) async -> Bool {
        while !(LuxeNativeIsJITEnabled() && LuxeNativeHasExecutableMemory()) {
            if Task.isCancelled { return false }
            // 시작 시 확보처럼 화면에 아무것도 안 띄운 경로는 무한히 돌면 안 된다.
            if let deadline, ContinuousClock.now >= deadline { return false }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return true
    }
}
