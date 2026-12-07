import OSLog
import SwiftUI

enum PanelAnchor: Equatable, Sendable {
    case bottom
    case top
}

struct PanelDragCommit: Equatable, Sendable {
    let height: CGFloat
    let preset: Int
    let position: CGFloat?
}

struct PanelScrollEdgeState: Equatable, Sendable {
    var offsetFromTop: CGFloat = 0
    var distanceToBottom: CGFloat = .infinity

    var isAtTop: Bool { !offsetFromTop.isFinite || offsetFromTop <= 1.0 }
    var isAtBottom: Bool { distanceToBottom.isFinite && distanceToBottom <= 1.0 }
}

/// Single-owner gesture state machine for continuous panel dragging and scroll handoff.
/// Pure value type so every gesture phase, scroll rebase, anchor inversion, and cancellation
/// path is deterministically testable without SwiftUI runtime dependencies.
struct PanelDragSession: Equatable {
    enum Phase: Equatable {
        case idle
        case resolving(fromScroll: Bool, contextID: AnyHashable?)
        case draggingPanel(originY: CGFloat, startHeight: CGFloat, currentHeight: CGFloat, contextID: AnyHashable?)
        case scrolling(lastLocationY: CGFloat, contextID: AnyHashable?)
        case cancelled
    }

    private(set) var phase: Phase = .idle

    var isDraggingPanel: Bool {
        if case .draggingPanel = phase { return true }
        return false
    }

    var activeHeight: CGFloat? {
        if case let .draggingPanel(_, _, currentHeight, _) = phase {
            return currentHeight
        }
        return nil
    }

    mutating func update(
        locationY: CGFloat,
        startLocationY: CGFloat,
        translation: CGSize,
        currentSettledHeight: CGFloat,
        bounds: ClosedRange<CGFloat>,
        fromScroll: Bool,
        scrollOffsetY: CGFloat,
        scrollDistanceToBottom: CGFloat = .infinity,
        inverted: Bool,
        contextID: AnyHashable?
    ) -> CGFloat? {
        guard locationY.isFinite, startLocationY.isFinite,
              translation.width.isFinite, translation.height.isFinite,
              currentSettledHeight.isFinite else {
            phase = .cancelled
            return nil
        }

        let clampedStart = min(bounds.upperBound, max(bounds.lowerBound, currentSettledHeight))
        let atTop = !scrollOffsetY.isFinite || scrollOffsetY <= 1.0
        let atBottom = scrollDistanceToBottom.isFinite && scrollDistanceToBottom <= 1.0
        // Bottom-anchored sheets collapse on downward pull past the top of the scroll view;
        // top-anchored sheets (Light Search R10) collapse on upward pull only past the bottom of
        // the scroll content so swiping up from the top scrolls the results list normally.
        let atCollapseEdge = inverted ? atBottom : atTop

        switch phase {
        case .idle, .resolving:
            let absW = abs(translation.width)
            let absH = abs(translation.height)

            // Reject horizontal gestures (carousels, maneuver swipe) cleanly.
            if absW > 8 && absW >= absH {
                phase = .scrolling(lastLocationY: locationY, contextID: contextID)
                return nil
            }

            let verticalDominant = absH > absW * 1.2 && absH >= 4
            guard verticalDominant else {
                phase = .resolving(fromScroll: fromScroll, contextID: contextID)
                return nil
            }

            if fromScroll {
                let collapsing = inverted ? (translation.height < 0) : (translation.height > 0)
                if atCollapseEdge && collapsing {
                    // Rebase originY to the exact handoff coordinate so already-consumed scroll motion
                    // is never reapplied as a sudden jump.
                    let origin = locationY
                    phase = .draggingPanel(
                        originY: origin,
                        startHeight: clampedStart,
                        currentHeight: clampedStart,
                        contextID: contextID
                    )
                    return clampedStart
                } else {
                    phase = .scrolling(lastLocationY: locationY, contextID: contextID)
                    return nil
                }
            } else {
                let origin = startLocationY
                let rawDelta = locationY - origin
                let signedDelta = inverted ? rawDelta : -rawDelta
                let unclamped = clampedStart + signedDelta
                let next = min(bounds.upperBound, max(bounds.lowerBound, unclamped))
                var nextOriginY = origin
                var nextStartHeight = clampedStart
                if unclamped > bounds.upperBound {
                    nextOriginY = locationY
                    nextStartHeight = bounds.upperBound
                } else if unclamped < bounds.lowerBound {
                    nextOriginY = locationY
                    nextStartHeight = bounds.lowerBound
                }
                phase = .draggingPanel(
                    originY: nextOriginY,
                    startHeight: nextStartHeight,
                    currentHeight: next,
                    contextID: contextID
                )
                return next
            }

        case let .scrolling(lastLocationY, capturedContext):
            if capturedContext != contextID {
                phase = .cancelled
                return nil
            }
            let stepDelta = locationY - lastLocationY
            let collapsingStep = inverted ? (stepDelta < -0.5) : (stepDelta > 0.5)
            if fromScroll && atCollapseEdge && collapsingStep {
                // Smooth scroll-to-panel takeover at the collapse edge with zero jump.
                phase = .draggingPanel(
                    originY: locationY,
                    startHeight: clampedStart,
                    currentHeight: clampedStart,
                    contextID: contextID
                )
                return clampedStart
            }
            phase = .scrolling(lastLocationY: locationY, contextID: capturedContext)
            return nil

        case let .draggingPanel(originY, startHeight, _, capturedContext):
            if capturedContext != contextID {
                phase = .cancelled
                return nil
            }
            let rawDelta = locationY - originY
            let signedDelta = inverted ? rawDelta : -rawDelta
            let unclamped = startHeight + signedDelta
            let next = min(bounds.upperBound, max(bounds.lowerBound, unclamped))
            // Rebase origin at bounds so reversing direction immediately tracks 1:1 without dead-zone.
            var nextOriginY = originY
            var nextStartHeight = startHeight
            if unclamped > bounds.upperBound {
                nextOriginY = locationY
                nextStartHeight = bounds.upperBound
            } else if unclamped < bounds.lowerBound {
                nextOriginY = locationY
                nextStartHeight = bounds.lowerBound
            }
            phase = .draggingPanel(
                originY: nextOriginY,
                startHeight: nextStartHeight,
                currentHeight: next,
                contextID: capturedContext
            )
            return next

        case .cancelled:
            return nil
        }
    }

