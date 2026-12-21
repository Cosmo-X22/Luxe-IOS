import SwiftUI

private enum LauncherTab: String, CaseIterable, Identifiable {
    case home, instances, discover, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: return String(localized: "Home")
        case .instances: return String(localized: "Instances")
        case .discover: return String(localized: "Discover")
        case .settings: return String(localized: "Settings")
        }
    }
    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .instances: return "square.stack.3d.up.fill"
        case .discover: return "safari.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct MainView: View {
    @Environment(LauncherModel.self) private var launcher
    @Environment(AuthStore.self) private var auth
    @State private var tab: LauncherTab = .home
    @AppStorage("design.accent") private var selectedAccent = "gold"
    @State private var showVersions = false
    @State private var showLoader = false
    @State private var showNotes = false
    @State private var pendingVersion: VersionEntry?
    @State private var showAllVersions = false
    @State private var versionQuery = ""

    private var instances: [InstanceMeta] { InstanceStore.shared.instances }

    var body: some View {
        @Bindable var launcher = launcher
        ZStack {
            LauncherBackdrop()
            Group {
                switch tab {
                case .home, .instances: library
                case .discover:
                    VStack(spacing: 0) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Discover").font(.title2.bold())
                                Text("Find mods, modpacks, and more.").font(.subheadline).foregroundStyle(LuxeColor.textSub)
                            }
                            Spacer()
                        }.padding(.horizontal, Sizing.isTablet ? 32 : 18).padding(.top, 18).padding(.bottom, 8)
                        ContentBrowserView(transparentBackground: true)
                    }
                case .settings: SettingsHubView()
                }
            }
        }
        .tint(LuxeColor.primary)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if launcher.progress.isActive || launcher.progress.phase == .error {
                    ProgressRow(progress: launcher.progress)
                        .padding(12).modifier(LauncherGlass(radius: 16))
                }
                tabBar
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .sheet(isPresented: $showVersions, onDismiss: {
            if pendingVersion != nil { showLoader = true }
        }) { versionPicker.environment(launcher).environment(auth) }
        .sheet(isPresented: $showNotes) {
            NavigationStack { ReleaseNotesView().toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showNotes = false } } } }
        }
        .sheet(isPresented: $showLoader, onDismiss: { pendingVersion = nil }) {
            if let version = pendingVersion {
                LoaderSelectSheet(version: version) { loader, loaderVersion in
                    showLoader = false
                    Task { await launcher.installAndPlay(version: version, loader: loader, loaderVersion: loaderVersion) }
                }
                .environment(launcher).environment(auth)
            }
        }
        .alert(item: $launcher.alert) { alert in
            if let confirm = alert.confirm {
                return Alert(title: Text(alert.title), message: Text(alert.message),
                             primaryButton: .default(Text(alert.confirmTitle ?? "OK"), action: confirm),
                             secondaryButton: .cancel(Text("Later")))
            }
            return Alert(title: Text(alert.title), message: Text(alert.message), dismissButton: .default(Text("OK")))
        }
        .onChange(of: auth.error) { _, error in
            guard let error, !error.isEmpty else { return }
            launcher.alert = LauncherModel.AlertMessage(title: "Sign-in failed", message: error)
            auth.error = nil
        }
        .onAppear { InstanceStore.shared.reload() }
        .onChange(of: launcher.runningInstance) { _, value in
            if value == nil { InstanceStore.shared.reload() }
        }
        .overlay {
            if auth.isBusy || launcher.launchingInstance != nil {
                ZStack {
                    Color.black.opacity(0.55).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView().tint(LuxeColor.primary)
                        Text(auth.isBusy ? (auth.progress ?? "Signing in…") : "Starting the game…")
                            .font(.subheadline.weight(.medium))
                    }.padding(28).modifier(LauncherGlass())
                }
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(LauncherTab.allCases) { item in
                Button { withAnimation(.easeInOut(duration: 0.15)) { tab = item } } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon).font(.system(size: 17, weight: .semibold))
                        Text(item.title).font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(tab == item ? LuxeColor.primary : LuxeColor.textSub)
                    .frame(maxWidth: .infinity).frame(height: 54)
                    .background(tab == item ? LuxeColor.primary.opacity(0.12) : .clear,
                                in: RoundedRectangle(cornerRadius: LuxeDesign.controlRadius, style: .continuous))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityValue(tab == item ? "Selected" : "")
            }
        }
        .padding(6).modifier(LauncherGlass(radius: 24))
    }

    private var library: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                if tab == .home { welcome }
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tab == .home ? "Your instances" : "Instances")
                            .font(.title2.bold())
                        Text("Your games, ready when you are.")
                            .font(.subheadline).foregroundStyle(LuxeColor.textSub)
                    }
                    Spacer()
                    Button { showVersions = true } label: {
                        Label("Create", systemImage: "plus").font(.subheadline.bold())
                    }.buttonStyle(LibraryButtonStyle())
                    .accessibilityLabel("Create instance")
                }
                if instances.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "square.stack.3d.up.slash").font(.largeTitle).foregroundStyle(LuxeColor.primary)
                        Text("No instances yet").font(.headline)
                        Text("Create an instance or discover a modpack to get started.")
                            .font(.subheadline).foregroundStyle(LuxeColor.textSub).multilineTextAlignment(.center)
                        Button("Browse modpacks") { tab = .discover }.buttonStyle(LibraryButtonStyle())
                    }
                    .frame(maxWidth: .infinity).padding(32).modifier(LauncherGlass(radius: 20))
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260, maximum: 560), spacing: 14)], spacing: 14) {
                        ForEach(instances) { meta in instanceCard(meta) }
                    }
                }
                if tab == .home {
                    HStack(spacing: 12) {
                        quickAction("Discover content", icon: "safari") { tab = .discover }
                        quickAction("Edit controls", icon: "keyboard") { launcher.path.append(.keyLayout) }
                    }
                    HStack(spacing: 12) {
                        quickAction("Terracotta", icon: "cube.transparent") { launcher.path.append(.terracotta) }
                        quickAction("Release notes", icon: "doc.text") { showNotes = true }
                    }
                }
            }
            .frame(maxWidth: 1150).frame(maxWidth: .infinity)
            .padding(.horizontal, Sizing.isTablet ? 32 : 18).padding(.top, 22).padding(.bottom, 24)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image("logo").resizable().scaledToFit().frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text("LUXE").font(.system(size: 15, weight: .semibold, design: .serif)).tracking(3)
                Text("MINECRAFT, REFINED").font(.system(size: 8, weight: .bold)).tracking(1.8).foregroundStyle(LuxeColor.primary)
            }
            Spacer()
            Menu {
                if auth.isLoggedIn {
                    Button("Sign out", role: .destructive) { auth.logout() }
                } else {
                    Button("Sign in with Microsoft") { Task { await auth.login() } }
                }
            } label: {
                Label(auth.isLoggedIn ? (auth.username ?? "Account") : "Sign in", systemImage: "person.crop.circle")
                    .font(.subheadline.weight(.semibold)).lineLimit(1)
                    .padding(.horizontal, 13).padding(.vertical, 10).modifier(LauncherGlass(radius: 14))
            }
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("YOUR NEXT ADVENTURE").font(.caption.bold()).tracking(1.5).foregroundStyle(LuxeColor.primary)
            Text("Welcome back.").font(.system(size: Sizing.isTablet ? 36 : 29, weight: .bold, design: .rounded))
            Text("Pick up where you left off, or find something new to play.")
                .font(.subheadline).foregroundStyle(LuxeColor.textSub)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(Sizing.isTablet ? 28 : 20)
        .background(LinearGradient(colors: [LuxeColor.primary.opacity(0.18), LuxeColor.bgSurface.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.08)))
    }

    private func instanceCard(_ meta: InstanceMeta) -> some View {
        HStack(spacing: 14) {
            Button { launcher.path.append(.instanceContent(meta.id)) } label: {
                HStack(spacing: 14) {
                    InstanceIcon(meta: meta, size: 58)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(meta.name).font(.headline).lineLimit(1)
                        Text("Minecraft \(meta.mcVersion)").font(.subheadline).foregroundStyle(LuxeColor.textSub).lineLimit(1)
                        Text(meta.loaderLabel).font(.caption.weight(.medium)).foregroundStyle(LuxeColor.primary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens installed mods and content")
            Spacer(minLength: 4)
            VStack(spacing: 8) {
                Button { play(meta) } label: { Image(systemName: "play.fill").frame(width: 40, height: 36) }
                    .buttonStyle(LibraryButtonStyle()).disabled(launcher.progress.isActive)
                    .accessibilityLabel("Play \(meta.name)")
                Button { launcher.path.append(.instanceSettings(meta.id)) } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 28).contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(LuxeColor.textSub)
                    .accessibilityLabel("Settings for \(meta.name)")
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).modifier(LauncherGlass(radius: 20))
    }

    private func quickAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon).foregroundStyle(LuxeColor.primary)
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.caption)
            }.padding(16).frame(maxWidth: .infinity).modifier(LauncherGlass(radius: 16))
        }.buttonStyle(.plain)
    }

    private func play(_ meta: InstanceMeta) {
        guard auth.isLoggedIn else { Task { await auth.login() }; return }
        launcher.selectedInstanceId = meta.id
        launcher.launch(meta)
    }

    private var versionPicker: some View {
        NavigationStack {
            List {
                if launcher.isLoadingVersions { ProgressView("Loading versions…") }
                if let error = launcher.versionLoadError, launcher.versions.isEmpty {
                    Text(error).foregroundStyle(.secondary)
                    Button("Try again") { Task { await launcher.loadVersions() } }
                }
                Toggle("Show snapshots and older versions", isOn: $showAllVersions)
                ForEach(launcher.versions.filter { (showAllVersions || $0.isRelease) && (versionQuery.isEmpty || $0.id.localizedCaseInsensitiveContains(versionQuery)) }) { version in
                    Button {
                        guard auth.isLoggedIn else { showVersions = false; Task { await auth.login() }; return }
                        pendingVersion = version
                        launcher.selectedVersion = version
                        showVersions = false
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(version.id).foregroundStyle(.primary)
                                Text(version.type).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !VersionRules.isSupported(version.id) { Text("Unsupported").font(.caption).foregroundStyle(.red) }
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                    }.disabled(!VersionRules.isSupported(version.id))
                }
            }
            .searchable(text: $versionQuery, prompt: "Search versions")
            .navigationTitle("Create instance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { showVersions = false } } }
        }
    }
}

private struct LibraryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(LuxeColor.onPrimary)
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(LuxeColor.primary.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 12))
    }
}
