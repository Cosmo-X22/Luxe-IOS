import SwiftUI

/// 왼쪽 메뉴. 마인크래프트 런처의 좌측 사이드바에 해당한다.
///
/// ⚠️ 두 종류가 섞여 있다:
///   - `instances` / `notes` 는 **오른쪽 칸을 바꾼다**(선택 상태로 표시)
///   - `modpacks` / `settings` 는 **기존 전체 화면을 민다**(오른쪽 꺾쇠로 표시)
///
///   후자를 인라인으로 넣지 않는 이유: 그 화면들의 동작 버튼(설정의 저장·초기화)이
///   네비게이션 바 툴바에 있는데, 메인 화면은 네비바를 숨긴다. 그대로 끼우면
///   버튼이 통째로 사라진다.
enum MainSection: String, CaseIterable, Identifiable {
    case instances, modpacks, settings, keyboard, notes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .instances: return String(localized: "Pick an instance")
        case .modpacks:  return String(localized: "Install modpacks")
        case .settings:  return String(localized: "Options · Renderer")
        case .keyboard:  return String(localized: "Edit controls")
        case .notes:     return String(localized: "Release notes")
        }
    }

    var subtitle: String {
        switch self {
        case .instances: return String(localized: "Choose a version and play")
        case .modpacks:  return "CurseForge · Modrinth"
        case .settings:  return String(localized: "Memory · Resolution · Renderer")
        case .keyboard:  return String(localized: "Arrange on-screen buttons")
        case .notes:     return String(localized: "Repository README")
        }
    }

    /// SF Symbols 로 통일한다 — 기기 폰트라 어떤 해상도에서도 선명하고,
    /// 마인크래프트 텍스처를 번들하지 않아도 된다(저작권 문제 회피).
    var icon: String {
        switch self {
        case .instances: return "square.stack.3d.up.fill"
        case .modpacks:  return "shippingbox.fill"
        case .settings:  return "slider.horizontal.3"
        case .keyboard:  return "keyboard.fill"
        case .notes:     return "doc.text.fill"
        }
    }

    /// true 면 오른쪽 칸을 바꾸고, false 면 전체 화면을 민다.
    var showsInDetail: Bool { self == .instances || self == .notes }

    var route: Route? {
        switch self {
        case .modpacks: return .contentBrowser
        case .settings: return .settings
        case .keyboard: return .keyLayout
        default:        return nil
        }
    }
}

enum MainTab: String, CaseIterable, Identifiable {
    case installed, release, all

    var id: String { rawValue }
    var label: String {
        switch self {
        case .installed: return String(localized: "Installed")
        case .release:   return String(localized: "Release")
        case .all:       return String(localized: "All")
        }
    }

    /// SF Symbols 로 통일 — 이모지는 기기/OS 마다 모양이 달라 톤이 깨진다.
    var icon: String {
        switch self {
        case .installed: return "internaldrive.fill"
        case .release:   return "checkmark.seal.fill"
        case .all:       return "square.grid.2x2.fill"
        }
    }
}

/// 안드로이드 `MainScreen` 이식.
///
/// 레이아웃 규칙도 그대로 옮겼다:
///  - iPad: 좌 목록(0.62) + 우 실행 패널(0.38)
///  - iPhone: 상단 52pt 앱바 + 목록 + 하단 실행 바 (목록에 세로 공간을 최대한 내준다)
struct LegacyMainView: View {
    @Environment(LauncherModel.self) private var launcher
    @Environment(AuthStore.self) private var auth

    @State private var tab: MainTab = .installed
    @State private var section: MainSection = .instances
    @State private var showLoaderSheet = false
    @State private var instances = InstanceStore.shared.instances

    private var tablet: Bool { Sizing.isTablet }

