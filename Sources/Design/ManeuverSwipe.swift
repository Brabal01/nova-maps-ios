import SwiftUI

struct ManeuverSwipe: ViewModifier {
    let enabled: Bool
    let onInteraction: (Bool) -> Void
    let onStep: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var translation: CGFloat? = nil
    @State private var gestureStarted = false

    static func step(translation: CGSize, predicted: CGSize) -> Int? {
        guard abs(translation.width) > abs(translation.height) * 1.2,
              abs(translation.width) >= 32 ||
                (abs(translation.width) >= 14 && abs(predicted.width) >= 64 &&
                 (translation.width < 0) == (predicted.width < 0)) else { return nil }
        return translation.width < 0 ? 1 : -1
    }

    func body(content: Content) -> some View {
        content
            .offset(x: reduceMotion ? 0 : (translation ?? 0))
            .animation(reduceMotion || translation != nil ? nil : .snappy(duration: 0.26), value: translation)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 8, coordinateSpace: .global)
                    .updating($translation) { value, drag, _ in
                        guard abs(value.translation.width) > abs(value.translation.height) * 1.2 else { return }
                        drag = value.translation.width
                    }
                    .onChanged { value in
                        if !gestureStarted && abs(value.translation.width) > abs(value.translation.height) * 1.2 {
                            gestureStarted = true
                            onInteraction(true)
                        }
                    }
                    .onEnded { value in
                        if let step = Self.step(translation: value.translation, predicted: value.predictedEndTranslation) {
                            onStep(step)
                        }
                        finishInteraction()
                    },
                including: enabled ? .all : .none
            )
            .onChange(of: translation != nil) { _, active in
                if !active { finishInteraction() }
            }
    }

    private func finishInteraction() {
        guard gestureStarted else { return }
        gestureStarted = false
        onInteraction(false)
    }
}
