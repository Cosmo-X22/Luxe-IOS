import SwiftUI
import UIKit

/// Per-instance content hub. Search and install destinations stay bound to this instance.
struct InstanceContentView: View {
    let instanceId: String

    @Environment(LauncherModel.self) private var launcher
    @State private var meta: InstanceMeta?
    @State private var category: ContentType = .mod
    @State private var installed: [InstalledResource] = []
    @State private var selectedWorld: String?
    @State private var confirmDelete: InstalledResource?

    private let categories: [ContentType] = [.mod, .shader, .resourcepack, .datapack, .world]

    private var worldNames: [String] {
        guard let meta else { return [] }
        let saves = meta.dir.appending(path: "saves")
        return ((try? FileManager.default.contentsOfDirectory(at: saves, includingPropertiesForKeys: [.isDirectoryKey])) ?? [])
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                && FileManager.default.fileExists(atPath: $0.appending(path: "level.dat").path) }
            .map(\.lastPathComponent).sorted()
    }

    var body: some View {
        ZStack {
            LauncherBackdrop()
            VStack(spacing: 0) {
                if let meta {
                    instanceHeader(meta)
                    categoryPicker
                    if category == .datapack { worldPicker }
                    contentList
                } else {
                    ProgressView().tint(LuxeColor.primary)
                }
            }
        }
        .navigationTitle(String(localized: "Instance content"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear(perform: reload)
        .onChange(of: category) { _, _ in reload() }
        .onChange(of: selectedWorld) { _, _ in reload() }
        .confirmationDialog("Remove this file?", isPresented: Binding(
            get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }
        ), titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let resource = confirmDelete { try? FileManager.default.removeItem(at: resource.url) }
                confirmDelete = nil
                reload()
            }
            Button("Cancel", role: .cancel) { confirmDelete = nil }
        } message: {
            Text(confirmDelete?.name ?? "")
        }
    }

    private func instanceHeader(_ meta: InstanceMeta) -> some View {
        HStack(spacing: 12) {
            InstanceIcon(meta: meta, size: 50)
            VStack(alignment: .leading, spacing: 3) {
                Text(meta.name).font(.headline).foregroundStyle(LuxeColor.textMain)
                Text("Minecraft \(meta.mcVersion) · \(meta.loaderLabel)")
                    .font(.caption).foregroundStyle(LuxeColor.textSub)
            }
            Spacer()
            Button { launcher.path.append(.instanceSettings(instanceId)) } label: {
                Image(systemName: "gearshape").font(.system(size: 16, weight: .semibold))
                    .frame(width: 40, height: 40).launcherGlass(radius: 12)
            }
            .buttonStyle(.plain).accessibilityLabel("Instance settings")
        }
        .padding(14).launcherGlass(radius: 18).padding(.horizontal, 14).padding(.top, 8)
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { item in
                    Button {
                        category = item
                    } label: {
                        HStack(spacing: 6) {
                            Text(item.emoji)
                            Text(item.label)
                            Text("\(count(for: item))")
                                .font(.caption2.monospacedDigit()).opacity(0.75)
                        }
                        .font(.system(size: 12, weight: category == item ? .bold : .medium))
                        .foregroundStyle(category == item ? .white : LuxeColor.textSub)
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .launcherGlass(radius: 12, selected: category == item)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
        .padding(.vertical, 12)
    }

    private var worldPicker: some View {
        HStack {
            Label("World", systemImage: "globe.americas.fill")
                .font(.subheadline.weight(.semibold)).foregroundStyle(LuxeColor.textMain)
            Spacer()
            if worldNames.isEmpty {
                Text("No worlds yet").font(.caption).foregroundStyle(LuxeColor.textSub)
            } else {
                Picker("World", selection: $selectedWorld) {
                    ForEach(worldNames, id: \.self) { name in Text(name).tag(Optional(name)) }
                }
                .pickerStyle(.menu).tint(LuxeColor.primary)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .launcherGlass(radius: 14).padding(.horizontal, 14).padding(.bottom, 8)
        .onAppear { selectedWorld = selectedWorld ?? worldNames.first }
    }

    private var contentList: some View {
        ScrollView {
            LazyVStack(spacing: 9) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Installed \(category.label.lowercased())")
                            .font(.headline).foregroundStyle(LuxeColor.textMain)
                        Text("Changes apply to this instance only.")
                            .font(.caption).foregroundStyle(LuxeColor.textSub)
                    }
                    Spacer()
                    Button {
                        launcher.path.append(.instanceContentBrowser(instanceId, category))
                    } label: {
                        Label("Add more", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.bold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(LuxeColor.primary)
                    .accessibilityLabel("Add \(category.label.lowercased()) to \(meta?.name ?? "instance")")
                }
                .padding(.bottom, 4)

                if installed.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: emptyIcon)
                            .font(.system(size: 32)).foregroundStyle(LuxeColor.primary)
                        Text(emptyMessage).font(.subheadline.weight(.semibold)).foregroundStyle(LuxeColor.textMain)
                        Text(category == .datapack
                             ? "Choose a world to see its data packs, or create one first."
                             : "Browse compatible content and install it directly into this instance.")
                            .font(.caption).foregroundStyle(LuxeColor.textSub).multilineTextAlignment(.center)
                        Button("Browse \(category.label.lowercased())") {
                            launcher.path.append(.instanceContentBrowser(instanceId, category))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(LuxeColor.primary)
                        .disabled(category == .datapack && selectedWorld == nil)
                    }
                    .frame(maxWidth: .infinity).padding(24).launcherGlass(radius: 18)
                } else {
                    ForEach(installed) { resource in
                        installedRow(resource)
                    }
                }
            }
            .padding(.horizontal, 14).padding(.bottom, 24)
        }
    }

    private func installedRow(_ resource: InstalledResource) -> some View {
        HStack(spacing: 12) {
            Group {
                if let data = resource.iconData, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: categoryIcon).resizable().scaledToFit()
                        .padding(10).foregroundStyle(LuxeColor.primary)
                        .background(LuxeColor.primary.opacity(0.12))
                }
            }
            .frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 3) {
                Text(resource.name).font(.subheadline.weight(.semibold))
                    .foregroundStyle(resource.enabled ? LuxeColor.textMain : LuxeColor.textSub)
                    .lineLimit(1)
                Text(resource.detail).font(.caption2).foregroundStyle(LuxeColor.textSub).lineLimit(1)
            }
            Spacer(minLength: 2)
            if category == .mod {
                Button(resource.enabled ? "Off" : "On") { toggle(resource) }
                    .font(.caption.weight(.semibold)).foregroundStyle(LuxeColor.primary)
                    .buttonStyle(.plain)
            }
            Button(role: .destructive) { confirmDelete = resource } label: {
                Image(systemName: "trash").font(.caption.weight(.semibold))
                    .foregroundStyle(LuxeColor.textSub).padding(8)
            }
            .buttonStyle(.plain).accessibilityLabel("Delete \(resource.name)")
        }
        .padding(10).launcherGlass(radius: 14)
    }

    private var emptyIcon: String {
        switch category {
        case .mod: return "puzzlepiece.extension"
        case .shader: return "sparkles"
        case .resourcepack: return "paintpalette"
        case .datapack: return "shippingbox"
        case .world: return "globe.americas"
        case .modpack: return "shippingbox"
        }
    }

    private var categoryIcon: String { emptyIcon }
    private var emptyMessage: String {
        category == .datapack && selectedWorld == nil ? "Select a world to manage data packs" : "Nothing installed here yet"
    }

    private func count(for type: ContentType) -> Int {
        guard let meta else { return 0 }
        return files(for: type, in: meta).count
    }

    private func files(for type: ContentType, in meta: InstanceMeta) -> [URL] {
        let folder: URL
        if type == .datapack {
            guard let selectedWorld else { return [] }
            folder = meta.dir.appending(path: "saves").appending(path: selectedWorld).appending(path: "datapacks")
        } else {
            folder = meta.dir.appending(path: type.installFolder)
        }
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        if type == .world {
            return urls.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                && FileManager.default.fileExists(atPath: $0.appending(path: "level.dat").path) }
        }
        return urls.filter { !$0.lastPathComponent.hasPrefix(".") && !$0.hasDirectoryPath }
            .filter { url in
                switch type {
                case .mod: return url.lastPathComponent.hasSuffix(".jar") || url.lastPathComponent.hasSuffix(".disabled")
                case .shader, .resourcepack, .datapack: return [".zip", ".jar", ".mcpack"].contains { url.lastPathComponent.lowercased().hasSuffix($0) }
                case .world, .modpack: return false
                }
            }
    }

    private func reload() {
        meta = InstanceStore.shared.loadMeta(id: instanceId)
        guard let meta else { installed = []; return }
        if category == .datapack, selectedWorld == nil { selectedWorld = worldNames.first }
        installed = files(for: category, in: meta).map { url in
            let enabled = !url.lastPathComponent.hasSuffix(".disabled")
            let filename = url.lastPathComponent.replacingOccurrences(of: ".disabled", with: "")
            let metadata = category == .mod ? modMetadata(from: url) : nil
            return InstalledResource(url: url, name: metadata?.name ?? filename,
                                     detail: metadata?.id ?? filename, iconData: metadata?.icon,
                                     enabled: enabled)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func modMetadata(from url: URL) -> (name: String, id: String, icon: Data?)? {
        let archive = url.lastPathComponent.hasSuffix(".disabled")
            ? url.deletingLastPathComponent().appending(path: String(url.lastPathComponent.dropLast(".disabled".count))) : url
        guard let data = try? Zip.extract("fabric.mod.json", from: archive),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let id = json["id"] as? String ?? archive.deletingPathExtension().lastPathComponent
        let name = json["name"] as? String ?? id
        let iconPath: String?
        if let path = json["icon"] as? String { iconPath = path }
        else if let icons = json["icon"] as? [String: String] { iconPath = icons.keys.sorted().last.flatMap { icons[$0] } }
        else { iconPath = nil }
        let icon = iconPath.flatMap { try? Zip.extract($0, from: archive) }
        return (name, id, icon)
    }

    private func toggle(_ resource: InstalledResource) {
        let destination = resource.enabled
            ? resource.url.deletingLastPathComponent().appending(path: resource.url.lastPathComponent + ".disabled")
            : resource.url.deletingLastPathComponent().appending(path: String(resource.url.lastPathComponent.dropLast(".disabled".count)))
        try? FileManager.default.moveItem(at: resource.url, to: destination)
        reload()
    }
}

private struct InstalledResource: Identifiable {
    let url: URL
    let name: String
    let detail: String
    let iconData: Data?
    let enabled: Bool
    var id: String { url.path }
}
