// CUSTOM: coda02-port
import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import PhotosUI
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct Coda02LocalAccountView: View {
    @AppStorage("localProfile.name") private var localName = "本地账号"
    @AppStorage("localProfile.signature") private var localSignature = ""
    @AppStorage("localProfile.avatar") private var localAvatar = "person.crop.circle.fill"
    @AppStorage("localProfile.avatarPhoto") private var localAvatarPhoto = Data()
    // CUSTOM: coda02-port
    @AppStorage("localProfile.pageArtworkData") private var localPageArtworkData = Data()
    @AppStorage("localProfile.pageArtworkEnabled") private var isLocalPageArtworkEnabled = false
    @AppStorage("localProfile.pageArtworkAccentHex") private var localPageArtworkAccentHex = ""
    @AppStorage(Theme.pageBackgroundEnabledKey) private var pageBackgroundEnabled = false
    @AppStorage(Theme.pageBackgroundColorHexKey) private var pageBackgroundColorHex = "EC4949"
    @ObservedObject private var localTracks = Coda02LocalFavoritesStore.shared
    @ObservedObject private var localAlbums = Coda02LocalAlbumFavoritesStore.shared
    @ObservedObject private var aggregate = AggregateMode.shared
    @ObservedObject private var accounts = MusicAccountManager.shared
    @Environment(\.openDestination) private var openDestination
    @State private var showsEditor = false
    @State private var isExporting = false
    @State private var exportText = ""
    @StateObject private var lxmcFilePicker = FilePicker()
    @State private var isImportingLXMC = false
    @State private var pageArtworkTopInset: CGFloat?
    private var phoneLayout = PhonePageLayout()

    private var signedInProviders: [MusicProvider] {
        let providers = Set(accounts.accounts.map(\.provider))
        return AppPlatformRegistry.musicProviders(intersecting: Array(providers))
    }

    private var signedInAccounts: [MusicAccount] {
        signedInProviders.compactMap { provider in
            let candidates = accounts.accounts.filter { $0.provider == provider }
            return candidates.first(where: { aggregate.isUsing($0) }) ?? candidates.first
        }
    }

    var body: some View {
        let pageArtwork = isLocalPageArtworkEnabled ? localPageArtwork : nil
        GeometryReader { geometry in
            let contentTop = geometry.frame(in: .global).minY
            let artworkTopInset = pageArtworkTopInset ?? max(0, contentTop)
            let artworkHeight = pageArtwork.map { geometry.size.width / $0.aspectRatio } ?? 0
            ScenePreservingScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.section) {
                    if let pageArtwork {
                        localPageArtworkHeader(image: pageArtwork.image, height: artworkHeight + artworkTopInset)
                            .padding(.horizontal, -phoneLayout.contentInset)
                            .offset(y: -artworkTopInset)
                            .padding(.bottom, -artworkTopInset)
                    }
                    profileCard
                    accountCard
                    libraryActions
                    PlayerClearanceSpacer()
                }
                .padding(.horizontal, phoneLayout.contentInset)
                .pageHeaderTopPadding(0)
            }
            .onAppear {
                pageArtworkTopInset = max(0, geometry.frame(in: .global).minY)
                migratePageArtworkTheme()
            }
            .onChange(of: geometry.size) { _ in
                pageArtworkTopInset = max(0, geometry.frame(in: .global).minY)
            }
        }
        .appTabRootNavigationTitle("我的")
        // CUSTOM: coda02-port
        .coda02PageBackgroundStyle()
        .sheet(isPresented: $showsEditor) {
            Coda02LocalProfileEditor(name: $localName, signature: $localSignature,
                                     avatar: $localAvatar, avatarPhoto: $localAvatarPhoto,
                                     pageArtworkData: $localPageArtworkData,
                                     pageArtworkEnabled: $isLocalPageArtworkEnabled,
                                     pageArtworkAccentHex: $localPageArtworkAccentHex,
                                     pageBackgroundEnabled: $pageBackgroundEnabled,
                                     pageBackgroundColorHex: $pageBackgroundColorHex)
        }
        .filePickerHost(lxmcFilePicker)
        // CUSTOM: coda02-port
        .fileExporter(isPresented: $isExporting,
                      document: Coda02FavoritesTextDocument(text: exportText),
                      contentType: .plainText,
                      defaultFilename: "合欢乐-本地收藏") { _ in }
    }

    // CUSTOM: coda02-port
    private func localPageArtworkHeader(image: Image, height: CGFloat) -> some View {
        GeometryReader { geometry in
            image.resizable().scaledToFill()
                .frame(width: geometry.size.width, height: height)
                .clipped()
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 0.72),
                            .init(color: .clear, location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var localPageArtwork: (image: Image, aspectRatio: CGFloat)? {
        guard let image = PlatformImage(data: localPageArtworkData),
              image.size.width > 0, image.size.height > 0 else { return nil }
        return (Image(platformImage: image), image.size.width / image.size.height)
    }

    @MainActor
    private func migratePageArtworkTheme() {
        guard !localPageArtworkData.isEmpty,
              UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?[Theme.pageBackgroundEnabledKey] == nil else {
            return
        }
        if let image = PlatformImage(data: localPageArtworkData) {
            localPageArtworkAccentHex = ArtworkPalette.extract(from: image,
                                                               cacheKey: "local-profile-page-migration").accentHex
            pageBackgroundColorHex = localPageArtworkAccentHex
        }
        pageBackgroundEnabled = true
    }

    private var profileCard: some View {
        Button { showsEditor = true } label: {
            HStack(spacing: Theme.Spacing.component) {
                Coda02LocalProfileAvatar(data: localAvatarPhoto, symbol: localAvatar, size: 64)
                VStack(alignment: .leading, spacing: Theme.Spacing.tight) {
                    Text(localName.isEmpty ? "本地账号" : localName)
                        .font(Theme.Typography.detailTitle)
                    Text(localSignature.isEmpty ? "添加个性签名" : localSignature)
                        .font(Theme.Typography.secondary)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(Theme.Spacing.component)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
    }

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.control) {
            HStack {
                Text("已登录的平台").font(Theme.Typography.sectionTitle)
                Spacer()
                Button("管理") { openDestination(.sidebar(.account)) }
                    .font(Theme.Typography.secondary)
            }
            if signedInAccounts.isEmpty {
                Text("尚未登录音乐平台账号")
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(signedInAccounts, id: \.id) { item in
                    SwitcherCard(identity: AccountCardIdentity(item), isOn: aggregate.isUsing(item))
                }
            }
        }
        .padding(Theme.Spacing.component)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
    }

    private var libraryActions: some View {
        VStack(spacing: 0) {
            actionRow("本地收藏", icon: "bookmark", destination: .coda02LocalFavorites)
            Divider().padding(.leading, 48)
            actionRow("本地收藏专辑", icon: "square.stack", destination: .coda02LocalAlbumFavorites)
            Divider().padding(.leading, 48)
            actionRow("下载", icon: "arrow.down.circle", destination: .downloaded)
            Divider().padding(.leading, 48)
            actionRow("最近播放", icon: "clock", destination: .recents)
            Divider().padding(.leading, 48)
            // CUSTOM: coda02-port
            Button { beginLXMCImport() } label: {
                Label("导入洛雪歌单到本地收藏", systemImage: "square.and.arrow.down")
                    .font(Theme.Typography.body)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(isImportingLXMC)
            Divider().padding(.leading, 48)
            // CUSTOM: coda02-port
            Button {
                let songs = localTracks.tracks.map { "\($0.name)\t\($0.artistNames)" }
                let albums = localAlbums.albums.map { "\($0.name)\t\($0.artistName)" }
                exportText = (["本地收藏歌曲", "歌名\t作者"] + songs + ["", "本地收藏专辑", "专辑\t作者"] + albums)
                    .joined(separator: "\n")
                isExporting = true
            } label: {
                Label("导出本地收藏", systemImage: "square.and.arrow.up")
                    .font(Theme.Typography.body)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(localTracks.tracks.isEmpty && localAlbums.albums.isEmpty)
            Divider().padding(.leading, 48)
            actionRow("设置", icon: "gearshape", destination: .sidebar(.settings))
        }

        .padding(.horizontal, Theme.Spacing.component)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
    }

    // CUSTOM: coda02-port
    private func beginLXMCImport() {
        guard !isImportingLXMC else { return }
        lxmcFilePicker.present([.lxmc, .json, .data], asCopy: true) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task { await importLXMC(from: url) }
            case .failure(let error):
                if (error as? CocoaError)?.code != .userCancelled {
                    ToastCenter.shared.show("打开文件失败：\(error.localizedDescription)")
                }
            }
        }
    }

    @MainActor
    private func importLXMC(from url: URL) async {
        guard !isImportingLXMC else { return }
        isImportingLXMC = true
        defer { isImportingLXMC = false }
        let hasSecurityScope = url.startAccessingSecurityScopedResource()
        defer { if hasSecurityScope { url.stopAccessingSecurityScopedResource() } }
        do {
            let contents = try LXMCPlaylistArchive.decodeContents(fileAt: url)
            ToastCenter.shared.show("正在导入 \(contents.tracks.count) 首歌曲到本地收藏")
            let summary = try LXMCPlaylistImporter.addToLocalFavorites(
                contents.tracks, store: localTracks
            ) { completed, total in
                if completed == total || completed.isMultiple(of: 10) {
                    ToastCenter.shared.show("正在导入歌曲：\(completed)/\(total)")
                }
            }
            ToastCenter.shared.show(
                "导入完成：\(summary.imported) 首已加入本地收藏，\(summary.localOnly) 首未匹配音源但已保留信息，\(summary.skippedIncomplete) 首信息不完整已跳过"
            )
        } catch {
            ToastCenter.shared.show("导入失败：\(error.localizedDescription)")
        }
    }

    private func actionRow(_ title: LocalizedStringKey, icon: String, destination: Destination) -> some View {
        NavigationLink(value: destination) {
            Label(title, systemImage: icon)
                .font(Theme.Typography.body)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        }
        .buttonStyle(.plain)
    }
}

// CUSTOM: coda02-port
private struct Coda02FavoritesTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    let text: String

    init(text: String) { self.text = text }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let value = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        text = value
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private struct Coda02LocalProfileEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var name: String
    @Binding var signature: String
    @Binding var avatar: String
    @Binding var avatarPhoto: Data
    // CUSTOM: coda02-port
    @Binding var pageArtworkData: Data
    @Binding var pageArtworkEnabled: Bool
    @Binding var pageArtworkAccentHex: String
    @Binding var pageBackgroundEnabled: Bool
    @Binding var pageBackgroundColorHex: String
    #if os(iOS)
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var selectedPageArtwork: PhotosPickerItem?
    #endif
    private let avatars = ["person.crop.circle.fill", "person.fill", "face.smiling.fill", "music.note", "headphones", "sparkles", "cat.fill"]

    var body: some View {
        NavigationStack {
            Form {
                Section("头像") {
                    Coda02LocalProfileAvatar(data: avatarPhoto, symbol: avatar, size: 72)
                        .frame(maxWidth: .infinity)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 56))], spacing: 16) {
                        ForEach(avatars, id: \.self) { symbol in
                            Button { avatar = symbol; avatarPhoto = Data() } label: {
                                Image(systemName: symbol)
                                    .font(.system(size: 27))
                                    .foregroundStyle(avatarPhoto.isEmpty && avatar == symbol ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
                                    .frame(width: 52, height: 52)
                            }
                        }
                    }
                    #if os(iOS)
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label("从相册选择照片", systemImage: "photo")
                    }
                    .onChange(of: selectedPhoto) { item in
                        guard let item else { return }
                        Task {
                            if let data = try? await item.loadTransferable(type: Data.self),
                               let image = UIImage(data: data) {
                                let thumbnail: UIImage? = await withCheckedContinuation { continuation in
                                    image.prepareThumbnail(of: CGSize(width: 512, height: 512)) {
                                        continuation.resume(returning: $0)
                                    }
                                }
                                guard let thumbnail else { return }
                                avatarPhoto = thumbnail.pngData() ?? data
                            }
                        }
                    }
                    if !avatarPhoto.isEmpty {
                        Button("移除照片", role: .destructive) { avatarPhoto = Data() }
                    }
                    #endif
                }
                Section("名称") { TextField("本地账号", text: $name) }
                Section("个性签名") { TextField("添加个性签名", text: $signature, axis: .vertical).lineLimit(2...4) }
                // CUSTOM: coda02-port
                #if os(iOS)
                Section("页面照片") {
                    Toggle("显示页面照片背景", isOn: $pageArtworkEnabled)
                        .disabled(pageArtworkData.isEmpty)
                        .onChange(of: pageArtworkEnabled) { enabled in
                            guard enabled, !pageArtworkData.isEmpty else { return }
                            if !pageArtworkAccentHex.isEmpty {
                                pageBackgroundColorHex = pageArtworkAccentHex
                            }
                            pageBackgroundEnabled = true
                        }
                    PhotosPicker(selection: $selectedPageArtwork, matching: .images) {
                        Label(pageArtworkData.isEmpty ? "选择页面照片" : "更换页面照片", systemImage: "photo")
                    }
                    .onChange(of: selectedPageArtwork) { item in
                        guard let item else { return }
                        Task { await importPageArtwork(item) }
                    }
                    if !pageArtworkData.isEmpty {
                        Button("移除页面照片", systemImage: "trash", role: .destructive) {
                            pageArtworkEnabled = false
                            pageArtworkData = Data()
                            pageArtworkAccentHex = ""
                            pageBackgroundEnabled = false
                            pageBackgroundColorHex = "EC4949"
                        }
                    }
                }
                #endif
            }
            .navigationTitle("编辑本地账号")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }

        // CUSTOM: coda02-port
        #if os(iOS)
        @MainActor
        private func importPageArtwork(_ item: PhotosPickerItem) async {
            do {
                guard let data = try await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data),
                      let optimizedData = Self.optimizedPageArtworkData(image) else {
                    ToastCenter.shared.show("无法读取所选页面照片")
                    return
                }
                let palette = ArtworkPalette.extract(from: image, cacheKey: "local-profile-page-\(UUID().uuidString)")
                pageArtworkData = optimizedData
                pageArtworkAccentHex = palette.accentHex
                pageBackgroundColorHex = palette.accentHex
                pageArtworkEnabled = true
                pageBackgroundEnabled = true
                selectedPageArtwork = nil
            } catch {
                ToastCenter.shared.show("导入页面照片失败：\(error.localizedDescription)")
            }
        }

        private static func optimizedPageArtworkData(_ image: UIImage) -> Data? {
            let maximumSide: CGFloat = 1800
            guard image.size.width > 0, image.size.height > 0 else { return nil }
            let scale = min(1, maximumSide / max(image.size.width, image.size.height))
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(size: size, format: format)
            return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
                .jpegData(compressionQuality: 0.88)
        }
        #endif
}

private struct Coda02LocalProfileAvatar: View {
    let data: Data
    let symbol: String
    let size: CGFloat
    var body: some View {
        Group {
            #if os(iOS)
            if let image = UIImage(data: data) { Image(uiImage: image).resizable().scaledToFill() }
            else { Image(systemName: symbol).font(.system(size: size * 0.48)).foregroundStyle(Theme.accent) }
            #else
            if let image = NSImage(data: data) { Image(nsImage: image).resizable().scaledToFill() }
            else { Image(systemName: symbol).font(.system(size: size * 0.48)).foregroundStyle(Theme.accent) }
            #endif
        }
        .frame(width: size, height: size)
        .background(Theme.accent.opacity(0.10), in: Circle())
        .clipShape(Circle())
    }
}