    var body: some View {
        @Bindable var launcher = launcher

        ZStack {
            LuxeColor.bgDark.ignoresSafeArea()

            VStack(spacing: 0) {
                if tablet { ProfileHeader() } else { MobileTopBar() }
                splitBody
            }
            // ⚠️ 예전에는 ZStack 위에 겹쳐 올리고, 목록 끝에 `Color.clear.frame(height: 80)`
            //    같은 상수로 자리를 비워 뒀다. 그 상수가 바 높이와 어긋나면 목록 마지막 줄이
            //    바에 가려 끝까지 안 내려간다(실제로 그랬다).
            //    safeAreaInset 으로 주면 SwiftUI 가 스크롤 인셋을 알아서 맞춘다 — 상수가 필요 없다.
            //    ⚠️ 설치됨 탭에서는 띄우지 않는다. 목록 아래 InstalledPanel 이 이미 같은 것을
            //       — 인스턴스 이름, MC 버전, ▶실행 — 전부 들고 있어서 두 번 나온다.
            //       거긴 렌더러 선택까지 있으니 그쪽을 남긴다.
            // 설치 진행 표시. 어떤 탭이든, 폰이든 태블릿이든 항상 보여야 한다 —
            // 모드 로더·모드팩 설치는 몇 분씩 걸리고, 그동안 아무 표시가 없으면
            // 멈춘 것과 구분이 안 된다.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if launcher.progress.isActive || launcher.progress.phase == .error {
                    ProgressRow(progress: launcher.progress)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(LuxeColor.bgSurface)
                        .overlay(Rectangle().frame(height: 1).foregroundStyle(LuxeColor.bgBorder),
                                 alignment: .top)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !tablet && tab != .installed { MobileBottomBar(tab: tab, onPlay: play) }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showLoaderSheet) {
                // ⚠️ 시트/커버는 SwiftUI 가 **별도의 PresentationHostingController** 로 띄운다.
                //    우리는 환경을 루트 UIHostingController 바깥에서 걸기 때문에(AppDelegate),
                //    iOS 는 알아서 복사해 주지만 맥('Designed for iPad')은 안 해준다 —
                //    그쪽에서 @Environment(LauncherModel.self) 를 읽는 순간
                //    "No Observable object of type LauncherModel found" 로 죽는다.
                //    모달 경계에서는 직접 넣어준다.
            Group {
                if let version = launcher.selectedVersion {
                    LoaderSelectSheet(version: version) { loader, loaderVersion in
                        showLoaderSheet = false
                        Task { await launcher.installAndPlay(version: version, loader: loader,
                                                             loaderVersion: loaderVersion) }
                    }
                }
            }
            .environment(launcher)
            .environment(auth)
        }
        .overlay {
            if let meta = launcher.launchingInstance { LaunchingDialog(meta: meta) }
        }
        // ⚠️ 이 앱의 알림은 **여기 하나뿐이다.** 한 뷰에 .alert 를 여러 개 붙이면
        //    나중 것이 앞의 것을 덮어서 앞의 알림이 영영 안 뜬다 — 버전 전환 안내가
        //    두 번이나 그렇게 사라졌다. 확인 동작이 필요한 알림도 이 채널로 보낸다.
        .alert(item: $launcher.alert) { alert in
            if let confirm = alert.confirm {
                return Alert(
                    title: Text(alert.title),
                    message: Text(alert.message),
                    primaryButton: .default(Text(alert.confirmTitle ?? "OK"), action: confirm),
                    secondaryButton: .cancel(Text("Later"))
                )
            }
            return Alert(title: Text(alert.title), message: Text(alert.message),
                         dismissButton: .default(Text("OK")))
        }
        // 로그인 실패는 조용히 삼키면 안 된다 — 사용자는 "눌렀는데 아무 일도 안 일어남" 만 겪는다.
        // 로그인 실패도 같은 채널로 보낸다. 별도 .alert 를 달면 위의 알림을 덮어
        // 버전 전환 안내가 안 뜬다 — 실제로 그렇게 두 번 놓쳤다.
        .onChange(of: auth.error) { _, message in
            guard let message, !message.isEmpty else { return }
            launcher.alert = LauncherModel.AlertMessage(title: String(localized: "Sign-in failed"), message: message)
            auth.error = nil
        }
        .overlay {
            if auth.isBusy { LoginProgressOverlay(step: auth.progress) }
        }
        .onAppear {
            InstanceStore.shared.reload()
            instances = InstanceStore.shared.instances
            tab = instances.isEmpty ? .release : .installed
            if launcher.selectedInstanceId == nil { launcher.selectedInstanceId = instances.first?.id }
        }
        .onChange(of: launcher.runningInstance) { _, running in
            // 게임에서 돌아오면 목록을 다시 읽는다(세이브/모드가 늘었을 수 있다).
            if running == nil {
                InstanceStore.shared.reload()
                instances = InstanceStore.shared.instances
            }
        }
    }

    // MARK: - 탭

