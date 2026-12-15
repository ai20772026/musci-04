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
    @ObservedObject private var localTracks = Coda02LocalFavoritesStore.shared
    @ObservedObject private var localAlbums = Coda02LocalAlbumFavoritesStore.shared
    @ObservedObject private var aggregate = AggregateMode.shared
    @ObservedObject private var accounts = MusicAccountManager.shared
    @Environment(\.openDestination) private var openDestination
    @State private var showsEditor = false
    @State private var isExporting = false
    @State private var exportText = ""
    private var phoneLayout = PhonePageLayout()

    var body: some View {
        ScenePreservingScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.section) {
                profileCard
                accountCard
                libraryActions
                PlayerClearanceSpacer()
            }
            .padding(.horizontal, phoneLayout.contentInset)
            .pageHeaderTopPadding(0)
        }
        .appTabRootNavigationTitle("我的")
        .sheet(isPresented: $showsEditor) {
            Coda02LocalProfileEditor(name: $localName, signature: $localSignature,
                                     avatar: $localAvatar, avatarPhoto: $localAvatarPhoto)
        }
        // CUSTOM: coda02-port
        .fileExporter(isPresented: $isExporting,
                      document: Coda02FavoritesTextDocument(text: exportText),
                      contentType: .plainText,
                      defaultFilename: "合欢乐-本地收藏") { _ in }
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
            let signedIn = accounts.accounts
            if signedIn.isEmpty {
                Text("尚未登录音乐平台账号")
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(signedIn, id: \.id) { item in
                    Text(item.provider.name)
                        .font(Theme.Typography.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, Theme.Spacing.tight)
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
    #if os(iOS)
    @State private var selectedPhoto: PhotosPickerItem?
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
                    #endif
                }
                Section("名称") { TextField("本地账号", text: $name) }
                Section("个性签名") { TextField("添加个性签名", text: $signature, axis: .vertical).lineLimit(2...4) }
            }
            .navigationTitle("编辑本地账号")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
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