    mutating func end(heights: [CGFloat], inverted: Bool, contextID: AnyHashable?) -> PanelDragCommit? {
        defer { phase = .idle }
        guard case let .draggingPanel(_, _, currentHeight, capturedContext) = phase,
              capturedContext == contextID else {
            return nil
        }
        return PanelDrag.commit(targetHeight: currentHeight, heights: heights)
    }

    mutating func cancel() {
        phase = .idle
    }
}

enum PanelDrag {
    static func canResize(_ translation: CGSize, fromScroll: Bool, atTop: Bool, inverted: Bool = false) -> Bool {
        let verticalDominant = abs(translation.height) > abs(translation.width) * 1.2
        guard verticalDominant else { return false }
        if !fromScroll { return true }
        return inverted ? (atTop && translation.height < 0) : (atTop && translation.height > 0)
    }

    /// The draggable range is derived from the extreme detents, never from the first and the
    /// last list element only. A detent list that is not ascending (a short or landscape
    /// viewport produced `[220, 280, 192]`) used to collapse the range to a single point and
    /// freeze the panel half way down.
    static func bounds(for heights: [CGFloat]) -> ClosedRange<CGFloat> {
        let finite = heights.filter { $0.isFinite && $0 >= 0 }
        guard let lower = finite.min(), let upper = finite.max() else { return 0...0 }
        return lower...upper
    }

    static func settledHeight(heights: [CGFloat], selection: Int, position: CGFloat?) -> CGFloat {
        let range = bounds(for: heights)
        if let position, position.isFinite {
            return range.lowerBound + (range.upperBound - range.lowerBound) * min(1, max(0, position))
        }
        let preset = heights.indices.contains(selection) ? heights[selection] : range.lowerBound
        return height(from: preset, translation: 0, in: range)
    }

    static func height(from start: CGFloat, translation: CGFloat, in range: ClosedRange<CGFloat>, inverted: Bool = false) -> CGFloat {
        guard start.isFinite, translation.isFinite else { return range.lowerBound }
        let delta = inverted ? translation : -translation
        return min(range.upperBound, max(range.lowerBound, start + delta))
    }