    /// ⚠️ 이 탭바는 화면 전체가 아니라 **1/6 칸 안에** 들어간다. 예전처럼 글자 + 개수를
    ///    한 줄에 세 개 늘어놓으면 "정식 출…", "전체 (9…" 처럼 잘린다(실제로 그랬다).
    ///    아이콘 + 짧은 라벨로 줄이고, 개수는 아래 줄에 작게 둔다.
    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(MainTab.allCases) { item in
                let selected = tab == item
                let count = count(for: item)
                Button { tab = item } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.icon).font(.system(size: 12))
                            .foregroundStyle(selected ? .white : LuxeColor.textSub)
                        Text(item.label)
                            .font(.system(size: 10, weight: selected ? .bold : .regular))
                            .foregroundStyle(selected ? .white : LuxeColor.textSub)
                        Text(count > 0 ? "\(count)" : " ")
                            .font(.system(size: 8, weight: .medium, design: .monospaced))
                            .foregroundStyle(selected ? .white.opacity(0.75) : LuxeColor.textSub.opacity(0.6))
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .luxeSelectableCard(selected: selected)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }

    private func count(for item: MainTab) -> Int {
        switch item {
        case .installed: return instances.count
        case .release:   return launcher.versions.count { $0.isRelease }
        case .all:       return launcher.versions.count
        }
    }

    // MARK: - 본문 (1 : 5 분할)

    /// 마인크래프트 런처와 같은 배치 — 왼쪽 좁은 칸에서 버전을 고르고,
    /// 오른쪽 넓은 칸에 업데이트 노트를 띄운다.
    ///
    /// ⚠️ 앱 전체가 가로 고정이라(orientationMask = .landscape) 1:5 가 성립한다.
    ///    세로였다면 왼쪽이 종잇장이 된다.
    private var splitBody: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                sidebar
                    // 2 : 4 — 메뉴 이름이 잘리지 않을 만큼은 줘야 한다.
                    //         1/6 일 때는 "정식 출…" 처럼 전부 잘렸다.
                    .frame(width: max(geo.size.width / 3, 210))

                Rectangle()
                    .frame(width: 1)
                    .foregroundStyle(LuxeColor.bgBorder)

                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    // MARK: - 왼쪽 메뉴

    private var sidebar: some View {
        ScrollView {
            VStack(spacing: Sizing.isTablet ? 6 : 5) {
                ForEach(MainSection.allCases) { item in
                    SectionRow(section: item, selected: section == item) {
                        if let route = item.route {
                            launcher.path.append(route)
                        } else {
                            section = item
                        }
                    }
                }
            }
            // ⚠️ 위쪽 여백은 두지 않는다 — 헤더 바로 아래라 이중으로 떠 보인다.
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .scrollContentBackground(.hidden)
        .background(LuxeColor.bgSurface)
    }

    // MARK: - 오른쪽 본문

    @ViewBuilder
    private var detail: some View {
        switch section {
        case .notes:
            ReleaseNotesView()
        default:
            VStack(spacing: 0) {
                tabBar
                content
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if launcher.isLoadingVersions && tab != .installed {
            Spacer()
            ProgressView().tint(LuxeColor.primary)
            Spacer()
        } else if launcher.versions.isEmpty, tab != .installed {
            // ⚠️ 예전에는 그냥 빈 목록이었다. 앱 시작 때 한 번 실패하면 이유도 없이
            //    아무것도 안 뜨고, 모드팩 설치까지 조용히 막혔다(베이스 버전을 여기서 찾는다).
            Spacer()
            VStack(spacing: 10) {
                Text("🛜").font(.system(size: 40))
                Text("Could not fetch the version list")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                if let reason = launcher.versionLoadError {
                    Text(reason)
                        .font(.system(size: 11)).foregroundStyle(LuxeColor.textSub)
                        .multilineTextAlignment(.center)
                }
                Button("Try again") { Task { await launcher.loadVersions() } }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(LuxeColor.primary)
                    .padding(.horizontal, 20).padding(.vertical, 10)
                    .luxeCard(fill: LuxeColor.bgItem, radius: LuxeDesign.controlRadius)
                    .luxeTappable()
            }
            .padding(32)
            Spacer()
        } else {
            // ⚠️ 예전에는 태블릿에서 오른쪽에 실행 패널(sidePanel)을 뒀다. 이제 그 자리는
            //    업데이트 노트가 쓰므로, 실행은 목록 아래 고정 바에서 한다.
            // ⚠️ 정식·전체 탭에는 아래 띠를 두지 않는다. 거기서 고를 게 없기 때문이다 —
            //    행을 누르면 바로 설치로 넘어간다. 실행 대상은 설치됨 탭이 갖는다.
            VStack(spacing: 0) {
                list
                if tab == .installed { sidePanel }
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        @Bindable var launcher = launcher

        if tab == .installed {
            InstancesList(
                instances: instances,
                selectedId: $launcher.selectedInstanceId,
                onOpenSettings: { launcher.path.append(.instanceSettings($0.id)) },
                onOpenContent: { launcher.path.append(.instanceContent($0.id)) }
            )
        } else {
            VersionsList(
                versions: tab == .release ? launcher.versions.filter(\.isRelease) : launcher.versions,
                onPick: install
            )
        }
    }

    /// ⚠️ 호출부가 이미 `tab == .installed` 안에 있다. 여기서 또 분기하면 죽은 가지가 생긴다
    ///    (실제로 정식·전체용 패널이 하나 더 있었는데 영원히 그려지지 않았다).
    private var sidePanel: some View {
        InstalledPanel(count: instances.count, selected: selectedInstance, onLaunch: play)
    }

    private var selectedInstance: InstanceMeta? {
        instances.first { $0.id == launcher.selectedInstanceId }
    }

    // MARK: - 실행

    /// 설치됨 탭의 실행 버튼.
    private func play() {
        guard auth.isLoggedIn else {
            Task { await auth.login() }
            return
        }
        if let meta = selectedInstance { launcher.launch(meta) }
    }

    /// 정식·전체 탭에서 버전을 눌렀을 때 — 로더를 고르고 새 인스턴스를 만든다.
    /// 설치됨 탭의 "선택됨" 카드를 눌렀을 때도 같은 곳으로 온다(버전 바꿔 다시 설치).
    private func install(_ version: VersionEntry) {
        guard auth.isLoggedIn else {
            Task { await auth.login() }
            return
        }
        launcher.selectedVersion = version
        showLoaderSheet = true
    }
}

// MARK: - 상단바 (iPhone)

/// 안드로이드가 태블릿 배너를 축소해 쓰던 걸 버리고 폰 전용으로 새로 만든 52pt 앱바.
/// 리스트에 세로 공간을 최대한 내주는 게 목표다.
private struct MobileTopBar: View {
    @Environment(LauncherModel.self) private var launcher
    @Environment(AuthStore.self) private var auth

    var body: some View {
        @Bindable var launcher = launcher

        HStack(spacing: 0) {
            // ⚠️ 원본 PNG 는 711×711 중 실제 그림이 190×311 뿐이고 나머지는 투명이었다.
            //    그래서 20pt 로 그려도 불꽃이 7pt 남짓밖에 안 됐다 — 자산 자체를 잘라 두고
            //    표시 크기도 키운다.
            Image("logo").resizable().scaledToFit().frame(width: 28, height: 28)
            Spacer().frame(width: 8)
            Text("Luxe")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(LuxeColor.textMain)
                .lineLimit(1)
            Spacer()

            // ⚠️ 콘텐츠·설정·키보드는 전부 왼쪽 메뉴로 옮겼다 — 상단에 남겨 두면
            //    같은 곳으로 가는 입구가 두 개가 된다.

            ProfileAvatar(size: 32)
        }
        .padding(.horizontal, 10)
        .frame(height: 52)
        .background(LuxeColor.bgSurface)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(LuxeColor.bgBorder),
                 alignment: .bottom)
    }

}

// MARK: - 상단 배너 (iPad)

private struct ProfileHeader: View {
    @Environment(LauncherModel.self) private var launcher
    @Environment(AuthStore.self) private var auth

    var body: some View {
        @Bindable var launcher = launcher

        HStack(spacing: 16) {
            ProfileAvatar(size: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(auth.isLoggedIn ? (auth.username ?? "") : "Sign in required")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                Text(auth.isLoggedIn ? "Signed in with Microsoft" : "Tap to sign in with Microsoft")
                    .font(.system(size: 12))
                    .foregroundStyle(LuxeColor.textSub)
            }

            Spacer()

            // ⚠️ 콘텐츠·설정·키보드는 전부 왼쪽 메뉴로 옮겼다 — 상단에 남겨 두면
            //    같은 곳으로 가는 입구가 두 개가 된다.
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(
            LinearGradient(colors: [LuxeColor.dark.opacity(0.55), LuxeColor.bgSurface],
                           startPoint: .leading, endPoint: .trailing)
        )
        .overlay(Rectangle().frame(height: 1).foregroundStyle(LuxeColor.bgBorder),
                 alignment: .bottom)
    }

}

/// 로그인 진행 중 오버레이. 5단계라 그냥 도는 스피너보다 어디쯤인지 보여주는 게 낫다.
private struct LoginProgressOverlay: View {
    let step: String?

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView().tint(LuxeColor.primary)
                Text(step ?? "Signing in…")
                    .font(.system(size: 13))
                    .foregroundStyle(LuxeColor.textMain)
            }
            .padding(24)
            .luxeCard(radius: 14)
        }
    }
}

/// 스킨 얼굴 아바타 + 로그인 메뉴. 안드로이드 `loadSkinFace` + DropdownMenu 대응.
private struct ProfileAvatar: View {
    @Environment(AuthStore.self) private var auth
    let size: CGFloat

    var body: some View {
        Menu {
            if auth.isLoggedIn {
                Text(auth.username ?? "")
                Button("Sign out", role: .destructive) { auth.logout() }
            } else {
                Button("Sign in") { Task { await auth.login() } }
            }
        } label: {
            ZStack {
                if let url = auth.session?.faceURL {
                    AsyncImage(url: url) { image in
                        image.resizable().interpolation(.none)   // 스킨은 픽셀 아트 — 보간 끄기
                    } placeholder: {
                        Text("👤").font(.system(size: size * 0.4))
                    }
                } else {
                    Text(auth.isLoggedIn ? (auth.username?.prefix(1).uppercased() ?? "?") : "👤")
                        .font(.system(size: size * 0.4, weight: .bold, design: .monospaced))
                        .foregroundStyle(LuxeColor.light)
                }
            }
            .frame(width: size, height: size)
            // ⚠️ luxeCard 는 배경과 테두리만 그린다 — **자르지 않는다.**
            //    그래서 스킨 이미지가 둥근 모서리 밖으로 삐져나왔다. 직접 잘라준다.
            .clipShape(RoundedRectangle(cornerRadius: LuxeDesign.controlRadius, style: .continuous))
            .luxeCard(fill: LuxeColor.bgSurface,
                       stroke: auth.isLoggedIn ? LuxeColor.primary : LuxeColor.bgBorder,
                       radius: LuxeDesign.controlRadius)
        }
    }
}

// MARK: - 목록

/// ⚠️ 여기서는 버전을 **고르는 게 아니라 설치한다.** 예전에는 행을 누르면 선택 상태만
///    바뀌고, 아래 띠에서 다시 Play 를 눌러야 했다 — 한 동작을 두 곳에 나눠 둔 셈이었다.
///    누르면 바로 로더 선택으로 넘어간다. 그래서 선택 표시도, 아래 띠도 없다.
private struct VersionsList: View {
    let versions: [VersionEntry]
    let onPick: (VersionEntry) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                ForEach(versions) { version in
                    VersionRow(version: version, selected: false)
                        .onTapGesture { onPick(version) }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .scrollContentBackground(.hidden)
    }
}

private struct VersionRow: View {
    let version: VersionEntry
    let selected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(version.id)
                .font(.system(size: Sizing.pick(14, 12, 10), weight: .bold))
                .foregroundStyle(LuxeColor.textMain)
                .lineLimit(1)

            Text(version.type)
                .font(.system(size: Sizing.pick(10, 9, 8), weight: .medium))
                .foregroundStyle(tagColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(tagColor.opacity(0.15), in: Capsule())

            if !VersionRules.isSupported(version.id) {
                Text("Unsupported")
                    .font(.system(size: Sizing.pick(10, 9, 8)))
                    .foregroundStyle(LuxeColor.red)
            }

            Spacer()

            if selected {
                Text("✓").font(.system(size: Sizing.pick(18, 15, 13), weight: .bold))
                    .foregroundStyle(LuxeColor.primary)
            }
        }
        .padding(.horizontal, Sizing.pick(14, 10, 8))
        .padding(.vertical, Sizing.pick(12, 8, 7))
        .frame(maxWidth: .infinity, alignment: .leading)
        .luxeSelectableCard(selected: selected)
        .contentShape(Rectangle())
    }

    private var tagColor: Color {
        if version.isRelease { return LuxeColor.tagRelease }
        if version.isSnapshot { return LuxeColor.tagSnapshot }
        return LuxeColor.tagOld
    }
}

