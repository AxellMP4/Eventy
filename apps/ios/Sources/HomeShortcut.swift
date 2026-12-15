import UIKit
import Observation

enum HomeShortcut: String {
    case scan, pending, create, activity
}

@MainActor @Observable final class ShortcutInbox {
    static let shared = ShortcutInbox()
    var pending: HomeShortcut?
}

final class EventyDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let item = options.shortcutItem {
            ShortcutInbox.shared.pending = HomeShortcut(rawValue: item.type)
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = ShortcutSceneDelegate.self
        return configuration
    }
}

final class ShortcutSceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor item: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        let action = HomeShortcut(rawValue: item.type)
        ShortcutInbox.shared.pending = action
        completionHandler(action != nil)
    }
}
