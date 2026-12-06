import SwiftUI

enum PanelDrag {
    static func canResize(_ translation: CGSize, fromScroll: Bool, atTop: Bool) -> Bool {
        abs(translation.height) > abs(translation.width) * 1.2 &&
            (!fromScroll || (atTop && translation.height > 0))
    }

    static func detent(heights: [CGFloat], current: Int, translation: CGFloat, projected: CGFloat) -> Int {
        guard heights.indices.contains(current) else { return 0 }
        guard abs(translation) >= 24 || (abs(translation) >= 12 && abs(projected) >= 52) else { return current }
        let next = current + (translation < 0 ? 1 : -1)
        guard heights.indices.contains(next) else { return current }
        let gap = abs(heights[current] - heights[next])
        guard abs(projected) >= min(76, gap * 0.35), (translation < 0) == (projected < 0) else { return current }
        let projectedHeight = heights[current] - projected
        let nearest = heights.indices.min { abs(heights[$0] - projectedHeight) < abs(heights[$1] - projectedHeight) }
        guard let nearest, nearest != current, (nearest > current) == (next > current) else { return next }
        return nearest
    }
}

/// Keeps drag state in the sheet. The containing map receives only settled insets.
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
    let allowsDrag: Bool
    let scrollID: AnyHashable?
    let onSelection: (Int) -> Void
    let onSettledHeight: (CGFloat) -> Void
    @ViewBuilder let header: () -> Header
    @ViewBuilder let detail: () -> Detail

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var headerHeight: CGFloat = 0
    @State private var scrollAtTop = true
    @GestureState private var headerDrag: Drag? = nil
    @GestureState private var scrollDrag: Drag? = nil

    var body: some View {
        let settledRaw = detents.indices.contains(selection) ? detents[selection] : (detents.first ?? 0)
        let settled = settledRaw.isFinite ? max(0, settledRaw) : 0
        let maxDetentRaw = detents.last ?? settled
        let maxDetent = maxDetentRaw.isFinite ? max(0, maxDetentRaw) : settled
        let translationRaw = headerDrag?.translation ?? scrollDrag?.translation ?? 0
        let translation = translationRaw.isFinite ? translationRaw : 0
        let visible = reduceMotion ? settled : min(maxDetent, max(0, settled - translation))
        let safeHeaderHeight = headerHeight.isFinite ? max(0, headerHeight) : 0
        let settledHeight = settled + safeHeaderHeight
        VStack(spacing: 0) {
            header()
                .contentShape(Rectangle())
                .simultaneousGesture(drag(binding: $headerDrag, fromScroll: false), including: allowsDrag ? .all : .none)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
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
        .animation(reduceMotion || translation != 0 ? nil : .snappy(duration: 0.28), value: visible)
        .onChange(of: settledHeight, initial: true) { _, value in
            if headerHeight > 0 { onSettledHeight(value) }
        }
        .onChange(of: scrollID) { scrollAtTop = true }
    }

    private func drag(binding: GestureState<Drag?>, fromScroll: Bool) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating(binding) { value, state, transaction in
                transaction.animation = nil
                if state == nil {
                    state = PanelDrag.canResize(value.translation, fromScroll: fromScroll, atTop: scrollAtTop)
                        ? .tracking(0) : .rejected
                }
                if case .some(.tracking) = state { state = .tracking(value.translation.height) }
            }
            .onEnded { value in
                guard case .some(.tracking) = binding.wrappedValue else { return }
                let target = PanelDrag.detent(heights: detents, current: selection,
                                             translation: value.translation.height,
                                             projected: value.predictedEndTranslation.height)
                if target != selection { onSelection(target) }
            }
    }
}