    static func commit(targetHeight: CGFloat, heights: [CGFloat]) -> PanelDragCommit {
        let range = bounds(for: heights)
        let clamped = targetHeight.isFinite
            ? min(range.upperBound, max(range.lowerBound, targetHeight))
            : range.lowerBound
        let last = max(0, heights.count - 1)
        if range.upperBound <= range.lowerBound {
            return PanelDragCommit(height: range.lowerBound, preset: 0, position: nil)
        }
        if clamped <= range.lowerBound + 0.5 {
            return PanelDragCommit(height: range.lowerBound, preset: 0, position: nil)
        }
        if clamped >= range.upperBound - 0.5 {
            return PanelDragCommit(height: range.upperBound, preset: last, position: nil)
        }
        let position = (clamped - range.lowerBound) / (range.upperBound - range.lowerBound)
        // Intermediate heights expose detail content while holding the exact release height.
        return PanelDragCommit(height: clamped, preset: min(1, last), position: position)
    }

    static func release(from start: CGFloat, translation: CGFloat, heights: [CGFloat], inverted: Bool = false) -> (preset: Int, position: CGFloat?) {
        let range = bounds(for: heights)
        let target = height(from: start, translation: translation, in: range, inverted: inverted)
        let committed = commit(targetHeight: target, heights: heights)
        return (committed.preset, committed.position)
    }
}

/// Continuous draggable panel with single-owner gesture state.
/// Supports both bottom-anchored sheets (top handle) and top-anchored cards (bottom handle, e.g. Light Search).
/// Drag height updates stay local without animation; the containing map receives only settled insets.
struct InteractivePanel<Header: View, Detail: View>: View {
    let detents: [CGFloat]
    let selection: Int
    @Binding var freePosition: CGFloat?
    let allowsDrag: Bool
    var anchor: PanelAnchor = .bottom
    let scrollID: AnyHashable?
    let onSelection: (Int) -> Void
    var onDragCommit: ((Int, CGFloat?) -> Void)? = nil
    var onDraggingChanged: ((Bool) -> Void)? = nil
    let onSettledHeight: (CGFloat) -> Void
    @ViewBuilder let header: () -> Header
    @ViewBuilder let detail: () -> Detail

    @Environment(\.scenePhase) private var scenePhase
    @State private var headerHeight: CGFloat = 0
    @State private var scrollEdges = PanelScrollEdgeState()
    @State private var dragSession = PanelDragSession()
    @GestureState private var isGestureActive = false

    private var isTopAnchored: Bool { anchor == .top }

