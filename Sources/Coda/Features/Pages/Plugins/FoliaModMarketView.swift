// CUSTOM: folia-mod-port
import SwiftUI
import UniformTypeIdentifiers

struct FoliaModMarketView: View {
    @ObservedObject private var market = FoliaModMarketStore.shared
    @ObservedObject private var manager = FoliaModManager.shared
    @StateObject private var filePicker = FilePicker()
    @State private var errorMessage: String?
    @State private var searchText = ""
    @State private var category: FoliaModMarketCategory = .all

    private var filteredEntries: [FoliaModCatalogEntry] {
        market.search(searchText, category: category)
    }

    var body: some View {
        Form {
            Section("已安装") {
                if manager.mods.isEmpty {
                    Text("尚未安装 Folia 模组")
                        .foregroundStyle(.secondary)
                }
                ForEach(manager.mods) { mod in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mod.manifest.name.localized)
                            Text("\(mod.manifest.id) · \(mod.manifest.version)")
                                .font(Theme.Typography.caption)
                                .foregroundStyle(.secondary)
                            let providers = FoliaModSourceAdapter.providers(in: mod.manifest).map(\.name)
                            if !providers.isEmpty {
                                Text("音源适配：\(providers.joined(separator: "、"))")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if FoliaModSourceAdapter.supportsSearch(in: mod.manifest) {
                                Label("支持搜索", systemImage: "magnifyingglass")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { mod.isEnabled },
                            set: { enabled in
                                do { try manager.setEnabled(mod.id, enabled: enabled) }
                                catch { errorMessage = error.localizedDescription }
                            }
                        ))
                        .labelsHidden()
                        Button(role: .destructive) {
                            do { try manager.remove(mod.id) }
                            catch { errorMessage = error.localizedDescription }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }

            Section("Folia 模组市场") {
                TextField("搜索模组、音源或权限", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Theme.Spacing.small) {
                        ForEach(FoliaModMarketCategory.allCases) { item in
                            Button {
                                category = item
                            } label: {
                                Text(item.title)
                                    .font(Theme.Typography.caption.weight(category == item ? .semibold : .medium))
                                    .foregroundStyle(category == item ? Theme.accent : Color.primary)
                                    .padding(.horizontal, Theme.Spacing.component)
                                    .padding(.vertical, Theme.Spacing.small)
                                    .background(category == item ? Theme.accent.opacity(0.15) : Color.primary.opacity(0.055),
                                                in: Capsule())
                                    .overlay(Capsule().strokeBorder(
                                        category == item ? Theme.accent.opacity(0.55) : Color.primary.opacity(0.08),
                                        lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(category == item ? .isSelected : [])
                        }
                    }
                }
                if market.isLoading, market.catalog == nil {
                    ProgressView("正在加载模组市场…")
                        .frame(maxWidth: .infinity)
                }
                if let error = market.errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                if let catalog = market.catalog {
                    if filteredEntries.isEmpty {
                        EmptyStateView(icon: "magnifyingglass", title: "没有找到匹配模组")
                            .frame(minHeight: 160)
                    }
                    ForEach(filteredEntries) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.name ?? entry.id)
                                Text("\(entry.version ?? "") · \(entry.author ?? "")")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(.secondary)
                                if let description = entry.description, !description.isEmpty {
                                    Text(description)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                if entry.kind == "source" {
                                    Label("音源模组", systemImage: "waveform")
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                            Spacer()
                            if market.installingIDs.contains(entry.id) {
                                ProgressView()
                            } else {
                                Button(manager.mods.contains(where: { $0.id == entry.id }) ? "更新" : "安装") {
                                    Task {
                                        do { try await market.install(entry) }
                                        catch { errorMessage = error.localizedDescription }
                                    }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
                Button {
                    filePicker.present([.zip, .item], asCopy: true, allowsMultipleSelection: false) { result in
                        switch result {
                        case .success(let urls):
                            guard let url = urls.first,
                                  let data = try? Data(contentsOf: url) else {
                                errorMessage = "无法读取模组压缩包"
                                return
                            }
                            do {
                                _ = try manager.install(data: data, origin: "file:\(url.lastPathComponent)")
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        case .failure(let error):
                            errorMessage = error.localizedDescription
                        }
                    }
                } label: {
                    Label("从 ZIP 安装", systemImage: "archivebox")
                }
                Button {
                    Task { await market.load(force: true) }
                } label: {
                    Label("刷新市场", systemImage: "arrow.clockwise")
                }
            }
        }
        .pageFormStyle()
        .navigationTitle("Folia 模组")
        .filePickerHost(filePicker)
        .task { await market.load() }
        .alert("模组操作失败", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }
}
