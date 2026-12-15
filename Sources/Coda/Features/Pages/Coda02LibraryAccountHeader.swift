// CUSTOM: coda02-port
import SwiftUI

struct Coda02LibraryAccountHeader: View {
    let entries: [LibraryAccountEntry]
    let loginProvider: MusicProvider
    let hasCloud: Bool
    let onLogin: () -> Void
    let onCloud: () -> Void
    let onRecents: () -> Void
    let onDownloads: () -> Void
    var showsRecents = true
    var showsDownloads = true
    let extras: [LibraryShortcut]

    @State private var selection: MusicProvider?

    static var height: CGFloat { 100 }
    private var current: LibraryAccountEntry? {
        entries.first { $0.provider == selection } ?? entries.first
    }

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.component) {
            Coda02LibraryAvatarFlow(entries: entries, current: current?.provider,
                                    side: Self.height) { selection = $0 }
            VStack(alignment: .leading, spacing: 0) {
                platformLine
                Spacer(minLength: 2)
                nameLine
                Spacer(minLength: 2)
                shortcuts
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .frame(height: Self.height)
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: current?.provider)
    }

    private var platformLine: some View {
        let provider = current?.provider ?? loginProvider
        return HStack {
            Text(provider.name)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
        }
        .frame(height: 16)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var nameLine: some View {
        if let current {
            Text(current.nickname)
                .font(.system(size: 22, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .truncationMode(.tail)
                .id(current.provider)
                .transition(.opacity)
        } else {
            Button(action: onLogin) {
                Text("登录\(loginProvider.name)")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .buttonStyle(.plain)
        }
    }

    private var shortcuts: some View {
        HStack(spacing: 0) {
            Button(action: onCloud) { Coda02LibraryShortcutCircle(icon: "icloud") }
                .buttonStyle(.pressable)
                .disabled(!hasCloud)
                .opacity(hasCloud ? 1 : 0.4)
                .accessibilityLabel("云盘")
            if showsRecents {
                Spacer(minLength: 8)
                Button(action: onRecents) { Coda02LibraryShortcutCircle(icon: "clock") }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("最近")
            }
            if showsDownloads {
                Spacer(minLength: 8)
                Button(action: onDownloads) { Coda02LibraryShortcutCircle(icon: "arrow.down") }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("下载")
            }
            Spacer(minLength: 8)
            Menu {
                ForEach(extras) { item in
                    Button(item.title, systemImage: item.icon, action: item.action)
                }
            } label: {
                Coda02LibraryShortcutCircle(icon: "ellipsis", interactive: true)
            }
            #if os(macOS)
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .fixedSize()
            #endif
            .accessibilityLabel("更多操作")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }
}

private struct Coda02LibraryShortcutCircle: View {
    let icon: String
    var interactive = false
    private let side: CGFloat = 48

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 20, weight: .semibold))
            .frame(width: side, height: side)
            #if os(macOS)
            .compatGlass(in: Circle())
            .contentShape(Rectangle())
            #else
            .compatGlass(interactive: interactive, in: Circle())
            .contentShape(Circle())
            #endif
    }
}

private struct Coda02LibraryAvatarFlow: View {
    let entries: [LibraryAccountEntry]
    let current: MusicProvider?
    let side: CGFloat
    let select: (MusicProvider) -> Void

    private let step: CGFloat = 14
    private let maxBehind = 2
    private var index: Int { entries.firstIndex { $0.provider == current } ?? 0 }

    var body: some View {
        let behind = min(entries.count - 1, maxBehind)
        ZStack(alignment: .leading) {
            if entries.isEmpty {
                placeholder.frame(width: side, height: side).clipShape(Circle())
            }
            ForEach(Array(entries.enumerated()), id: \.element.id) { offset, entry in
                let depth = (offset - index + entries.count) % entries.count
                if depth <= behind {
                    avatar(entry)
                        .frame(width: side, height: side)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(.background, lineWidth: depth == 0 ? 0 : 2))
                        .scaleEffect(1 - CGFloat(depth) * 0.12, anchor: .trailing)
                        .offset(x: CGFloat(depth) * step)
                        .opacity(depth == 0 ? 1 : 0.75 - Double(depth) * 0.15)
                        .zIndex(Double(entries.count - depth))
                }
            }
        }
        .frame(width: side + CGFloat(max(behind, 0)) * step, height: side, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture { advance(by: 1) }
        .gesture(
            DragGesture(minimumDistance: 12)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    advance(by: value.translation.width < 0 ? 1 : -1)
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entries.isEmpty ? String(localized: "未登录") : entries[index].nickname)
        .accessibilityValue(entries.isEmpty ? "" : entries[index].provider.name)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: advance(by: 1)
            case .decrement: advance(by: -1)
            @unknown default: break
            }
        }
    }

    private func advance(by delta: Int) {
        guard !entries.isEmpty else { return }
        let next = (index + delta + entries.count) % entries.count
        select(entries[next].provider)
    }

    private var placeholder: some View {
        Circle()
            .fill(.primary.opacity(0.08))
            .overlay(Image(systemName: "person.fill").foregroundStyle(.secondary))
    }

    private func avatar(_ entry: LibraryAccountEntry) -> some View {
        CachedAsyncImage(url: entry.avatarURL.flatMap(URL.init(string:))) {
            Circle().fill(.primary.opacity(0.08))
                .overlay(Image(systemName: "person.fill").foregroundStyle(.secondary))
        }
    }
}
