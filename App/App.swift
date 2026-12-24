// Sleepy Mac: a small creature on the desktop. Click it to keep the Mac awake, click again to let it sleep.
import AppKit
import SceneKit
import ServiceManagement

/// Runs the same command you would type: caffeinate -dims.
/// "-w" ends it if this app quits or crashes, so the Mac is never left awake by accident.
final class Caffeine {
    private var process: Process?
    var onUnexpectedEnd: () -> Void = {}
    var isOn: Bool { process?.isRunning ?? false }

    func start() -> Bool {
        if isOn { return true }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        p.arguments = ["-dims", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        p.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async {
                guard let self, self.process === ended else { return }
                self.process = nil
                self.onUnexpectedEnd()
            }
        }
        do { try p.run() } catch { return false }
        process = p
        return true
    }

    func stop() {
        let p = process
        process = nil
        p?.terminate()
    }
}

final class CreatureView: NSView, SCNSceneRendererDelegate {
    static let side: CGFloat = 220
    private let caffeine = Caffeine()
    private let sceneView: SCNView
    private let awake = AwakeScene(), asleep = AsleepScene()
    private let iris = CAShapeLayer()
    private var showsAwake = false, switching = false
    private var grab: NSPoint?, dragged = false

    override init(frame: NSRect) {
        sceneView = SCNView(frame: NSRect(origin: .zero, size: frame.size), options: nil)
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 26
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        sceneView.antialiasingMode = .multisampling4X
        sceneView.preferredFramesPerSecond = 30
        sceneView.rendersContinuously = true
        sceneView.delegate = self
        addSubview(sceneView)

        let cover = NSView(frame: bounds)
        cover.wantsLayer = true
        iris.frame = bounds
        iris.fillRule = .evenOdd
        iris.fillColor = rgb(0x2B2A33).cgColor
        iris.path = ring(1)
        cover.layer?.addSublayer(iris)
        addSubview(cover)

        caffeine.onUnexpectedEnd = { [weak self] in self?.show(awake: false) }
        display(awake: false)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        awake.scene === renderer.scene ? awake.update(time) : asleep.update(time)
    }

    var isPlaying: Bool {
        get { sceneView.isPlaying }
        set { sceneView.isPlaying = newValue; sceneView.rendersContinuously = newValue }
    }

    func toggle() {
        if switching { return }
        if caffeine.isOn { caffeine.stop() } else if !caffeine.start() { NSSound.beep() }
        show(awake: caffeine.isOn)
    }
    func quit() { caffeine.stop() }

    // MARK: Scene change: a circle closes, then opens on the other scene.

    private func ring(_ open: CGFloat) -> CGPath {
        let r = bounds.width * 0.75 * open, p = CGMutablePath()
        p.addRect(bounds.insetBy(dx: -2, dy: -2))
        p.addEllipse(in: CGRect(x: bounds.midX - r, y: bounds.midY - r, width: 2 * r, height: 2 * r))
        return p
    }
    private func move(from a: CGFloat, to b: CGFloat, _ time: Double, then: @escaping () -> Void) {
        CATransaction.begin()
        CATransaction.setCompletionBlock(then)
        let m = CABasicAnimation(keyPath: "path")
        m.fromValue = ring(a); m.toValue = ring(b); m.duration = time
        m.timingFunction = CAMediaTimingFunction(name: b < a ? .easeIn : .easeOut)
        iris.path = ring(b)
        iris.add(m, forKey: "path")
        CATransaction.commit()
    }
    private func show(awake on: Bool) {
        if switching || on == showsAwake { return }
        switching = true
        move(from: 1, to: 0.001, 0.28) { [self] in
            display(awake: on)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [self] in
                move(from: 0.001, to: 1, 0.36) { [self] in
                    switching = false
                    if caffeine.isOn != showsAwake { show(awake: caffeine.isOn) }
                }
            }
        }
    }
    private func display(awake on: Bool) {
        showsAwake = on
        let s: LoopScene = on ? awake : asleep
        sceneView.scene = s.scene
        sceneView.pointOfView = s.camera
        setAccessibilityLabel(on ? "Your Mac stays awake. Click to let it sleep." : "Your Mac can sleep. Click to keep it awake.")
    }

    // MARK: Mouse: click = switch, drag = move, right-click = menu.

    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func accessibilityPerformPress() -> Bool { toggle(); return true }

    override func mouseDown(with event: NSEvent) { grab = event.locationInWindow; dragged = false }
    override func mouseDragged(with event: NSEvent) {
        guard let grab, let window else { return }
        let p = event.locationInWindow
        if !dragged && hypot(p.x - grab.x, p.y - grab.y) < 4 { return }
        dragged = true
        window.setFrameOrigin(NSPoint(x: window.frame.minX + p.x - grab.x, y: window.frame.minY + p.y - grab.y))
    }
    override func mouseUp(with event: NSEvent) {
        if grab != nil && !dragged { toggle() }
        grab = nil
    }
    override func menu(for event: NSEvent) -> NSMenu? {
        let m = NSMenu()
        let login = m.addItem(withTitle: "Start at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        m.addItem(withTitle: "Quit Sleepy Mac", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        return m
    }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSSound.beep() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panel: NSPanel!, creature: CreatureView!

    func applicationDidFinishLaunching(_ note: Notification) {
        let side = CreatureView.side
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: side, height: side),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        creature = CreatureView(frame: NSRect(x: 0, y: 0, width: side, height: side))
        panel.contentView = creature
        if !panel.setFrameUsingName("creature") { goHome() }
        panel.setFrameAutosaveName("creature")
        keepOnScreen()
        panel.orderFrontRegardless()

        // No drawing while windows cover it.
        let center = NotificationCenter.default
        center.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: panel, queue: .main) { [self] _ in
            creature.isPlaying = panel.occlusionState.contains(.visible)
        }
        center.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [self] _ in
            keepOnScreen()
        }
        creature.isPlaying = true
    }

    func applicationWillTerminate(_ note: Notification) { creature.quit() }

    private func goHome() {
        guard let v = NSScreen.main?.visibleFrame else { return }
        panel.setFrameOrigin(NSPoint(x: v.maxX - panel.frame.width - 24, y: v.minY + 24))
    }
    private func keepOnScreen() {
        let shown = NSScreen.screens.contains { s in
            let i = s.visibleFrame.intersection(panel.frame)
            return i.width > 60 && i.height > 60
        }
        if !shown { goHome() }
    }
}

@main struct Main {
    static func main() {
        let app = NSApplication.shared, delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
