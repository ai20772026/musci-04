import SwiftUI

// The same library page is used by phone tabs and compact windows.

struct LibraryView: View {
    // CUSTOM: coda02-port
    @AppStorage(Theme.pageBackgroundEnabledKey) private var pageBackgroundEnabled = false
    @AppStorage(Theme.pageBackgroundColorHexKey) private var pageBackgroundColorHex = "EC4949"
    @Binding var showLogin: Bool
    @Environment(\.openDestination) private var openDestination
    @EnvironmentObject private var account: AccountStore
    @ObservedObject private var aggregate = AggregateMode.shared
    @State private var showSettings = false
    // CUSTOM: coda02-port
    @State private var focusedLandscapeAlbumID: String?
    @Environment(\.phoneLandscapeChrome) private var phoneLandscapeChrome

    var phoneLayout = PhonePageLayout()
    private var isPhone: Bool { phoneLayout.isEnabled }
    // CUSTOM: coda02-port
    private var isIPad: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad
        #else
        false
        #endif
    }
    private var landscapeBackgroundPalette: [Color] {
        pageBackgroundEnabled
            ? ArtworkPalette.flowingColors(fromHex: pageBackgroundColorHex)
            : account.provider.palette
    }

    var body: some View {
        GeometryReader { geometry in
            let showsLandscapeCarousel = phoneLandscapeChrome
                || (isIPad && geometry.size.width > geometry.size.height)
            Group {
                if showsLandscapeCarousel {
                    Coda02LibraryLandscapeView(selection: $focusedLandscapeAlbumID)
                        .transition(.opacity)
                } else {
                    libraryPage(forcePlatformShelves: isPhone && geometry.size.height >= geometry.size.width)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.32), value: showsLandscapeCarousel)
            .background {
                if showsLandscapeCarousel {
                    GeometryReader { backgroundGeometry in
                        FlowingPaletteArtwork(
                            palette: landscapeBackgroundPalette,
                            paletteKey: pageBackgroundEnabled
                                ? "profile-\(pageBackgroundColorHex)"
                                : account.provider.flowingPaletteKey,
                            variant: 1,
                            size: backgroundGeometry.size,
                            isPageBackground: true
                        )
                        .opacity(pageBackgroundEnabled ? 0.78 : 0.36)
                    }
                }
            }
        }
        .textCase(nil)
        // CUSTOM: coda02-port
        .coda02PageBackgroundStyle()
        .appTabRootNavigationTitle(String(localized: "音乐库"))
        .panelRefresh(key: "ios-library:\(account.sessionRevision):\(account.libraryRevision):\(SidebarResources.playbackRevision)") { force in
            async let saved: Void = AggregateCollections.shared.refresh(force: force)
            await refresh(force: force)
            await saved
        }
        .toolbar {
            if isPhone {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("设置")
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsView()
                    .navigationTitle("设置")
                    .navigationDestination(for: Destination.self) { destination in
                        // Settings only links to its own pages; the rest goes through openDestination below.
                        if case .settings(let page) = destination { SettingsPageView(page: page) }
                    }
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完成") {
                                showSettings = false
                            }
                        }
                    }
            }
            .modifier(SettingsDestinationRouting { destination in
                showSettings = false
                openDestination(destination)
            })
        }
    }

    private func refresh(force: Bool) async {
        if account.provider.supports(.profileStatistics), account.authenticatedAccountID != nil {
            if isPhone { await account.refreshSublists(force: force) }
            return
        }
        await account.refreshLibrary(force: force)
        if account.provider.supports(.collectionArtists) { await account.refreshSublists(force: force) }
    }

    private func libraryPage(forcePlatformShelves: Bool) -> some View {
        let entries = LibraryAccountEntry.enabled
        return         ProfileDetailPage(artworkBackdropURL: isPhone ? nil : entries.first?.avatarURL,
                         usesArtworkBackdrop: !isPhone,
                         pageBackgroundColor: pageBackgroundEnabled
                            ? Theme.color(fromHex: pageBackgroundColorHex) ?? Theme.accent
                            : nil) {
            // Its own stack, so the title can lift it on phone/compact; same spacing as the page's.
            VStack(alignment: .leading, spacing: Theme.Spacing.section) {
                // The section spacing, then the account header's top padding.
                AppTabRootTitleHeader(pageGapBelow: Theme.Spacing.section + Theme.Spacing.component)
                accountHeader
                    .padding(.horizontal, phoneLayout.contentInset)
                    .padding(.top, Theme.Spacing.component)
                if !aggregate.providers.isEmpty {
                    AggregateLibrarySections(forcePlatformShelves: forcePlatformShelves)
                }
                PlayerClearanceSpacer()
            }
            .pageHeaderTopPadding(phoneLayout.contentInset)
            .appTabRootTitleLift(pageTopPadding: phoneLayout.contentInset)
        }
    }

    private var accountHeader: some View {
        Coda02LibraryAccountHeader(
            entries: LibraryAccountEntry.enabled,
            loginProvider: account.provider,
            hasCloud: aggregate.hasCloud,
            onLogin: { showLogin = true },
            onCloud: { openPhoneShortcut(.cloud) },
            onRecents: { openPhoneShortcut(.recents, requiresLogin: false) },
            onDownloads: { openPhoneShortcut(.downloaded, requiresLogin: false) },
            showsRecents: false,
            showsDownloads: false,
            extras: profileExtras
        )
    }

    private func openPhoneShortcut(_ destination: Destination, requiresLogin: Bool = true) {
        if requiresLogin && !account.hasAuthCookie {
            showLogin = true
        } else {
            openDestination(destination)
        }
    }

    private var profileExtras: [LibraryShortcut] {
        var extras: [LibraryShortcut] = []
        if let bilibili = MusicProvider(rawValue: "bilibili"), bilibili.isAvailable {
            extras.append(LibraryShortcut(title: bilibili.name, icon: "play.rectangle") {
                openDestination(.bilibili)
            })
        }
        extras.append(LibraryShortcut(title: String(localized: "账号管理"), icon: "person.2") {
            openDestination(.sidebar(.account))
        })
        if !aggregate.providers.isEmpty {
            extras.append(LibraryShortcut(title: String(localized: "我的收藏"), icon: "star") {
                openPhoneShortcut(.collections, requiresLogin: false)
            })
        }
        if account.provider.supports(.playRanking), isPhone {
            extras.append(LibraryShortcut(title: String(localized: "播放排行"), icon: "chart.bar") {
                openPhoneShortcut(.playRanking)
            })
        }
        extras.append(LibraryShortcut(title: String(localized: "听歌报告"), icon: "chart.pie") {
            openPhoneShortcut(.listeningReport, requiresLogin: false)
        })
        return extras
    }
}

/// Hands the settings sheet a navigation action that stays equal across body
/// passes. The router is held here, not as `LibraryView`'s own `@State`:
/// `LibraryView` is a tab root rebuilt on every window body pass, and a fresh
/// reference-typed initial value made each copy differ from the last. The
/// iOS 26 TabView then reconfigured itself on every pass, swapping in a new,
/// still empty mini player accessory, so opening the player found no zoom
/// source and grew it out of the middle of the screen.
private struct SettingsDestinationRouting: ViewModifier {
    let handler: (Destination) -> Void
    @State private var router = DestinationRouter()

    func body(content: Content) -> some View {
        content.environment(\.openDestination, router.action(handler))
    }
}