private struct InstancesList: View {
    let instances: [InstanceMeta]
    @Binding var selectedId: String?
    let onOpenSettings: (InstanceMeta) -> Void
    let onOpenContent: (InstanceMeta) -> Void

    var body: some View {
        if instances.isEmpty {
            VStack(spacing: 6) {
                Text("📭").font(.system(size: 48))
                Text("No instances installed")
                    .font(.system(size: 13)).foregroundStyle(LuxeColor.textSub)
                Text("Pick a version in the version tabs and download it")
                    .font(.system(size: 11))
                    .foregroundStyle(LuxeColor.textSub.opacity(0.6))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(32)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(instances) { meta in
                        InstanceRow(meta: meta, selected: meta.id == selectedId,
                                    onOpenContent: {
                                        selectedId = meta.id
                                        onOpenContent(meta)
                                    },
                                    onOpenSettings: { onOpenSettings(meta) })
                    }
                }
                .padding(.horizontal, 16)
                // ⚠️ 위쪽 여백은 두지 않는다 — 탭바 바로 아래라 이중으로 떠 보인다.
                .padding(.bottom, 8)
            }
            .scrollContentBackground(.hidden)
        }
    }
}

private struct InstanceRow: View {
    let meta: InstanceMeta
    let selected: Bool
    let onOpenContent: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(spacing: Sizing.isCompact ? 8 : 12) {
            Button(action: onOpenContent) {
                HStack(spacing: Sizing.isCompact ? 8 : 12) {
                    InstanceIcon(meta: meta, size: Sizing.pick(28, 22, 18))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(meta.name)
                            .font(.system(size: Sizing.pick(14, 12, 10), weight: .bold))
                            .foregroundStyle(LuxeColor.textMain)
                            .lineLimit(1)
                        Text(Sizing.isCompact ? meta.loaderLabel : "MC \(meta.mcVersion) · \(meta.loaderLabel)")
                            .font(.system(size: Sizing.pick(11, 9, 8)))
                            .foregroundStyle(LuxeColor.textSub)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    if selected {
                        Text("✓").font(.system(size: Sizing.pick(18, 15, 13), weight: .bold))
                            .foregroundStyle(LuxeColor.primary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: onOpenSettings) {
                Text("⚙️").font(.system(size: Sizing.pick(14, 12, 10)))
                    .frame(width: Sizing.pick(32, 28, 24), height: Sizing.pick(32, 28, 24))
                    .luxeCard(fill: LuxeColor.bgDark, radius: LuxeDesign.controlRadius)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Sizing.pick(14, 10, 8))
        .padding(.vertical, Sizing.pick(12, 8, 7))
        .luxeSelectableCard(selected: selected)
        .contentShape(Rectangle())
    }
}

/// 인스턴스 아이콘. 다운로드한 콘텐츠 로고가 있으면 그것, 없으면 로더 아이콘.
struct InstanceIcon: View {
    let meta: InstanceMeta
    let size: CGFloat

    var body: some View {
        Group {
            if let url = meta.iconURL, FileManager.default.fileExists(atPath: url.path),
               let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                // 정사각 캔버스에 담아 둔 그림이라 비율을 지켜 넣는다.
                Image(meta.fallbackAsset).resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

// MARK: - 실행 패널

/// 설치됨 탭의 실행 줄. 폰에서도 이게 유일하다 — 예전엔 아래에 MobileBottomBar 가
/// 같은 내용(이름 · MC 버전 · ▶실행)을 한 번 더 그려서 둘이 겹쳐 있었다.
private struct InstalledPanel: View {
    @Environment(AuthStore.self) private var auth
    let count: Int
    let selected: InstanceMeta?
    let onLaunch: () -> Void

    /// 한 줄에 놓이는 카드 셋(버전 · 실행)의 공통 높이.
    private static var rowHeight: CGFloat { Sizing.isTablet ? 46 : 40 }

    var body: some View {
        if let selected {
            HStack(alignment: .center, spacing: 12) {
                // ⚠️ 표시 전용이다. 예전에는 눌러서 버전 목록이 열렸는데, 고른 버전으로
                //    **새 인스턴스를 만드는** 동작이라 "선택된 인스턴스를 바꾼다" 로 읽혀
                //    오해를 샀다. 새 인스턴스는 왼쪽 목록/브라우저에서 만든다.
                //    렌더러도 여기 있었지만 인스턴스 설정으로 되돌렸다 — 이 줄은
                //    "무엇을 · 실행" 두 가지만 말한다.
                VStack(alignment: .leading, spacing: 2) {
                    Text(selected.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(LuxeColor.textMain)
                        .lineLimit(1)
                    Text("MC \(selected.mcVersion) · \(selected.loaderLabel)")
                        .font(.system(size: 11)).foregroundStyle(LuxeColor.textSub)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                // 실행 버튼과 같은 높이. 안쪽 여백으로 높이를 정하면 줄 수가 다른
                // 카드끼리 몇 pt 씩 어긋난다.
                .frame(maxWidth: .infinity, minHeight: Self.rowHeight,
                       maxHeight: Self.rowHeight, alignment: .leading)
                .luxeCard(fill: LuxeColor.bgDark, radius: LuxeDesign.controlRadius)

                Button(auth.isLoggedIn ? "▶  Play" : "Sign in", action: onLaunch)
                    .buttonStyle(LuxeButtonStyle(height: Self.rowHeight, radius: LuxeDesign.controlRadius))
                    .font(.system(size: Sizing.isTablet ? 15 : 13, weight: .bold))
                    .frame(width: Sizing.isTablet ? 130 : 96)
            }
            .padding(.horizontal, Sizing.isTablet ? 16 : 10)
            .padding(.vertical, Sizing.isTablet ? 12 : 8)
        } else {
            Text("Pick an instance from the list on the left")
                .font(.system(size: 12)).foregroundStyle(LuxeColor.textSub)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 18)
        }
    }

}

/// 진행 상태 한 줄 — 문구 + 얇은 막대.
///
/// 총 개수를 모르는 단계(매니페스트 · 클라이언트)에서는 퍼센트가 의미 없으므로
/// 막대를 부정형(indeterminate)으로 두지 않고 아예 감춘다. 0%에 멈춘 막대는
/// "멈췄다"로 읽힌다.
/// ⚠️ private 이 아니다 — ContentDetailView 도 쓴다.
struct ProgressRow: View {
    let progress: DownloadProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(progress.label)
                    .font(.system(size: 10))
                    .foregroundStyle(progress.phase == .error ? LuxeColor.red : LuxeColor.textSub)
                    .lineLimit(1)
                Spacer()
                if progress.total > 0 {
                    Text("\(progress.percent)%")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(LuxeColor.textSub)
                }
            }

            if progress.total > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(LuxeColor.bgItem)
                        Capsule().fill(LuxeColor.primary)
                            .frame(width: geo.size.width * progress.fraction)
                    }
                }
                .frame(height: 3)
            }
        }
    }
}

// MARK: - 하단바 (iPhone)

/// 안드로이드에서 버전용 BottomPanel / 인스턴스용 InstanceLaunchBar 로 나뉘어 있던 걸
/// 하나로 합쳤다. 56pt 고정, 왼쪽엔 선택 항목 한 줄, 오른쪽엔 Play 하나.
private struct MobileBottomBar: View {
    @Environment(LauncherModel.self) private var launcher
    @Environment(AuthStore.self) private var auth
    let tab: MainTab
    let onPlay: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // ⚠️ 진행 표시는 여기 있으면 안 된다. 이 바는 설치됨 탭·태블릿에서 그리지
            //    않는데, 모드 로더 설치는 바로 그 탭에서 시작한다 — 진척도가 통째로
            //    사라졌다. 탭·기기와 무관하게 뜨도록 본문 쪽으로 옮겼다.
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(LuxeColor.textMain)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 9))
                        .foregroundStyle(LuxeColor.textSub)
                        .lineLimit(1)
                }
                Spacer()
                Button(action: onPlay) {
                    if launcher.progress.isActive {
                        ProgressView().tint(.white).frame(width: 60)
                    } else {
                        Text(auth.isLoggedIn ? "▶ Play" : "Sign in")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 60)
                    }
                }
                .buttonStyle(LuxeButtonStyle(height: 38, radius: LuxeDesign.controlRadius))
                .fixedSize()
                .disabled(!canPlay)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
        }
        .background(LuxeColor.bgSurface)
        // ⚠️ 예전에는 위쪽 모서리가 둥근 테두리(UnevenRoundedRectangle)를 둘렀다.
        //    화면 폭을 꽉 채우는 바에 둥근 모서리를 주면 양 끝에 배경이 비쳐 떠 보인다.
        //    경계는 얇은 선 하나면 충분하다.
        .overlay(alignment: .top) {
            Rectangle().frame(height: 1).foregroundStyle(LuxeColor.bgBorder)
        }
    }

    private var selectedInstance: InstanceMeta? {
        InstanceStore.shared.instances.first { $0.id == launcher.selectedInstanceId }
    }

    private var title: String {
        tab == .installed
            ? (selectedInstance?.name ?? String(localized: "Pick an instance"))
            : (launcher.selectedVersion?.id ?? String(localized: "Pick a version"))
    }

    private var subtitle: String {
        tab == .installed
            ? (selectedInstance.map { "MC \($0.mcVersion) · \($0.loaderLabel)" } ?? "")
            : (launcher.selectedVersion?.type ?? "")
    }

    private var canPlay: Bool {
        if launcher.progress.isActive { return false }
        if !auth.isLoggedIn { return true }   // 누르면 로그인으로 유도
        return tab == .installed
            ? selectedInstance != nil
            : launcher.selectedVersion.map { VersionRules.isSupported($0.id) } ?? false
    }
}

