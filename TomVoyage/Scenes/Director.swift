import SpriteKit

/// Knows the window, and which scene comes next.
@MainActor
final class Director {
    static let shared = Director()

    private(set) weak var view: SKView?
    /// The visible area in game units: at least 720 up and 1150 across. Tall and very wide windows get bars.
    private(set) var size = CGSize(width: 1280, height: 720)
    private(set) var safe = (left: 0.0, right: 0.0, top: 0.0, bottom: 0.0)
    private var settle: DispatchWorkItem?

    func layout(_ view: SKView) {
        let b = view.bounds.size
        guard b.width > 10, b.height > 10 else { return }
        self.view = view
        let shape = min(max(b.width / b.height, 1.25), 2.4), height = max(720, 1150 / shape), unit = min(b.height / height, b.width / (height * shape))
        size = CGSize(width: height * shape, height: height)
        #if os(macOS)
        let pixels = view.window?.backingScaleFactor ?? 2
        #else
        let pixels = view.window?.screen.scale ?? view.traitCollection.displayScale
        let i = view.safeAreaInsets
        safe = (i.left / unit, i.right / unit, i.top / unit, i.bottom / unit)
        #endif
        guard let scene = view.scene as? PosterScene else {
            guard view.window != nil else { return }
            view.ignoresSiblingOrder = true
            view.preferredFramesPerSecond = 120
            Paint.shared.set(scale: unit * pixels)
            show(Debug.firstScene() ?? TitleScene(), now: true)
            return
        }
        guard abs(scene.size.width - size.width) > 0.5 || abs(scene.size.height - size.height) > 0.5 || abs(Paint.shared.scale - unit * pixels) > 0.02 else { return }
        // While the window is being dragged the old picture is stretched; it is painted afresh once it rests.
        settle?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let scene = self.view?.scene as? PosterScene else { return }
            Paint.shared.set(scale: unit * pixels)
            scene.size = self.size
            scene.rebuild()
        }
        settle = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    func show(_ scene: PosterScene, now: Bool = false) {
        guard let view else { return }
        scene.size = size
        scene.scaleMode = .aspectFit
        Controls.shared.letGo()
        if now { view.presentScene(scene) } else {
            let fade = SKTransition.fade(with: SKColor(Ink(0x10182f)), duration: 0.55)
            view.presentScene(scene, transition: fade)
        }
    }

    func play(_ level: Int) { show(PlayScene(Atlas.levels[level])) }

    /// The app is about to lose the screen.
    func interrupted() { (view?.scene as? PlayScene)?.pauseGame() }
}

extension SKColor {
    convenience init(_ i: Ink) { self.init(red: i.r, green: i.g, blue: i.b, alpha: i.a) }
}
