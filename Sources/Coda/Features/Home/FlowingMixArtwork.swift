import Combine
import QuartzCore
import SwiftUI

/// Whether a tab's page is on screen. Passed down as one constant reference that
/// the artwork observes itself: as a plain environment value, every page switch
/// changed the environment of two whole tabs and re-checked all their nodes.
@MainActor
final class TabVisibility {
    let isVisible = CurrentValueSubject<Bool, Never>(true)

    func set(_ visible: Bool) {
        if isVisible.value != visible { isVisible.send(visible) }
    }
}

private struct TabVisibilityKey: EnvironmentKey {
    static let defaultValue: TabVisibility? = nil
}

extension EnvironmentValues {
    /// Nil outside the tab pages, where content counts as visible.
    var tabVisibility: TabVisibility? {
        get { self[TabVisibilityKey.self] }
        set { self[TabVisibilityKey.self] = newValue }
    }
}

/// Soft flowing color, in the platform's tones.
///
/// The color clouds are blurred once into tiny bitmaps that every card of the
/// platform shares. Core Animation then only moves them, at a reduced frame rate
/// and in the render server: no timer, no per-frame blur, nothing for SwiftUI to
/// lay out. Without motion the clouds rest where the design places them.
struct FlowingMixArtwork: View {
    let provider: MusicProvider
    let variant: Int
    /// Smaller cards keep the featured card's proportions.
    var size = CGSize(width: FeaturedCard.width, height: FeaturedCard.height)
    /// Rounds the artwork itself, so no SwiftUI clip has to enclose the clouds'
    /// UIKit view: that clip is a masked offscreen pass on every frame.
    var cornerRadius: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tabVisibility) private var tabVisibility

    /// Qishui's clouds rest where the design places them.
    private var flows: Bool { provider != .qishui }

    var body: some View {
        FlowingPaletteArtwork(
            palette: provider.palette,
            paletteKey: provider.flowingPaletteKey,
            variant: variant,
            size: size,
            cornerRadius: cornerRadius,
            reduceMotionOverride: reduceMotion || !flows,
            tabVisibilityOverride: tabVisibility
        )
    }
}