// MARK: - 실행 준비 모달

private struct LaunchingDialog: View {
    let meta: InstanceMeta

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ProgressView().tint(LuxeColor.primary)
                    Text("Starting the game")
                        .font(.system(size: Sizing.isTablet ? 16 : 14, weight: .bold))
                        .foregroundStyle(LuxeColor.textMain)
                }
                Text(meta.name)
                    .font(.system(size: Sizing.isTablet ? 14 : 12, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                    .lineLimit(2)
                Text("Getting Minecraft ready.\nJust a moment.")
                    .font(.system(size: Sizing.isTablet ? 12 : 10))
                    .foregroundStyle(LuxeColor.textSub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            // ⚠️ maxWidth 로 두면 **내용이 폭을 정한다.** 서브 문구가 한 줄로 뻗어서
            //    바닐라(이름이 짧다)든 모드팩이든 늘 360 까지 벌어졌다.
            //    고정 폭이라야 어느 인스턴스에서나 같은 크기로 보인다.
            .frame(width: Sizing.isTablet ? 300 : 240, alignment: .leading)
            .luxeCard(radius: 16)
        }
    }
}

// MARK: - 왼쪽 메뉴 행

/// ⚠️ 두 종류를 한 눈에 구분해야 한다 — 오른쪽 칸을 바꾸는 항목은 **선택 상태**로,
///    전체 화면을 미는 항목은 **꺾쇠**로 표시한다. 같은 모양이면 눌러봐야 알 수 있다.
private struct SectionRow: View {
    let section: MainSection
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: section.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selected ? .white : LuxeColor.primary)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 1) {
                    Text(section.title)
                        .font(.system(size: 13, weight: selected ? .bold : .semibold))
                        .foregroundStyle(selected ? .white : LuxeColor.textMain)
                    Text(section.subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(selected ? .white.opacity(0.7) : LuxeColor.textSub)
                }
                .lineLimit(1)

                Spacer(minLength: 4)

                if section.showsInDetail {
                    if selected {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 6))
                            .foregroundStyle(.white)
                    }
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(LuxeColor.textSub)
                }
            }
            .padding(.horizontal, 12)
            // ⚠️ 폰 가로에서 항목 6개가 **스크롤 없이** 들어가야 한다. 11pt 였을 때는
            //    한 줄이 51pt 라 6줄이 346pt — 상단바를 뺀 가용 높이(약 320pt)를 넘겨
            //    마지막 두 개("온라인 LAN"·"업데이트 노트")가 화면 밖으로 밀렸다.
            //    스크롤은 되지만, 메뉴가 스크롤될 거라고 기대하는 사람은 없다.
            .padding(.vertical, Sizing.isTablet ? 11 : 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .luxeSelectableCard(selected: selected, radius: LuxeDesign.controlRadius)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 버전 변경 시트

