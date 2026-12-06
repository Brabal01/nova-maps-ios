import SwiftUI

enum PanelAnchor: Equatable {
    case bottom
    case top
}

enum PanelDrag {
    static func canResize(_ translation: CGSize, fromScroll: Bool, atTop: Bool, inverted: Bool = false) -> Bool {
        let verticalDominant = abs(translation.height) > abs(translation.width) * 1.2
        guard verticalDominant else { return false }
        if !fromScroll { return true }
        return inverted ? (atTop && translation.height < 0) : (atTop && translation.height > 0)
    }

    static func bounds(for heights: [CGFloat]) -> ClosedRange<CGFloat> {
        let lower = heights.first.flatMap { $0.isFinite ? max(0, $0) : nil } ?? 0
        let upper = heights.last.flatMap { $0.isFinite ? max(lower, $0) : nil } ?? lower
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

    static func release(from start: CGFloat, translation: CGFloat, heights: [CGFloat], inverted: Bool = false) -> (preset: Int, position: CGFloat?) {
        let range = bounds(for: heights)
        let target = height(from: start, translation: translation, in: range, inverted: inverted)
        if target <= range.lowerBound { return (0, nil) }
        let last = heights.count - 1
        if target >= range.upperBound { return (last, nil) }
        guard range.upperBound > range.lowerBound else { return (0, nil) }
        let position = (target - range.lowerBound) / (range.upperBound - range.lowerBound)
        // Intermediate heights show the expanded content without changing the resting position.
        return (min(1, last), position)
    }
}

/// Keeps drag state in the sheet. The containing map receives only settled insets.
/// Supports both bottom-anchored sheets (top handle) and top-anchored cards (bottom handle, e.g. Light Search).
struct InteractivePanel<Header: View, Detail: View>: View {
    private enum Drag: Equatable {
        case rejected
        case tracking(CGFloat)

        var translation: CGFloat {
            if case let .tracking(value) = self { return value }
            return 0
        }
    }

    let detents: [CGFloat]
    let selection: Int
    @Binding var freePosition: CGFloat?
    let allowsDrag: Bool
    var anchor: PanelAnchor = .bottom
    let scrollID: AnyHashable?
    let onSelection: (Int) -> Void
    let onSettledHeight: (CGFloat) -> Void
    @ViewBuilder let header: () -> Header
    @ViewBuilder let detail: () -> Detail

    @State private var headerHeight: CGFloat = 0
    @State private var scrollAtTop = true
    @GestureState private var headerDrag: Drag? = nil
    @GestureState private var scrollDrag: Drag? = nil

    private var isTopAnchored: Bool { anchor == .top }

    var body: some View {
        let settled = PanelDrag.settledHeight(heights: detents, selection: selection, position: freePosition)
        let translation = headerDrag?.translation ?? scrollDrag?.translation ?? 0
        let visible = PanelDrag.height(from: settled, translation: translation, in: PanelDrag.bounds(for: detents), inverted: isTopAnchored)
        let safeHeaderHeight = headerHeight.isFinite ? max(0, headerHeight) : 0
        let settledHeight = settled + safeHeaderHeight

        VStack(spacing: 0) {
            if isTopAnchored {
                detailSection(settled: settled, visible: visible)
                headerSection
            } else {
                headerSection
                detailSection(settled: settled, visible: visible)
            }
        }
        .onChange(of: settledHeight, initial: true) { _, value in
            if headerHeight > 0 || isTopAnchored { onSettledHeight(value) }
        }
        .onChange(of: scrollID) { scrollAtTop = true }
    }

    private var headerSection: some View {
        header()
            .contentShape(Rectangle())
            .simultaneousGesture(drag(binding: $headerDrag, fromScroll: false), including: allowsDrag ? .all : .none)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
    }

    @ViewBuilder
    private func detailSection(settled: CGFloat, visible: CGFloat) -> some View {
        if settled > 0 || visible > 0 {
            Group {
                if let scrollID {
                    ScrollView {
                        detail()
                    }
                        .scrollDismissesKeyboard(.interactively)
                        .scrollBounceBehavior(.basedOnSize)
                        .defaultScrollAnchor(.top)
                        .onScrollGeometryChange(for: Bool.self) { geometry in
                            geometry.contentOffset.y + geometry.contentInsets.top <= 1
                        } action: { _, atTop in scrollAtTop = atTop }
                        .simultaneousGesture(drag(binding: $scrollDrag, fromScroll: true),
                                             including: allowsDrag ? .all : .none)
                        .id(scrollID)
                        .frame(height: visible, alignment: .top)
                        .accessibilityIdentifier("explorerPanelScroll")
                } else {
                    detail().fixedSize(horizontal: false, vertical: true)
                        .simultaneousGesture(drag(binding: $scrollDrag, fromScroll: false),
                                             including: allowsDrag ? .all : .none)
                }
            }
            .frame(height: visible, alignment: .top)
            .clipped()
            .allowsHitTesting(visible > 1)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("explorerPanelViewport")
        }
    }

    private func drag(binding: GestureState<Drag?>, fromScroll: Bool) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating(binding) { value, state, transaction in
                transaction.animation = nil
                if state == nil {
                    state = PanelDrag.canResize(value.translation, fromScroll: fromScroll, atTop: scrollAtTop, inverted: isTopAnchored)
                        ? .tracking(0) : .rejected
                }
                if case .some(.tracking) = state { state = .tracking(value.translation.height) }
            }
            .onEnded { value in
                guard case .some(.tracking) = binding.wrappedValue else { return }
                let start = PanelDrag.settledHeight(heights: detents, selection: selection, position: freePosition)
                let target = PanelDrag.release(from: start, translation: value.translation.height, heights: detents, inverted: isTopAnchored)
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    if target.preset != selection { onSelection(target.preset) }
                    freePosition = target.position
                }
            }
    }
}