    var body: some View {
        let range = PanelDrag.bounds(for: detents)
        let settled = PanelDrag.settledHeight(heights: detents, selection: selection, position: freePosition)
        let visible = dragSession.activeHeight.map { min(range.upperBound, max(range.lowerBound, $0)) } ?? settled
        let safeHeaderHeight = headerHeight.isFinite ? max(0, headerHeight) : 0
        let settledTotal = settled + safeHeaderHeight

        VStack(spacing: 0) {
            if isTopAnchored {
                detailSection(settled: settled, visible: visible, bounds: range)
                headerSection(settled: settled, bounds: range)
            } else {
                headerSection(settled: settled, bounds: range)
                detailSection(settled: settled, visible: visible, bounds: range)
            }
        }
        .onChange(of: settledTotal, initial: true) { _, value in
            guard !dragSession.isDraggingPanel else { return }
            if headerHeight > 0 || isTopAnchored {
                onSettledHeight(value)
            }
        }
        .onChange(of: dragSession.isDraggingPanel) { _, dragging in
            onDraggingChanged?(dragging)
            if !dragging, headerHeight > 0 || isTopAnchored {
                let latestSettled = PanelDrag.settledHeight(heights: detents, selection: selection, position: freePosition)
                onSettledHeight(latestSettled + safeHeaderHeight)
            }
        }
        .onChange(of: scrollID) { _, _ in
            scrollEdges = PanelScrollEdgeState()
            dragSession.cancel()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                dragSession.cancel()
            }
        }
        .onChange(of: isGestureActive) { wasActive, active in
            if wasActive && !active && dragSession.phase != .idle {
                dragSession.cancel()
            }
        }
    }

    private func headerSection(settled: CGFloat, bounds: ClosedRange<CGFloat>) -> some View {
        header()
            .contentShape(Rectangle())
            .simultaneousGesture(
                panelDragGesture(fromScroll: false, settled: settled, bounds: bounds),
                including: allowsDrag ? .all : .none
            )
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                if height.isFinite, height >= 0, abs(headerHeight - height) > 0.5 {
                    headerHeight = height
                }
            }
    }

    @ViewBuilder
    private func detailSection(settled: CGFloat, visible: CGFloat, bounds: ClosedRange<CGFloat>) -> some View {
        if settled > 0 || visible > 0 {
            Group {
                if let scrollID {
                    ScrollView {
                        detail()
                    }
                    .scrollDisabled(dragSession.isDraggingPanel)
                    .scrollDismissesKeyboard(.interactively)
                    .scrollBounceBehavior(.basedOnSize)
                    .defaultScrollAnchor(.top)
                    .onScrollGeometryChange(for: PanelScrollEdgeState.self) { geometry in
                        let top = geometry.contentOffset.y + geometry.contentInsets.top
                        let bottom: CGFloat
                        if geometry.containerSize.height > 0, geometry.contentSize.height.isFinite {
                            bottom = (geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height) - geometry.contentOffset.y
                        } else {
                            bottom = .infinity
                        }
                        return PanelScrollEdgeState(
                            offsetFromTop: top.isFinite ? top : 0,
                            distanceToBottom: bottom.isFinite ? bottom : .infinity
                        )
                    } action: { _, edges in
                        scrollEdges = edges
                    }
                    .simultaneousGesture(
                        panelDragGesture(fromScroll: true, settled: settled, bounds: bounds),
                        including: allowsDrag ? .all : .none
                    )
                    .id(scrollID)
                    .frame(height: max(0, visible), alignment: .top)
                    .accessibilityIdentifier("explorerPanelScroll")
                } else {
                    detail()
                        .fixedSize(horizontal: false, vertical: true)
                        .simultaneousGesture(
                            panelDragGesture(fromScroll: false, settled: settled, bounds: bounds),
                            including: allowsDrag ? .all : .none
                        )
                }
            }
            .frame(height: max(0, visible), alignment: .top)
            .clipped()
            .allowsHitTesting(visible > 1)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("explorerPanelViewport")
        }
    }

    private func panelDragGesture(fromScroll: Bool, settled: CGFloat, bounds: ClosedRange<CGFloat>) -> some Gesture {
        DragGesture(minimumDistance: fromScroll ? 6 : 8, coordinateSpace: .global)
            .updating($isGestureActive) { _, state, _ in
                state = true
            }
            .onChanged { value in
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    _ = dragSession.update(
                        locationY: value.location.y,
                        startLocationY: value.startLocation.y,
                        translation: value.translation,
                        currentSettledHeight: settled,
                        bounds: bounds,
                        fromScroll: fromScroll,
                        scrollOffsetY: scrollEdges.offsetFromTop,
                        scrollDistanceToBottom: scrollEdges.distanceToBottom,
                        inverted: isTopAnchored,
                        contextID: scrollID
                    )
                }
            }
            .onEnded { value in
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    if dragSession.phase != .cancelled {
                        _ = dragSession.update(
                            locationY: value.location.y,
                            startLocationY: value.startLocation.y,
                            translation: value.translation,
                            currentSettledHeight: settled,
                            bounds: bounds,
                            fromScroll: fromScroll,
                            scrollOffsetY: scrollEdges.offsetFromTop,
                            scrollDistanceToBottom: scrollEdges.distanceToBottom,
                            inverted: isTopAnchored,
                            contextID: scrollID
                        )
                    }
                    guard let commit = dragSession.end(
                        heights: detents,
                        inverted: isTopAnchored,
                        contextID: scrollID
                    ) else {
                        return
                    }
                    #if DEBUG
                    let signpostID = NovaSignposts.panel.makeSignpostID()
                    NovaSignposts.panel.emitEvent(
                        "panelDragCommit",
                        id: signpostID,
                        "anchor=\(isTopAnchored ? "top" : "bottom", privacy: .public) h=\(Int(commit.height.rounded()), privacy: .public) preset=\(commit.preset, privacy: .public)"
                    )
                    #endif
                    if let onDragCommit {
                        onDragCommit(commit.preset, commit.position)
                    } else {
                        freePosition = commit.position
                        if commit.preset != selection {
                            onSelection(commit.preset)
                        }
                    }
                }
            }
    }
}
