import SwiftUI

/// 모드/모드팩/리소스팩/셰이더/맵 탐색. 안드로이드 `ContentPackBrowserScreen` 이식.
///
/// 상단: 소스(CurseForge/Modrinth) 세그먼트 + 종류 탭 + 검색창
/// 목록: 로고 · 이름 · 요약 · 다운로드 수
struct ContentBrowserView: View {
    var transparentBackground: Bool
    private let targetInstanceId: String?
    private let initialType: ContentType

    init(transparentBackground: Bool = false, targetInstanceId: String? = nil,
         initialType: ContentType = .modpack) {
        self.transparentBackground = transparentBackground
        self.targetInstanceId = targetInstanceId
        self.initialType = initialType
        _type = State(initialValue: targetInstanceId == nil ? initialType : (initialType == .modpack ? .mod : initialType))
    }

    @Environment(LauncherModel.self) private var launcher

    // 키가 있으면 CurseForge 를 기본으로 연다 — 모드팩이 훨씬 많다.
    @State private var source: ContentSource = CurseForgeAPI.isConfigured ? .curseforge : .modrinth
    @State private var type: ContentType = .modpack
    @State private var query = ""
    @State private var items: [ContentItem] = []
    @State private var isLoading = false
    @State private var searchError: String?
    @State private var showCaution = false
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            if !transparentBackground { LauncherBackdrop() }

            VStack(spacing: 0) {
                filters
                list
            }
        }
        .navigationTitle(targetInstanceId == nil ? String(localized: "More content") : String(localized: "Add content"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task { await search() }
        .onChange(of: source) { _, new in
            // 소스를 바꿨는데 그 소스에 없는 탭이면(Modrinth 의 맵) 되돌린다.
            let types = ContentType.tabs(for: new).filter { targetInstanceId == nil || $0 != .modpack }
            if !types.contains(type), let fallback = types.first { type = fallback }
            scheduleSearch()
        }
        .onChange(of: type) { _, _ in
            // 모드팩은 호환성 경고를 한 번 띄운다(안드로이드와 동일).
            if type == .modpack, !AppSettingsStore.load().neverShowCautionAgain {
                showCaution = true
            }
            scheduleSearch()
        }
        .onChange(of: query) { _, _ in scheduleSearch() }
        .alert("⚠️ Careful", isPresented: $showCaution) {
            Button("Got it") {}
            Button("Do not show again") {
                var s = AppSettingsStore.load()
                s.neverShowCautionAgain = true
                AppSettingsStore.save(s)
            }
        } message: {
            Text("A modpack may not work properly, depending on the device and renderer.")
        }
    }

    private var availableTypes: [ContentType] {
        ContentType.tabs(for: source).filter { targetInstanceId == nil || $0 != .modpack }
    }

    private var filters: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(ContentSource.allCases) { item in
                    let selected = source == item
                    Button { source = item } label: {
                        Text(item.label + (item == .curseforge && !CurseForgeAPI.isConfigured ? " (no key)" : ""))
                            .font(.subheadline.weight(selected ? .bold : .medium))
                            .foregroundStyle(selected ? LuxeColor.textMain : LuxeColor.textSub)
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .contentShape(Rectangle())
                            .launcherGlass(radius: 12, selected: selected)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(availableTypes) { t in
                        let selected = type == t
                        Button { type = t } label: {
                            Text("\(t.emoji) \(t.label)")
                                .font(.system(size: 12, weight: selected ? .bold : .regular))
                                .foregroundStyle(selected ? .white : LuxeColor.textSub)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .launcherGlass(radius: LuxeDesign.controlRadius, selected: selected)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 8) {
                Text("🔎").font(.system(size: 14))
                TextField(String(localized: "Search"), text: $query)
                    .font(.system(size: 13))
                    .foregroundStyle(LuxeColor.textMain)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !query.isEmpty {
                    Button { query = "" } label: { Text("✕").foregroundStyle(LuxeColor.textSub) }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .launcherGlass(radius: 12)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .launcherGlass(radius: 20)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    @ViewBuilder
    private var list: some View {
        if isLoading && items.isEmpty {
            Spacer(); ProgressView().tint(LuxeColor.primary); Spacer()
        } else if items.isEmpty {
            Spacer()
            VStack(spacing: 6) {
                Text(source == .curseforge && !CurseForgeAPI.isConfigured ? "🔑" : "🫥")
                    .font(.system(size: 40))
                Text(searchError ?? (source == .curseforge && !CurseForgeAPI.isConfigured
                     ? "Add a CurseForge API key in Settings to search CurseForge."
                     : String(localized: "No results")))
                    .font(.system(size: 13)).foregroundStyle(LuxeColor.textSub)
                    .multilineTextAlignment(.center)
            }
            .padding(32)
            Spacer()
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(items) { item in
                        Button {
                            if let targetInstanceId {
                                launcher.path.append(.instanceContentDetail(item, targetInstanceId))
                            } else {
                                launcher.path.append(.contentDetail(item))
                            }
                        } label: {
                            ContentRow(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }
        }
    }

    private func scheduleSearch() {
        // 타이핑마다 때리지 않도록 300ms 디바운스.
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await search()
        }
    }

    private func search() async {
        let requestedSource = source
        let requestedQuery = query
        let requestedType = type
        isLoading = true
        searchError = nil
        let results: [ContentItem]
        var failure: String?
        if requestedSource == .curseforge {
            do {
                results = try await CurseForgeAPI.searchChecked(query: requestedQuery, type: requestedType,
                                                                 gameVersion: nil, loader: nil)
            } catch {
                results = []
                failure = error.localizedDescription
            }
        } else {
            results = await ContentAPI.search(source: requestedSource, query: requestedQuery,
                                              type: requestedType, gameVersion: nil, loader: nil)
        }
        guard !Task.isCancelled, source == requestedSource, query == requestedQuery,
              type == requestedType else { return }
        items = results
        searchError = failure
        isLoading = false
    }
}

struct ContentRow: View {
    let item: ContentItem

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: item.logoURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Image("anvil").resizable().scaledToFit().padding(8)
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(LuxeColor.textMain)
                    .lineLimit(1)
                Text(item.summary)
                    .font(.system(size: 11))
                    .foregroundStyle(LuxeColor.textSub)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 8) {
                    Text("⬇ \(item.downloadsLabel)")
                    if let author = item.author { Text("· \(author)").lineLimit(1) }
                }
                .font(.system(size: 10))
                .foregroundStyle(LuxeColor.textSub.opacity(0.8))
            }

            Spacer()
            Text("›").foregroundStyle(LuxeColor.textSub)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .launcherGlass(radius: 16)
    }
}
