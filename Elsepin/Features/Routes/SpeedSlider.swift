import SwiftUI
import UIKit

struct SpeedSlider: View {
    @Binding var mph: Double
    let mode: TravelMode
    @EnvironmentObject private var preferences: SessionPreferences

    var body: some View {
        Slider(value: Binding(
            get: { preferences.speedUnit.value(fromMPH: mph) },
            set: { mph = preferences.speedUnit.selectedMPH($0, mode: mode) }
        ), in: preferences.speedUnit.range(for: mode))
        .background { EdgeBackNavigationPolicy().allowsHitTesting(false) }
        .accessibilityIdentifier("movement.speedSlider")
        .accessibilityLabel("\(mode.title) speed in \(preferences.speedUnit.spokenName)")
        .accessibilityValue(preferences.speedUnit.formatted(mph: mph))
        .accessibilityAdjustableAction { direction in
            let step = mode == .walk || mode == .run ? 0.1 : 1.0
            let current = preferences.speedUnit.value(fromMPH: mph)
            switch direction {
            case .increment: mph = preferences.speedUnit.selectedMPH(current + step, mode: mode)
            case .decrement: mph = preferences.speedUnit.selectedMPH(current - step, mode: mode)
            @unknown default: break
            }
        }
    }
}

/// On iOS 26, UIKit installs a separate full-content Back recognizer. Leave
/// the native leading-edge recognizer and sheet presentation gestures alone.
private struct EdgeBackNavigationPolicy: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.useLeadingEdgeBack()
    }

    final class Controller: UIViewController {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            useLeadingEdgeBack()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            useLeadingEdgeBack()
        }

        func useLeadingEdgeBack() {
            if #available(iOS 26.0, *) {
                navigationController?.interactiveContentPopGestureRecognizer?.isEnabled = false
            }
        }
    }
}
