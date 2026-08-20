import SwiftUI
import UIKit

/// Apple Pencil 스퀴즈/더블탭을 받아 게임 입력으로 전달하는 투명 뷰.
/// 스퀴즈는 Pencil Pro 전용, 더블탭은 Pencil 2세대 폴백.
struct PencilInputView: UIViewRepresentable {
    var onInput: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = true
        let interaction = UIPencilInteraction(delegate: context.coordinator)
        view.addInteraction(interaction)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onInput = onInput
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onInput: onInput)
    }

    final class Coordinator: NSObject, UIPencilInteractionDelegate {
        var onInput: () -> Void

        init(onInput: @escaping () -> Void) {
            self.onInput = onInput
        }

        func pencilInteraction(
            _ interaction: UIPencilInteraction,
            didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze
        ) {
            if squeeze.phase == .ended {
                onInput()
            }
        }

        func pencilInteraction(
            _ interaction: UIPencilInteraction,
            didReceiveTap tap: UIPencilInteraction.Tap
        ) {
            onInput()
        }
    }
}
