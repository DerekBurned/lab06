import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        self.window = window

        // Show splash first
        window.rootViewController = LaunchViewController()
        window.makeKeyAndVisible()

        // Transition to the main navigation stack after 2 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            let searchVC = SearchViewController()
            let navController = UINavigationController(rootViewController: searchVC)

            // Appearance
            let appearance = UINavigationBarAppearance()
            appearance.configureWithOpaqueBackground()
            navController.navigationBar.standardAppearance   = appearance
            navController.navigationBar.scrollEdgeAppearance = appearance
            navController.navigationBar.compactAppearance    = appearance

            // Animate the transition
            UIView.transition(
                with: window,
                duration: 0.5,
                options: .transitionCrossDissolve,
                animations: { window.rootViewController = navController }
            )
        }
    }
}
