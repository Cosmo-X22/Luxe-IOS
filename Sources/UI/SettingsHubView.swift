import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import UIKit

struct SettingsHubView: View {
    @Environment(LauncherModel.self) private var launcher
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Settings").font(.largeTitle.bold())
                Text("Make your play feel considered.").foregroundStyle(LuxeColor.textSub)
                settingsLink("General settings", detail: "Java, renderer, language and gameplay", icon: "slider.horizontal.3", route: .settings)
                settingsLink("App design", detail: "Accent color, icon and Liquid Glass", icon: "paintpalette", route: .designSettings)
                settingsLink("Skin & account", detail: "Minecraft skin and Microsoft account", icon: "person.crop.square", route: .accountSettings)
            }.frame(maxWidth: 850).frame(maxWidth: .infinity)
                .padding(Sizing.isTablet ? 32 : 18)
        }
    }
    private func settingsLink(_ title: LocalizedStringKey, detail: LocalizedStringKey, icon: String, route: Route) -> some View {
        Button { launcher.path.append(route) } label: {
            HStack(spacing: 16) {
                Image(systemName: icon).font(.title2).foregroundStyle(LuxeColor.primary).frame(width: 36)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline).foregroundStyle(LuxeColor.textMain)
                    Text(detail).font(.subheadline).foregroundStyle(LuxeColor.textSub)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(LuxeColor.textSub)
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).launcherGlass(radius: 18)
        }.buttonStyle(.plain)
    }
}

