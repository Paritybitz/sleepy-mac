// Sleepy Mac: a small pixel creature in the menu bar. Click it to keep the Mac awake, click again to let it sleep.
import AppKit
import ServiceManagement

/// Two processes keep the Mac awake: caffeinate -dims, the command you would type, and Lid.hold() for a closed lid.
/// Both end if this app quits or crashes, so the Mac is never left awake by accident.
final class Caffeine {
    private var caffeinate: Process?, lid: Process?
    private var pipe: Pipe?                      // the lid process lets go when this closes
    var onUnexpectedEnd: () -> Void = {}
    var isOn: Bool { caffeinate?.isRunning ?? false }

    func start() -> Bool {
        if isOn { return true }
        let p = Pipe()
        guard let me = Bundle.main.executablePath, let l = launch(me, ["--lid"], input: p) else { return false }
        lid = l; pipe = p
        caffeinate = launch("/usr/bin/caffeinate", ["-dims", "-w", String(ProcessInfo.processInfo.processIdentifier)])
        if caffeinate == nil { stop(); return false }
        return true
    }

    func stop() {
        let c = caffeinate, l = lid
        caffeinate = nil; lid = nil
        c?.terminate()
        try? pipe?.fileHandleForWriting.close()
        pipe = nil
        l?.waitUntilExit()                       // a few milliseconds, so a quick second click cannot overlap
        Lid.ignore(false)
    }

    private func launch(_ path: String, _ arguments: [String], input: Pipe? = nil) -> Process? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = arguments
        if let input { p.standardInput = input }
        p.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async {
                guard let self, self.caffeinate === ended || self.lid === ended else { return }
                self.stop()
                self.onUnexpectedEnd()
            }
        }
        do { try p.run() } catch { return nil }
        return p
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let caffeine = Caffeine()
    private let item = NSStatusBar.system.statusItem(withLength: CGFloat(Pixels.width) + 8)
    private var timer: Timer?, frame = 0

    func applicationDidFinishLaunching(_ note: Notification) {
        item.autosaveName = "creature"
        if let b = item.button {
            b.imagePosition = .imageOnly
            b.imageScaling = .scaleNone
            b.target = self
            b.action = #selector(clicked)
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        caffeine.onUnexpectedEnd = { [weak self] in self?.show() }

        // No drawing while the screen sleeps, and none at all with Reduce Motion.
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [self] _ in timer?.invalidate() }
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [self] _ in show() }
        }
        show()
    }

    func applicationWillTerminate(_ note: Notification) { caffeine.stop() }

    /// Starts the loop that fits the current state.
    private func show() {
        let on = caffeine.isOn, frames = on ? Pixels.awake : Pixels.asleep
        frame = 0
        item.button?.image = frames[0]
        item.button?.toolTip = on ? "Your Mac stays awake" : "Your Mac can sleep"
        item.button?.setAccessibilityLabel(on ? "Your Mac stays awake. Click to let it sleep." : "Your Mac can sleep. Click to keep it awake.")
        timer?.invalidate()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
        let t = Timer(timeInterval: on ? 0.16 : 1.4, repeats: true) { [weak self] _ in
            guard let self else { return }
            frame = (frame + 1) % frames.count
            item.button?.image = frames[frame]
        }
        t.tolerance = on ? 0.02 : 0.2
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // MARK: Click = switch, right-click = menu.

    @objc private func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true { return openMenu() }
        if caffeine.isOn { caffeine.stop() } else if !caffeine.start() { NSSound.beep() }
        show()
    }
    private func openMenu() {
        let m = NSMenu()
        let login = m.addItem(withTitle: "Start at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        m.addItem(withTitle: "Quit Sleepy Mac", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        item.menu = m
        item.button?.performClick(nil)
        item.menu = nil                          // so the next left click switches again
    }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { NSSound.beep() }
    }
}

@main struct Main {
    static func main() {
        if CommandLine.arguments.dropFirst().first == "--lid" { Lid.hold() }
        Lid.ignore(false)                        // in case both processes were killed last time
        let app = NSApplication.shared, delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
