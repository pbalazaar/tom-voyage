import SpriteKit

#if os(macOS)
import AppKit

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    static func main() {
        let app = NSApplication.shared, delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720),
                              styleMask: Debug.quiet ? .borderless : [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Tom Voyage"
        window.contentMinSize = NSSize(width: 800, height: 450)
        window.collectionBehavior = .fullScreenPrimary
        window.backgroundColor = .black
        window.contentViewController = GameViewController()
        window.setContentSize(NSSize(width: 1280, height: 720))
        self.window = window
        NSApp.mainMenu = menu()
        Debug.typeKeys()
        Debug.tour()
        guard !Debug.quiet else { return window.orderFrontRegardless() }
        window.center()
        window.setFrameAutosaveName("game")
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func menu() -> NSMenu {
        let bar = NSMenu(), app = NSMenu(), view = NSMenu(title: "View")
        app.addItem(withTitle: "About Tom Voyage", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Tom Voyage", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "Quit Tom Voyage", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let full = view.addItem(withTitle: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        full.keyEquivalentModifierMask = [.command, .control]
        for m in [app, view] { bar.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = m }
        return bar
    }
}

final class GameViewController: NSViewController {
    private var keys: Any?

    override func loadView() { view = SKView(frame: NSRect(x: 0, y: 0, width: 1280, height: 720)) }

    override func viewDidAppear() {
        super.viewDidAppear()
        // Keys are read here, so that they work whatever has the focus and never beep.
        keys = keys ?? NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
            guard !event.modifierFlags.contains(.command), let found = GameViewController.keys(event.keyCode) else { return event }
            MainActor.assumeIsolated { if !event.isARepeat { for k in found { Controls.shared.press(k, event.type == .keyDown, from: .keys) } } }
            return nil
        }
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        Director.shared.layout(view as! SKView)
    }

    private static func keys(_ code: UInt16) -> [Controls.Key]? {
        switch code {
        case 123, 0: [.left]
        case 124, 2: [.right]
        case 126, 13: [.up]
        case 125, 1: [.down]
        case 49: [.jump, .confirm]
        case 6, 7: [.jump]
        case 36, 76: [.confirm]
        case 53, 35: [.back]
        default: nil
        }
    }
}

#else
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: scene)
        window?.rootViewController = GameViewController()
        window?.makeKeyAndVisible()
        Debug.tour()
    }

    func sceneWillResignActive(_ scene: UIScene) { Director.shared.interrupted() }
}

final class GameViewController: UIViewController {
    override func loadView() { view = SKView() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isMultipleTouchEnabled = true
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        Director.shared.layout(view as! SKView)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        becomeFirstResponder()
    }

    override var canBecomeFirstResponder: Bool { true }
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { traitCollection.userInterfaceIdiom == .pad ? .all : .landscape }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !press(presses, true) { super.pressesBegan(presses, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !press(presses, false) { super.pressesEnded(presses, with: event) }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if !press(presses, false) { super.pressesCancelled(presses, with: event) }
    }

    private func press(_ presses: Set<UIPress>, _ down: Bool) -> Bool {
        var used = false
        for p in presses {
            let keys: [Controls.Key]
            switch p.key?.keyCode {
            case .keyboardLeftArrow, .keyboardA: keys = [.left]
            case .keyboardRightArrow, .keyboardD: keys = [.right]
            case .keyboardUpArrow, .keyboardW: keys = [.up]
            case .keyboardDownArrow, .keyboardS: keys = [.down]
            case .keyboardSpacebar: keys = [.jump, .confirm]
            case .keyboardZ, .keyboardX: keys = [.jump]
            case .keyboardReturnOrEnter: keys = [.confirm]
            case .keyboardEscape, .keyboardP: keys = [.back]
            default: continue
            }
            used = true
            for k in keys { Controls.shared.press(k, down, from: .keys) }
        }
        return used
    }
}
#endif
