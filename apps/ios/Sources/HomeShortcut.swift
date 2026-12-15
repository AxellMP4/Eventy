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
        #if DEBUG && targetEnvironment(simulator)
        // Exercise the installed shortcut declarations without automating SpringBoard.
        if options.shortcutItem == nil, CommandLine.arguments.contains("-eventy-demo"),
                let requested = ProcessInfo.processInfo.environment["EVENTY_TEST_SHORTCUT"],
                let items = Bundle.main.object(forInfoDictionaryKey:"UIApplicationShortcutItems") as? [[String:Any]],
                items.contains(where: { $0["UIApplicationShortcutItemType"] as? String == requested }) {
            ShortcutInbox.shared.pending = HomeShortcut(rawValue:requested)
        }
        #endif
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
