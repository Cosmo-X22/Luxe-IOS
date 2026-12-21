import SwiftUI

/// JVM/게임플레이 설정 화면. 안드로이드 `SettingsScreen` 이식.
/// 섹션 구성(렌더러 → 화면 → 메모리 → 게임플레이 → 고급)과 문구를 그대로 유지했다.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var settings = JvmSettingsStore.load()
    @State private var renderer = RendererStore.load()
    @State private var saved = false
    @State private var language = AppLanguage.current
    @State private var pairingReady = PairingFile.isReady
    @State private var showPairingPicker = false
    @State private var pairingError = false
    @State private var curseForgeKey = ""
    @State private var curseForgeKeyMessage: String?

    private let ceiling = JvmSettingsStore.maxHeapCeilingMb

    var body: some View {
        ZStack {
            LauncherBackdrop()

            ScrollView {
                VStack(spacing: Sizing.isTablet ? 16 : 10) {
                    if saved {
                        Text("✅ Settings saved")
                            .font(.system(size: Sizing.isTablet ? 13 : 11))
                            .foregroundStyle(LuxeColor.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(LuxeColor.primary.opacity(0.1))
                    }

                    languageSection
                    rendererSection
                    screenSection
                    memorySection
                    gameplaySection
                    pairingSection
                    curseForgeSection
                    advancedSection
                }
                .padding(Sizing.isTablet ? 20 : 12)
            }
        }
        .navigationTitle(String(localized: "JVM settings"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Reset") {
                    settings = JvmSettingsStore.reset()
                    flashSaved()
                }
                .foregroundStyle(LuxeColor.red)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") {
                    JvmSettingsStore.save(settings)
                    RendererStore.save(renderer)
                    flashSaved()
                }
                .fontWeight(.bold)
                .foregroundStyle(LuxeColor.primary)
            }
        }
    }

    // MARK: - 섹션

    private var languageSection: some View {
        Section(String(localized: "Language"),
                note: String(localized: "Takes effect the next time you open the app.")) {
            ForEach(AppLanguage.allCases) { item in
                Button {
                    language = item
                    AppLanguage.apply(item)
                } label: {
                    HStack {
                        Text(item.displayName)
                            .font(.system(size: Sizing.isTablet ? 14 : 12, weight: .bold))
                            .foregroundStyle(LuxeColor.textMain)
                        Spacer()
                        if language == item {
                            Text("✓").foregroundStyle(LuxeColor.primary).fontWeight(.bold)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .launcherGlass(radius: LuxeDesign.controlRadius, selected: language == item)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var curseForgeSection: some View {
        Section("CurseForge API", note: "Enter your own CurseForge API key. It is stored in the iOS Keychain and sent only to CurseForge.") {
            SecureField("CurseForge API key", text: $curseForgeKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .launcherGlass(radius: LuxeDesign.controlRadius)
            HStack {
                Button("Save API key") {
                    if CurseForgeAPI.saveAPIKey(curseForgeKey) {
                        curseForgeKey = ""
                        curseForgeKeyMessage = "API key saved. Reopen the content browser to use it."
                    } else {
                        curseForgeKeyMessage = "Could not save the key. Remove spaces and try again."
                    }
                }
                .disabled(curseForgeKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
                Button("Remove saved key", role: .destructive) {
                    CurseForgeAPI.removeAPIKey()
                    curseForgeKey = ""
                    curseForgeKeyMessage = "Saved key removed. A bundled key may still be used if configured."
                }
            }
            if let curseForgeKeyMessage {
                Text(curseForgeKeyMessage).font(.footnote).foregroundStyle(LuxeColor.textSub)
            }
        }
    }

    private var rendererSection: some View {
        Section("Default renderer", note: "The renderer new instances use. You can also set one per instance.") {
            ForEach(Renderer.allCases) { item in
                Button { renderer = item } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Text(item.emoji).font(.system(size: 22))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.displayName)
                                .font(.system(size: Sizing.isTablet ? 14 : 12, weight: .bold))
                                .foregroundStyle(LuxeColor.textMain)
                            Text(item.summary)
                                .font(.system(size: Sizing.isTablet ? 12 : 10))
                                .foregroundStyle(LuxeColor.textSub)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        if renderer == item {
                            Text("✓").foregroundStyle(LuxeColor.primary).fontWeight(.bold)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .launcherGlass(radius: LuxeDesign.controlRadius, selected: renderer == item)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 지금 배율에서 HUD 가 얼마나 커지는지. 기준은 55%(가장 흔한 기본값)가 아니라
    /// **이 화면에서 가능한 최대**(가상 높이 240)로 잡는다 — "최대의 몇 %" 가 직관적이다.
    private var hudLabel: String {
        let full = JvmSettings.lastFullFramebufferHeight
        let now = JvmSettings.hudRelativeSize(fullHeightPx: full,
                                              percent: settings.resolutionScalePercent)
        let best = (JvmSettings.resScaleMin...JvmSettings.resScaleMax)
            .map { JvmSettings.hudRelativeSize(fullHeightPx: full, percent: $0) }
            .max() ?? now
        return "\(Int((now / best * 100).rounded()))%"
    }

    private var screenSection: some View {
        Section("Display") {
            toggleRow("🖥", String(localized: "Full screen"), String(localized: "Hides the system bars and fills the screen"),
                      isOn: $settings.fullscreen)

            sliderRow(
                "📐", String(localized: "Render resolution"),
                value: Binding(
                    get: { Double(settings.resolutionScalePercent) },
                    set: { settings.resolutionScalePercent = Int($0) }
                ),
                range: Double(JvmSettings.resScaleMin)...Double(JvmSettings.resScaleMax),
                step: 5,
                valueLabel: "\(settings.resolutionScalePercent)% · HUD \(hudLabel)",
                note: String(localized: "Lower means a smaller framebuffer: more FPS and a slightly softer picture.\n")
                    + String(localized: "HUD size does not scale proportionally — Minecraft keeps a virtual screen of ")
                    + String(localized: "at least 320x240, so there are steps where raising the scale makes the inventory ")
                    + String(localized: "smaller. The larger the HUD multiplier above, the bigger the inventory and hotbar.")
            )

            hudRow
        }
    }

    /// HUD 크기를 해상도와 **따로** 고르게 한다.
    ///
    /// ⚠️ "자동" 은 마인크래프트가 정하는 값이고, 폰 가로 화면에서는 항상 스케일 2 에서
    ///    막힌다(가상 화면 ≥ 320x240 이 하드코딩돼 있다). 그 위 단계들은 그 하한을
    ///    실행 중에 낮춰서 얻는 것이라 게임 설정만으로는 나오지 않는다.
    ///
    /// ⚠️ **잘리는 단계는 아예 못 고르게 한다.** 하한을 낮추면 GUI 가 화면보다 커질 수
    ///    있는데(대형 상자가 222 로 가장 크다), 그건 HUD 가 커진 게 아니라 못 쓰게 된
    ///    것이다. 지금 해상도에서 안 되는 단계에는 필요한 해상도를 같이 적어 준다.
    private var hudRow: some View {
        let fullH = JvmSettings.lastFullFramebufferHeight
        let fbH = fullH * settings.resolutionScalePercent / 100
        let maxScale = JvmSettings.maxHudScale(framebufferHeight: fbH)
        let autoScale = JvmSettings.guiScale(fullHeightPx: fullH,
                                             percent: settings.resolutionScalePercent)
        let chosen = settings.hudScale == 0
            ? autoScale
            : JvmSettings.effectiveHudScale(settings.hudScale, framebufferHeight: fbH)

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("🔍").font(.system(size: 18))
                Text("HUD size").font(.system(size: 14, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                Spacer()
                Text(settings.hudScale == 0 ? "Auto (\(autoScale)×)" : "\(chosen)×")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(LuxeColor.primary)
            }

            HStack(spacing: 6) {
                hudChoice(0, label: String(localized: "Auto"), enabled: true)
                ForEach(2...4, id: \.self) { value in
                    hudChoice(value, label: "\(value)×", enabled: value <= maxScale)
                }
            }

            Text(hudNote(maxScale: maxScale, autoScale: autoScale, fullH: fullH))
                .font(.system(size: 10))
                .foregroundStyle(LuxeColor.textSub)
        }
        .padding(14)
        .launcherGlass(radius: LuxeDesign.controlRadius)
    }

    /// 고를 수 없는 단계는 눌리지 않고 흐리게 둔다 — 숨기면 왜 없는지 알 수 없다.
    private func hudChoice(_ value: Int, label: String, enabled: Bool) -> some View {
        let selected = settings.hudScale == value
        return Button { if enabled { settings.hudScale = value } } label: {
            Text(label)
                .font(.system(size: 12, weight: selected ? .bold : .regular))
                .foregroundStyle(!enabled ? LuxeColor.textSub.opacity(0.4)
                                 : selected ? .white : LuxeColor.textSub)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .launcherGlass(radius: LuxeDesign.controlRadius, selected: selected)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func hudNote(maxScale: Int, autoScale: Int, fullH: Int) -> String {
        // 다음 단계를 열려면 해상도를 얼마나 올려야 하는지 알려준다.
        if maxScale < 4,
           let need = JvmSettings.minResolutionPercent(forHudScale: maxScale + 1,
                                                       fullHeightPx: fullH),
           need > settings.resolutionScalePercent {
            return String(localized: "The inventory and hotbar grow, and the touch areas grow with them. ")
                 + "\(maxScale + 1)× is locked to avoid clipping large chests — "
                 + "increase render resolution to at least \(need)% to unlock it."
        }
        return maxScale > autoScale
            ? String(localized: "The inventory and hotbar grow, and the touch areas grow with them. Steps that would cut things off are locked.")
            : String(localized: "At this resolution the automatic value is already the maximum. Raise the resolution to unlock bigger steps.")
    }
    private var memorySection: some View {
        Section("Memory", note: "Device memory \(JvmSettingsStore.totalRamMb)MB · recommended limit \(ceiling)MB") {
            sliderRow(
                "🧠", String(localized: "Max heap (-Xmx)"),
                value: Binding(get: { Double(settings.maxHeapMb) },
                               set: { settings.maxHeapMb = Int($0) }),
                range: 512...Double(ceiling), step: 128,
                valueLabel: "\(settings.maxHeapMb)MB",
                // iOS 는 앱당 메모리 상한이 물리 메모리보다 훨씬 낮고 넘으면 경고 없이 죽는다.
                note: String(localized: "Set it too high and iOS kills the app. Around 2048MB is plenty unless you run modpacks.")
            )
            toggleRow("♻️", String(localized: "Use G1 GC"), String(localized: "A collector with short pauses. Usually worth leaving on"),
                      isOn: $settings.useG1GC)
        }
    }

    private var gameplaySection: some View {
        Section("Gameplay") {
            sliderRow(
                "🌍", String(localized: "Render distance"),
                value: Binding(get: { Double(settings.renderDistance) },
                               set: { settings.renderDistance = Int($0) }),
                range: 2...16, step: 1,
                valueLabel: "\(settings.renderDistance) chunks",
                note: String(localized: "Applies to the first launch only. After that the game keeps whatever you set in-game.")
            )
            sliderRow(
                "🖱", String(localized: "Mouse sensitivity"),
                value: $settings.mouseSensitivity,
                range: 0.3...4, step: 0.1,
                valueLabel: String(format: "%.1f×", settings.mouseSensitivity),
                note: nil
            )
            toggleRow("🚀", String(localized: "Unlock the frame rate"), String(localized: "260 FPS cap, VSync off"),
                      isOn: $settings.unlockFps)
            toggleRow("☁️", String(localized: "Turn clouds off"), String(localized: "Skips cloud rendering to free up frames"),
                      isOn: $settings.disableClouds)
        }
    }

    /// JIT pairing file — 한 번 넣으면 앱이 키체인에 보관해서 재설치해도 살아남는다.
    private var pairingSection: some View {
        Section("JIT pairing file",
                note: "The pairing file used to enable JIT. Import it once; "
                    + "the app keeps it even after reinstalling.") {
            HStack(spacing: 10) {
                Text(pairingReady ? "✅" : "⚠️")
                VStack(alignment: .leading, spacing: 2) {
                    Text(pairingReady ? "Stored" : "Not configured")
                        .font(.system(size: Sizing.isTablet ? 14 : 12, weight: .semibold))
                        .foregroundStyle(LuxeColor.textMain)
                    Text(pairingReady
                         ? "Restored automatically after reinstalling."
                         : "Select a pairing file created on your Mac.")
                        .font(.system(size: Sizing.isTablet ? 12 : 10))
                        .foregroundStyle(LuxeColor.textSub)
                }
                Spacer()
                Button(pairingReady ? "Replace" : "Import") { showPairingPicker = true }
                    .font(.system(size: Sizing.isTablet ? 13 : 11, weight: .semibold))
                    .foregroundStyle(LuxeColor.primary)
            }
        }
        .onAppear { pairingReady = PairingFile.isReady }
        .fileImporter(isPresented: $showPairingPicker,
                      allowedContentTypes: [.propertyList, .data]) { result in
            // ⚠️ 내용으로 검사한다 — lockdown 페어 기록은 확장자가 같아도 터널이 거절한다.
            guard case .success(let url) = result, PairingFile.importFile(at: url) else {
                pairingError = true
                return
            }
            pairingReady = true
        }
        .alert("This is not a valid pairing file", isPresented: $pairingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Use a pairing file created by idevice-tools rppairing.")
        }
    }

    private var advancedSection: some View {
        Section("Advanced", note: "One per line. Only use this if you know what it does.") {
            TextEditor(text: $settings.extraJvmArgs)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(LuxeColor.textMain)
                .scrollContentBackground(.hidden)
                .frame(height: 100)
                .padding(8)
                .launcherGlass(radius: LuxeDesign.controlRadius)
        }
    }

    // MARK: - 재사용 행

    /// 안드로이드가 SettingToggleRow / SettingSliderRow / 섹션 Column 을 화면마다 다시
    /// 만들던 걸 여기 세 개로 모았다.
    private struct Section<Content: View>: View {
        let title: String
        var note: String?
        @ViewBuilder let content: Content

        init(_ title: String, note: String? = nil, @ViewBuilder content: () -> Content) {
            self.title = title
            self.note = note
            self.content = content()
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 10) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: Sizing.isTablet ? 15 : 12, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                if let note {
                    Text(LocalizedStringKey(note))
                        .font(.system(size: Sizing.isTablet ? 12 : 10))
                        .foregroundStyle(LuxeColor.textSub)
                }
                content
            }
            .padding(Sizing.pick(16, 12, 9))
            .frame(maxWidth: .infinity, alignment: .leading)
            .launcherGlass(radius: 16)
        }
    }

    private func toggleRow(_ emoji: String, _ title: String, _ subtitle: String,
                           isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            Text(emoji).font(.system(size: 18))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                Text(subtitle).font(.system(size: 11)).foregroundStyle(LuxeColor.textSub)
            }
            Spacer()
            Toggle("", isOn: isOn).labelsHidden().tint(LuxeColor.primary)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .launcherGlass(radius: LuxeDesign.controlRadius)
    }

    private func sliderRow(_ emoji: String, _ title: String, value: Binding<Double>,
                           range: ClosedRange<Double>, step: Double,
                           valueLabel: String, note: String?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(emoji).font(.system(size: 18))
                Text(title).font(.system(size: 14, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                Spacer()
                Text(valueLabel)
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundStyle(LuxeColor.primary)
            }
            Slider(value: value, in: range, step: step).tint(LuxeColor.primary)
            if let note {
                Text(note).font(.system(size: 10)).foregroundStyle(LuxeColor.textSub)
            }
        }
        .padding(14)
        .launcherGlass(radius: LuxeDesign.controlRadius)
    }

    private func flashSaved() {
        saved = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            saved = false
        }
    }
}