struct FlowingPaletteArtwork: View {
    let palette: [Color]
    let paletteKey: String
    let variant: Int
    var size = CGSize(width: FeaturedCard.width, height: FeaturedCard.height)
    var showsBaseGradient = true
    var isPageBackground = false
    var cornerRadius: CGFloat = 0
    var reduceMotionOverride: Bool?
    var tabVisibilityOverride: TabVisibility?
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.tabVisibility) private var environmentTabVisibility

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            if isPageBackground {
                LinearGradient(colors: [palette[0], palette[1], palette[3], palette[2]],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            } else if showsBaseGradient {
                LinearGradient(colors: [palette[1], palette[3]], startPoint: .top, endPoint: .bottom)
                    .clipShape(shape)
            } else {
                palette[1].clipShape(shape)
            }
            MixClouds(palette: palette, paletteKey: paletteKey, variant: variant % 2,
                      reduceMotion: reduceMotionOverride ?? accessibilityReduceMotion,
                      cornerRadius: cornerRadius,
                      tabVisibility: tabVisibilityOverride ?? environmentTabVisibility,
                      isPageBackground: isPageBackground)
            if !isPageBackground {
                LinearGradient(stops: [.init(color: palette[0].opacity(0), location: 0.5),
                                       .init(color: palette[2].opacity(0.55), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .clipShape(shape)
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

struct FlowingPalettePageBackground: View {
    let palette: [Color]
    let paletteKey: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Theme.LikedMusic.background(colorScheme)
                FlowingPaletteArtwork(
                    palette: palette,
                    paletteKey: paletteKey,
                    variant: 1,
                    size: geometry.size,
                    isPageBackground: true
                )
                .opacity(colorScheme == .dark ? 0.58 : 0.28)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct Coda02AppPageFluidBackground: View {
    let hex: String

    var body: some View {
        GeometryReader { geometry in
            FlowingPaletteArtwork(
                palette: ArtworkPalette.flowingColors(fromHex: hex),
                paletteKey: "profile-\(hex)",
                variant: 0,
                size: geometry.size,
                showsBaseGradient: false,
                isPageBackground: true
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct MixClouds: PlatformViewRepresentable {
    let palette: [Color]
    let paletteKey: String
    let variant: Int
    let reduceMotion: Bool
    let cornerRadius: CGFloat
    let tabVisibility: TabVisibility?
    let isPageBackground: Bool

    #if os(macOS)
    func makeNSView(context: Context) -> MixCloudsView { MixCloudsView() }
    func updateNSView(_ view: MixCloudsView, context: Context) { update(view) }
    #else
    func makeUIView(context: Context) -> MixCloudsView { MixCloudsView() }
    func updateUIView(_ view: MixCloudsView, context: Context) { update(view) }
    #endif

    private func update(_ view: MixCloudsView) {
        view.update(palette: palette, paletteKey: paletteKey, variant: variant,
                    reduceMotion: reduceMotion, cornerRadius: cornerRadius,
                    tabVisibility: tabVisibility, isPageBackground: isPageBackground)
    }
}

/// One blurred ellipse of the artwork and how far it drifts from its place.
private struct MixCloud {
    let color: Int
    let opacity: Double
    let size: CGSize
    let blur: CGFloat
    /// Offset from the card's center, for the unmirrored variant.
    let offset: CGPoint
    let degrees: CGFloat
    let drift: CGSize
    let swing: CGFloat
    /// Seconds from one end of the drift to the other. Unequal axes make the
    /// path wander instead of retracing a line.
    let seconds: (x: Double, y: Double, swing: Double)

    func scaledForPageBackground(_ enabled: Bool) -> MixCloud {
        guard enabled else { return self }
        return MixCloud(
            color: color,
            opacity: min(1, opacity * 1.08),
            size: CGSize(width: size.width * 1.45, height: size.height * 1.4),
            blur: blur * 1.35,
            offset: offset,
            degrees: degrees,
            drift: CGSize(width: drift.width * 1.7, height: drift.height * 1.7),
            swing: swing * 1.25,
            seconds: seconds
        )
    }

    static let all: [MixCloud] = {
        let width = FeaturedCard.width, height = FeaturedCard.height
        return [
            MixCloud(color: 0, opacity: 1, size: CGSize(width: width * 1.1, height: height * 0.26), blur: 26,
                     offset: CGPoint(x: -width * 0.22, y: -height * 0.24), degrees: 28,
                     drift: CGSize(width: 52, height: 34), swing: 16, seconds: (7.5, 6.1, 9.7)),
            MixCloud(color: 3, opacity: 0.9, size: CGSize(width: width * 0.8, height: height * 0.3), blur: 24,
                     offset: CGPoint(x: -width * 0.25, y: -height * 0.02), degrees: -18,
                     drift: CGSize(width: 64, height: 40), swing: 20, seconds: (8.3, 6.7, 10.9)),
            MixCloud(color: 2, opacity: 1, size: CGSize(width: width * 0.5, height: height * 0.11), blur: 16,
                     offset: CGPoint(x: width * 0.16, y: -height * 0.06), degrees: -14,
                     drift: CGSize(width: 58, height: 46), swing: 28, seconds: (6.7, 7.9, 8.9)),
            MixCloud(color: 0, opacity: 0.85, size: CGSize(width: width * 0.95, height: height * 0.12), blur: 24,
                     offset: CGPoint(x: width * 0.02, y: height * 0.17), degrees: -24,
                     drift: CGSize(width: 60, height: 38), swing: 18, seconds: (9.1, 7.1, 10.1)),
        ]
    }()

    /// Wide enough for the blur to fade out completely.
    var bounds: CGRect {
        CGRect(x: 0, y: 0, width: size.width + blur * 6, height: size.height + blur * 6)
    }

    @MainActor private static var images: [String: [CGImage?]] = [:]

    /// A quarter pixel per point is plenty for edges this soft.
    @MainActor
    static func images(for key: String, palette: [Color], isPageBackground: Bool) -> [CGImage?] {
        let cacheKey = "\(key)-page-\(isPageBackground)"
        if let images = images[cacheKey] { return images }
        if images.count >= 32 { images.removeAll() }
        let rendered = all.map { $0.scaledForPageBackground(isPageBackground) }.map { cloud in
            let renderer = ImageRenderer(
                content: Ellipse().fill(palette[cloud.color].opacity(cloud.opacity))
                    .frame(width: cloud.size.width, height: cloud.size.height)
                    .blur(radius: cloud.blur)
                    .frame(width: cloud.bounds.width, height: cloud.bounds.height))
            renderer.scale = 0.25
            return renderer.cgImage
        }
        images[cacheKey] = rendered
        return rendered
    }
}

private final class MixCloudsView: PlatformView {
    private let canvas = CALayer()
    private var clouds: [CALayer] = []
    private var paletteKey: String?
    private var variant = 0
    private var reduceMotion = false
    private var cornerRadius: CGFloat = 0
    private var isPageBackground = false
    private var tabVisibility: TabVisibility?
    private var tabObserver: AnyCancellable?
    private var isTabVisible: Bool { tabVisibility?.isVisible.value ?? true }
    /// The drift animations are attached.
    private var flowing = false {
        didSet { RenderActivity.change("首页流动封面", from: oldValue, to: flowing) }
    }
    /// They have reached the render server, so the presentation shows them.
    private var flowCommitted = false
    /// The clouds stand where they were stopped, without animations.
    private var held = false
    private var heldSince: CFTimeInterval = 0
    /// Time spent held. The drift clock leaves it out, so the clouds carry on
    /// from where they stopped instead of jumping ahead.
    private var heldTotal: CFTimeInterval = 0
    /// A scroll view around the artwork is moving.
    private var scrolling = false
    #if os(macOS)
    /// The card has scrolled completely outside its enclosing clip views.
    private var offscreen = false
    private var macScrollObservers: [NSObjectProtocol] = []
    private var macScrollSettle: DispatchWorkItem?
    #else
    private var scrollObservations: [NSKeyValueObservation] = []
    private var scrollSettle: DispatchWorkItem?
    #endif
    private var observers: Set<AnyCancellable> = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        #if os(macOS)
        wantsLayer = true
        #else
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        #endif
        canvas.masksToBounds = true
        for cloud in MixCloud.all {
            let layer = CALayer()
            layer.bounds = cloud.bounds
            layer.contentsGravity = .resize
            layer.magnificationFilter = .linear
            canvas.addSublayer(layer)
            clouds.append(layer)
        }
        // `NSView.layer` is optional; `UIView.layer` is not.
        let host: CALayer? = layer
        host?.addSublayer(canvas)
        // Nothing moves while the cards cannot be seen. Held clouds keep their
        // place, so resuming never jumps. The published values arrive before
        // they are stored, hence the main queue.
        MainWindowVisibility.shared.$isVisible.removeDuplicates().map { _ in }
            .merge(with: PlayerService.shared.$showNowPlaying.removeDuplicates().map { _ in },
                   NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).map { _ in })
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in MainActor.assumeIsolated { self?.updateFlow() } }
            .store(in: &observers)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit {
        if flowing { RenderActivity.change("首页流动封面", from: true, to: false) }
        #if os(macOS)
        macScrollSettle?.cancel()
        let center = NotificationCenter.default
        for observer in macScrollObservers { center.removeObserver(observer) }
        #endif
    }

    func update(palette: [Color], paletteKey: String, variant: Int, reduceMotion: Bool,
                cornerRadius: CGFloat, tabVisibility: TabVisibility?, isPageBackground: Bool) {
        if cornerRadius != self.cornerRadius {
            self.cornerRadius = cornerRadius
            let host: CALayer? = layer
            host?.cornerRadius = cornerRadius
            host?.cornerCurve = .continuous
            host?.masksToBounds = cornerRadius > 0
            updateRasterization()
        }
        let artworkChanged = paletteKey != self.paletteKey || variant != self.variant
        let layoutChanged = isPageBackground != self.isPageBackground
        let visibilityChanged = tabVisibility !== self.tabVisibility
        guard artworkChanged || layoutChanged || reduceMotion != self.reduceMotion || visibilityChanged else { return }
        self.reduceMotion = reduceMotion
        self.isPageBackground = isPageBackground
        if visibilityChanged {
            self.tabVisibility = tabVisibility
            // The subject stores its value before sending it.
            tabObserver = tabVisibility?.isVisible.dropFirst().sink { [weak self] _ in
                MainActor.assumeIsolated { self?.updateFlow() }
            }
        }
        if artworkChanged || layoutChanged {
            self.paletteKey = paletteKey
            self.variant = variant
            let images = MixCloud.images(for: paletteKey, palette: palette, isPageBackground: isPageBackground)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for (layer, image) in zip(clouds, images) { layer.contents = image }
            CATransaction.commit()
            stopFlow()
            placeClouds()
        }
        updateFlow()
    }

    #if os(macOS)
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func layout() {
        super.layout()
        placeClouds()
        let hidden = !bounds.isEmpty && visibleRect.isEmpty
        if hidden != offscreen {
            offscreen = hidden
            updateFlow()
        }
    }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); windowChanged() }
    #else
    override func layoutSubviews() { super.layoutSubviews(); placeClouds() }
    override func didMoveToWindow() { super.didMoveToWindow(); windowChanged() }
    #endif

    /// Leaving the window may drop the animations, so they start anew.
    private func windowChanged() {
        observeScrolling()
        stopFlow()
        updateFlow()
    }

    private func placeClouds() {
        let flip: CGFloat = variant == 0 ? 1 : -1
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Independent of the canvas clock: bounds and position carry no animation.
        // The clouds keep the featured card's coordinates; the canvas scales them.
        let design = CGRect(x: 0, y: 0, width: FeaturedCard.width, height: FeaturedCard.height)
        let scale = max(bounds.width / design.width, bounds.height / design.height)
        canvas.bounds = design
        canvas.position = CGPoint(x: bounds.midX, y: bounds.midY)
        canvas.transform = CATransform3DMakeScale(scale, scale, 1)
        // Held clouds keep the place they were stopped at.
        if !held {
            let configuration = MixCloud.all.map { $0.scaledForPageBackground(isPageBackground) }
            for (index, (cloud, layer)) in zip(configuration, clouds).enumerated() {
                let y = isPageBackground
                    ? design.minY + (CGFloat(index) + 0.5) / CGFloat(clouds.count) * design.height
                    : design.midY + cloud.offset.y
                layer.bounds = cloud.bounds
                layer.position = CGPoint(x: design.midX + cloud.offset.x * flip, y: y)
                layer.transform = CATransform3DMakeRotation(cloud.degrees * flip * .pi / 180, 0, 0, 1)
            }
        }
        CATransaction.commit()
    }

    // MARK: - Scrolling

    /// While the page or the shelf scrolls, the clouds hold still and the
    /// rounded artwork is drawn once and cached. Moving clouds inside rounded
    /// corners need an offscreen pass on every frame of the scroll, which is
    /// what makes the featured row stutter on older iPads.
    private func observeScrolling() {
        #if os(iOS)
        scrollObservations = []
        scrollSettle?.cancel()
        scrolling = false
        guard window != nil else { return }
        var ancestor = superview
        while let view = ancestor {
            if let scroll = view as? UIScrollView {
                scrollObservations.append(scroll.observe(\.contentOffset) { [weak self] _, _ in
                    MainActor.assumeIsolated { self?.scrollMoved() }
                })
            }
            ancestor = view.superview
        }
        #else
        let center = NotificationCenter.default
        for observer in macScrollObservers { center.removeObserver(observer) }
        macScrollObservers = []
        macScrollSettle?.cancel()
        macScrollSettle = nil
        scrolling = false
        offscreen = window != nil && !bounds.isEmpty && visibleRect.isEmpty
        guard window != nil else { return }
        var ancestor = superview
        while let view = ancestor {
            if let scroll = view as? NSScrollView {
                macScrollObservers.append(center.addObserver(
                    forName: NSScrollView.willStartLiveScrollNotification, object: scroll, queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.macScrollSettle?.cancel()
                        guard !self.scrolling else { return }
                        self.scrolling = true
                        self.updateFlow()
                    }
                })
                macScrollObservers.append(center.addObserver(
                    forName: NSScrollView.didEndLiveScrollNotification, object: scroll, queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.macScrollSettle?.cancel()
                        self.scrolling = false
                        self.offscreen = !self.bounds.isEmpty && self.visibleRect.isEmpty
                        self.updateFlow()
                    }
                })
                // Discrete wheel scrolls and programmatic scrolls also change clip bounds.
                let clip = scroll.contentView
                clip.postsBoundsChangedNotifications = true
                macScrollObservers.append(center.addObserver(
                    forName: NSView.boundsDidChangeNotification, object: clip, queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated { self?.macScrollMoved() }
                })
            }
            ancestor = view.superview
        }
        #endif
    }

    #if os(macOS)
    private func macScrollMoved() {
        macScrollSettle?.cancel()
        let settle = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.scrolling = false
            self.offscreen = !self.bounds.isEmpty && self.visibleRect.isEmpty
            self.updateFlow()
        }
        macScrollSettle = settle
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: settle)
        guard !scrolling else { return }
        scrolling = true
        updateFlow()
    }
    #endif

    #if os(iOS)
    private func scrollMoved() {
        scrollSettle?.cancel()
        let settle = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.scrolling = false
            self.updateFlow()
        }
        scrollSettle = settle
        // Deceleration moves the offset on every frame, so this waits it out.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: settle)
        guard !scrolling else { return }
        scrolling = true
        updateFlow()
    }
    #endif

    // MARK: - Flow

    private func updateFlow() {
        #if os(macOS)
        let ancestorHidden = isHiddenOrHasHiddenAncestor
        #else
        let ancestorHidden = false
        #endif
        let pausesForLowPower = !isPageBackground && ProcessInfo.processInfo.isLowPowerModeEnabled
        guard paletteKey != nil, window != nil, !ancestorHidden, !reduceMotion, !pausesForLowPower else {
            stopFlow()
            return
        }
        let isScrolling = !isPageBackground && scrolling
        #if os(macOS)
        let still = isScrolling || (!isPageBackground && offscreen) || !isTabVisible
            || !MainWindowVisibility.shared.isVisible || PlayerService.shared.showNowPlaying
        #else
        let still = isScrolling || !isTabVisible
            || !MainWindowVisibility.shared.isVisible || PlayerService.shared.showNowPlaying
        #endif
        // A card that appears mid-scroll starts anyway: holding needs its
        // animations' presentation, or the clouds would jump when it resumes.
        if !flowing && (!held || !still) { startFlow() }
        if still { hold() }
        updateRasterization()
    }

    private func stopFlow() {
        guard flowing || held else { return }
        for layer in clouds { layer.removeAllAnimations() }
        flowing = false
        held = false
        placeClouds()
        updateRasterization()
    }

    private func startFlow() {
        if held {
            heldTotal += CACurrentMediaTime() - heldSince
            held = false
            placeClouds()
        }
        flowing = true
        flowCommitted = false
        // Phases follow the clock: a card scrolled away and back carries on.
        // Each card has its own, so neighbours do not move in step.
        let stableKey = paletteKey?.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 10_000 } ?? 0
        let seed = Double(stableKey + variant) * 3.7
        let now = CACurrentMediaTime() - heldTotal + seed
        let configuration = MixCloud.all.map { $0.scaledForPageBackground(isPageBackground) }
        for (index, (cloud, layer)) in zip(configuration, clouds).enumerated() {
            let shift = Double(index) * 2.3
            add("position.x", amount: cloud.drift.width, seconds: cloud.seconds.x, phase: now + shift, to: layer)
            add("position.y", amount: cloud.drift.height, seconds: cloud.seconds.y, phase: now + shift * 1.7, to: layer)
            add("transform.rotation.z", amount: cloud.swing * .pi / 180, seconds: cloud.seconds.swing,
                phase: now + shift * 0.6, to: layer)
        }
        // The presentation includes new animations only once they are committed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, self.flowing, !self.flowCommitted else { return }
            self.flowCommitted = true
            self.updateFlow()
        }
    }

    /// Stops the clouds where they are now; `startFlow` resumes from there.
    private func hold() {
        guard flowing, flowCommitted else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for layer in clouds {
            if let shown = layer.presentation() {
                layer.position = shown.position
                layer.transform = shown.transform
            }
            layer.removeAllAnimations()
        }
        CATransaction.commit()
        flowing = false
        held = true
        heldSince = CACurrentMediaTime()
    }

    /// Still, rounded clouds are drawn once and reused while the card moves.
    private func updateRasterization() {
        let rasterize = cornerRadius > 0 && !flowing
        #if os(iOS)
        let host: CALayer? = layer
        let scale = max(1, traitCollection.displayScale)
        #else
        let host: CALayer? = layer
        let scale = max(1, window?.backingScaleFactor ?? 2)
        #endif
        guard let host else { return }
        if host.shouldRasterize != rasterize {
            host.rasterizationScale = scale
            host.shouldRasterize = rasterize
        }
    }

    /// Swings the key path `amount` to either side of the cloud's own place.
    private func add(_ keyPath: String, amount: CGFloat, seconds: Double, phase: Double, to layer: CALayer) {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.isAdditive = true
        animation.fromValue = -amount
        animation.toValue = amount
        animation.duration = seconds
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.timeOffset = phase.truncatingRemainder(dividingBy: seconds * 2)
        animation.isRemovedOnCompletion = false
        // Colors this soft look continuous well below the display's rate.
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 24)
        layer.add(animation, forKey: keyPath)
    }
}