struct DesignSettingsView: View {
    @AppStorage("design.accent") private var accent = "gold"
    @AppStorage("design.glass") private var glass = true
    @State private var iconError: String?
    @State private var currentIcon = UIApplication.shared.alternateIconName ?? "AppIcon"
    @State private var photoError: String?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var importingPhoto = false
    @AppStorage("design.backgroundVersion") private var backgroundVersion = 0
    var body: some View {
        Form {
            Section("Accent color") {
                ColorPicker("Custom accent color", selection: Binding(
                    get: { LuxeColor.hex(LauncherAccent.rgb(from: accent) ?? LauncherAccent.defaultRGB) },
                    set: { color in
                        if let value = LauncherAccent.hex(from: UIColor(color)) { accent = value }
                    }
                ), supportsOpacity: false)
                Button("Reset accent color") { accent = "gold"}
            }.listRowBackground(LauncherFormRowBackground())
            Section("Background") {
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("Choose background photo", systemImage: "photo.on.rectangle")
                }
                .disabled(importingPhoto)
                Button("Remove background photo", role: .destructive) {
                    do {
                        try LauncherBackground.remove()
                        backgroundVersion &+= 1
                        selectedPhoto = nil
                        photoError = nil
                    } catch { photoError = error.localizedDescription }
                }
                .disabled(importingPhoto || !FileManager.default.fileExists(atPath: LauncherBackground.fileURL.path))
                if importingPhoto { ProgressView("Importing photo…") }
                if let photoError { Text(photoError).foregroundStyle(.red).font(.footnote) }
                Text("Your photo stays on this device and is darkened for readability.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.listRowBackground(LauncherFormRowBackground())
            Section("Liquid Glass") {
                Toggle("Use Liquid Glass", isOn: $glass)
                Text("Available on iOS 26 and later. Earlier versions use a translucent material instead.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.listRowBackground(LauncherFormRowBackground())
            Section("App icon") {
                iconChoice("Champagne Gold", name: nil, tint: Color(red: 0.82, green: 0.65, blue: 0.39))
                iconChoice("Sapphire", name: "AppIconSapphire", tint: Color(red: 0.24, green: 0.48, blue: 0.86))
                iconChoice("Amethyst", name: "AppIconAmethyst", tint: Color(red: 0.62, green: 0.40, blue: 0.78))
                if let iconError { Text(iconError).font(.footnote).foregroundStyle(.red) }
                Text("Choose the Luxe monogram finish used on your Home Screen.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.listRowBackground(LauncherFormRowBackground())
        }
        .scrollContentBackground(.hidden)
        .background { LauncherBackdrop() }
        .tint(LuxeColor.primary)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task(id: selectedPhoto) {
            guard let selectedPhoto else { return }
            importingPhoto = true
            defer { importingPhoto = false }
            do {
                guard let data = try await selectedPhoto.loadTransferable(type: Data.self) else {
                    throw LauncherBackground.BackgroundError.invalidImage
                }
                let jpeg = try await Task.detached(priority: .userInitiated) {
                    try LauncherBackground.prepare(imageData: data)
                }.value
                try Task.checkCancellation()
                try LauncherBackground.save(jpegData: jpeg)
                backgroundVersion &+= 1
                photoError = nil
                self.selectedPhoto = nil
            } catch is CancellationError {
                // A newer selection or dismissal superseded this import.
            } catch {
                photoError = error.localizedDescription
            }
        }
        .navigationTitle("App design")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func iconChoice(_ title: LocalizedStringKey, name: String?, tint: Color) -> some View {
        Button {
            UIApplication.shared.setAlternateIconName(name) { error in
                DispatchQueue.main.async {
                    if let error { iconError = error.localizedDescription }
                    else {
                        currentIcon = name ?? "AppIcon"
                        iconError = nil
                    }
                }
            }
        } label: {
            HStack(spacing: 12) {
                Circle().fill(tint).frame(width: 16, height: 16)
                Text(title)
                Spacer()
                if currentIcon == (name ?? "AppIcon") {
                    Image(systemName: "checkmark").fontWeight(.semibold)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: LuxeDesign.controlRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct AccountSkinSettingsView: View {
    @Environment(AuthStore.self) private var auth
    @State private var chooseSkin = false
    @State private var skinData: Data?
    @State private var fileName: String?
    @State private var model = "classic"
    @State private var uploading = false
    @State private var message: String?

    var body: some View {
        Form {
            Section("Microsoft account") {
                if let name = auth.username {
                    Label(name, systemImage: "person.crop.circle.fill")
                    Button("Sign out", role: .destructive) { auth.logout() }
                } else {
                    Button("Sign in with Microsoft") { Task { await auth.login() } }
                    Text("Sign in to change your Minecraft skin.").font(.footnote).foregroundStyle(.secondary)
                }
            }.listRowBackground(LauncherFormRowBackground())
            Section("Minecraft skin") {
                if let url = auth.session?.faceURL {
                    AsyncImage(url: url) { image in image.resizable().interpolation(.none).scaledToFit() } placeholder: { ProgressView() }
                        .frame(width: 72, height: 72).accessibilityLabel("Current skin")
                }
                Picker("Skin model", selection: $model) {
                    Text("Classic").tag("classic")
                    Text("Slim").tag("slim")
                }.pickerStyle(.segmented)
                Button("Choose PNG skin") { chooseSkin = true }.disabled(!auth.isLoggedIn || uploading)
                if let fileName { Text(fileName).font(.footnote).foregroundStyle(.secondary) }
                Button("Upload skin") { Task { await upload() } }
                    .disabled(skinData == nil || !auth.isLoggedIn || uploading)
                if uploading { ProgressView("Uploading…") }
                if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
                Text("Uploads your skin to your Minecraft account. The change may take time to appear.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.listRowBackground(LauncherFormRowBackground())
        }
        .scrollContentBackground(.hidden)
        .background { LauncherBackdrop() }
        .tint(LuxeColor.primary)
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationTitle("Skin & account")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $chooseSkin, allowedContentTypes: [.png]) { result in
            do {
                let url = try result.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                guard data.count <= 2_000_000, let image = UIImage(data: data),
                      image.cgImage?.width == 64, [32, 64].contains(image.cgImage?.height ?? 0),
                      data.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]) else {
                    throw SkinError.invalidImage
                }
                skinData = data; fileName = url.lastPathComponent; message = nil
            } catch { skinData = nil; fileName = nil; message = error.localizedDescription }
        }
    }
    private func upload() async {
        guard let token = auth.session?.accessToken, let data = skinData else { return }
        uploading = true
        defer { uploading = false }
        do {
            try await SkinUpload.upload(data: data, model: model, token: token)
            skinData = nil; fileName = nil
            message = String(localized: "Skin uploaded successfully.")
        } catch { message = error.localizedDescription }
    }
}

enum SkinError: LocalizedError {
    case invalidImage, uploadFailed(Int)
    var errorDescription: String? {
        switch self {
        case .invalidImage: return String(localized: "Choose a valid 64×64 or 64×32 PNG skin under 2 MB.")
        case .uploadFailed(let status): return String(localized: "Skin upload failed (HTTP \(status)). Check your account and try again.")
        }
    }
}

enum SkinUpload {
    static func upload(data: Data, model: String, token: String) async throws {
        let boundary = "Luxe-\(UUID().uuidString)"
        var body = Data()
        func append(_ value: String) { body.append(contentsOf: value.utf8) }
        append("--\(boundary)\r\nContent-Disposition: form-data; name=\"variant\"\r\n\r\n\(model)\r\n")
        append("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"skin.png\"\r\nContent-Type: image/png\r\n\r\n")
        body.append(data)
        append("\r\n--\(boundary)--\r\n")
        var request = URLRequest(url: URL(string: "https://api.minecraftservices.com/minecraft/profile/skins")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        let (_, response) = try await URLSession.shared.upload(for: request, from: body)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw SkinError.uploadFailed(status) }
    }
}
