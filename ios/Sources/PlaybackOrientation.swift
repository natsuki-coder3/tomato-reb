import UIKit

/// The application supports portrait elsewhere and landscape while the full-screen player is open.
@MainActor
enum PlaybackOrientation {
    static var supported: UIInterfaceOrientationMask = .portrait

    static func setLandscape() { update(.landscape) }
    static func restorePortrait() { update(.portrait) }

    private static func update(_ orientations: UIInterfaceOrientationMask) {
        supported = orientations
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else { return }
        for window in scene.windows {
            var controller = window.rootViewController
            while let current = controller {
                current.setNeedsUpdateOfSupportedInterfaceOrientations()
                controller = current.presentedViewController
            }
        }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: orientations)) { _ in
            // A geometry request can be rejected by the system; playback remains usable.
        }
    }
}

final class YumeApplicationDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        PlaybackOrientation.supported
    }
}
