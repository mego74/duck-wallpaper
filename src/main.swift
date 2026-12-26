import AppKit
import SpriteKit
import ServiceManagement
import IOKit.ps

let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
let mine = support.appendingPathComponent("DuckWallpaper")
let wallStore = support.appendingPathComponent("com.apple.wallpaper/Store/Index.plist")
let wallBackup = mine.appendingPathComponent("previous-wallpaper.plist")

func savePNG(_ i: CGImage, _ u: URL) { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: u) }

/// Room layer, behind the desktop icons.
final class RoomWindow: NSWindow { override var canBecomeKey: Bool { false }; override var canBecomeMain: Bool { false } }
/// Duck layer, in front of the desktop icons. Never takes focus.
final class DuckPanel: NSPanel { override var canBecomeKey: Bool { false }; override var canBecomeMain: Bool { false } }
final class DuckView: SKView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) { (scene as? Game)?.click(convert(e.locationInWindow, from: nil)) }
    override func mouseUp(with e: NSEvent) { if let g = scene as? Game { g.caper.release(g, convert(e.locationInWindow, from: nil)) } }
    override func rightMouseDown(with e: NSEvent) { mouseDown(with: e) }
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var room: RoomWindow!, panel: DuckPanel!, view: DuckView!, game: Game!
    let icons = Icons()
    var alarm: NSPanel?
    var item: NSStatusItem!, hour = -1, onDesk = false, lastProbe = 0.0, frame = CGRect.zero, timer: Timer?
    var beat: Timer?, resting = false, screenOff = false, saving = false, away = 0.0, lastBeat = 0.0, lastPower = -100.0, movedAt = 0.0, lastMouse = CGPoint.zero

    func applicationDidFinishLaunching(_ n: Notification) {
        try? FileManager.default.createDirectory(at: mine, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: wallBackup.path) { try? FileManager.default.copyItem(at: wallStore, to: wallBackup) }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength); item.button?.title = "🦆"
        let m = NSMenu(); m.delegate = self; item.menu = m
        icons.restore()      // in case the last run ended mid-robbery
        build()
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(screens), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        nc.addObserver(self, selector: #selector(visibility), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        let ws = NSWorkspace.shared.notificationCenter
        for (n, off) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false), (NSWorkspace.sessionDidResignActiveNotification, true), (NSWorkspace.sessionDidBecomeActiveNotification, false)] {
            ws.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in self?.screenOff = off; self?.applyPause() } }
        beat = Timer.scheduledTimer(withTimeInterval: 0.33, repeats: true) { [weak self] _ in self?.heartbeat() }; beat?.tolerance = 0.1
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.paintRoom() }
    }
    func build() {
        guard let s = NSScreen.screens.first else { return }
        frame = s.frame; room?.orderOut(nil); panel?.orderOut(nil)
        let all: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        room = RoomWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        room.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow))); room.collectionBehavior = all; room.ignoresMouseEvents = true; room.isReleasedWhenClosed = false
        room.contentView!.wantsLayer = true; room.contentView!.layer!.contentsGravity = .resize
        panel = DuckPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1); panel.collectionBehavior = all; panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.ignoresMouseEvents = true
        view = DuckView(frame: CGRect(origin: .zero, size: frame.size)); view.allowsTransparency = true; view.preferredFramesPerSecond = 30; view.autoresizingMask = [.width, .height]; panel.contentView = view
        let g = Game(size: frame.size); g.score = UserDefaults.standard.integer(forKey: "score"); g.dockInset = s.visibleFrame.minY - s.frame.minY; g.setUp()
        g.onScore = { UserDefaults.standard.set($0, forKey: "score") }
        let alone = CommandLine.arguments.contains("--ignore-cursor")      // for watching a robbery undisturbed
        g.cursor = { [weak self] in alone ? (.zero, false) : self?.probe() ?? (.zero, false) }
        g.onHover = { [weak self] h in if let p = self?.panel, p.ignoresMouseEvents == h { p.ignoresMouseEvents = !h } }
        g.caper.load = { [weak self] f in self?.icons.load { l in f(l.map { ($0.0, P($0.1.x, g.size.height - $0.1.y)) }) } }
        g.caper.shove = { [weak self] n, a, b in let h = g.size.height; self?.icons.shove(n, from: P(a.x, h - a.y), to: P(b.x, h - b.y)) }
        g.caper.restore = { [weak self] in self?.icons.restore() }
        g.caper.alarm = { [weak self] in self?.showAlarm() }
        game = g; view.presentScene(g); hour = -1; paintRoom()
        room.orderFront(nil); panel.orderFront(nil)
    }
    /// Cursor in scene coordinates, and whether the desktop is the thing under it.
    func probe() -> (CGPoint, Bool) {
        let p = NSEvent.mouseLocation, now = CACurrentMediaTime()
        if now - lastProbe > 0.1 {
            lastProbe = now
            if p == lastMouse && now - lastFull < 1 { return (P(p.x - frame.minX, p.y - frame.minY), onDesk) }     // nothing moved, skip the window lookup
            if p != lastMouse { movedAt = now; if onDesk && view.preferredFramesPerSecond != 60 { view.preferredFramesPerSecond = 60 } }
            lastMouse = p; lastFull = now
            let n = NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0)
            var on = frame.contains(p) && n == panel.windowNumber
            if !on, frame.contains(p), let i = (CGWindowListCopyWindowInfo([.optionIncludingWindow], CGWindowID(max(0, n))) as? [[String: Any]])?.first, let l = i[kCGWindowLayer as String] as? Int { on = l <= Int(CGWindowLevelForKey(.desktopIconWindow)) }
            if on != onDesk { onDesk = on }
        }
        return (P(p.x - frame.minX, p.y - frame.minY), onDesk)
    }
    /// Drops over other windows for a few seconds. Clicks pass through it.
    func showAlarm() {
        alarm?.orderOut(nil)
        let z = CGSize(width: 560, height: 120), top = (NSScreen.screens.first?.visibleFrame.maxY ?? frame.maxY) - z.height - 14
        let a = NSPanel(contentRect: CGRect(x: frame.midX - z.width / 2, y: top, width: z.width, height: z.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        a.level = .floating; a.isOpaque = false; a.backgroundColor = .clear; a.hasShadow = true; a.ignoresMouseEvents = true; a.hidesOnDeactivate = false; a.isReleasedWhenClosed = false; a.collectionBehavior = [.canJoinAllSpaces, .stationary]
        let v = NSImageView(frame: CGRect(origin: .zero, size: z)); v.image = NSImage(cgImage: alarmImage(), size: z); a.contentView = v; alarm = a; a.orderFrontRegardless()
        var n = 0
        Timer.scheduledTimer(withTimeInterval: 0.28, repeats: true) { [weak self] t in n += 1; a.alphaValue = n < 8 && n % 2 == 1 ? 0.55 : 1; if n > 17 { t.invalidate(); a.orderOut(nil); if self?.alarm === a { self?.alarm = nil } } }
    }
    func applicationWillTerminate(_ n: Notification) { icons.restore(wait: true) }
    func paintRoom() {
        let h = Calendar.current.component(.hour, from: Date()); guard h != hour else { return }
        hour = h; game.setNight(h >= 20 || h < 6)
        room.contentView!.layer!.contents = roomImage(size: frame.size, hour: h, scale: NSScreen.screens.first?.backingScaleFactor ?? 2)
    }
    /// The real wallpaper becomes a still of the same room, so the menu bar and lock screen match.
    func setStill() {
        guard let s = NSScreen.screens.first else { return }
        let old = ((try? FileManager.default.contentsOfDirectory(at: mine, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "png" }
        let u = mine.appendingPathComponent("room-\(Int(Date().timeIntervalSince1970)).png")      // macOS caches by name
        savePNG(roomImage(size: s.frame.size, hour: 12, withProps: true), u)
        if (try? NSWorkspace.shared.setDesktopImageURL(u, for: s, options: [:])) != nil { old.forEach { try? FileManager.default.removeItem(at: $0) } }
    }
    @objc func screens() { if NSScreen.screens.first?.frame != frame { build() } else if let s = NSScreen.screens.first { game.dockInset = s.visibleFrame.minY - s.frame.minY } }
    var lastFull = 0.0
    /// Three times a second: picks the frame rate, and on battery stops drawing while you work elsewhere.
    func heartbeat() {
        let now = CACurrentMediaTime(), dt = min(1, now - lastBeat); lastBeat = now
        guard panel.occlusionState.contains(.visible), !screenOff else { return }
        if now - lastPower > 10 { lastPower = now
            let src = IOPSGetProvidingPowerSourceType(IOPSCopyPowerSourcesInfo().takeRetainedValue()).takeUnretainedValue() as String
            saving = src == kIOPMBatteryPowerKey || ProcessInfo.processInfo.isLowPowerModeEnabled || CommandLine.arguments.contains("--pretend-battery") }
        if CommandLine.arguments.contains("--stats"), Int(now) != Int(now - dt) { print("frames", game.frames, "asked", view.preferredFramesPerSecond, "resting", resting); fflush(stdout) }
        let desk = game.cursor().onDesktop
        if resting {
            let due = game.tick(CGFloat(dt))
            if desk || due || !saving { resting = false; away = 0; applyPause(); game.wakeAll() }
            return
        }
        away = desk || game.busy ? 0 : away + dt
        if saving && away > 20 { game.nap(); away = -1e9; DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in guard let s = self else { return }; s.away = 0; if !s.onDesk && !s.game.busy { s.resting = true; s.applyPause() } else { s.game.wakeAll() } } }
        let fps = desk ? (now - movedAt < 2 ? 60 : saving ? 20 : 30) : game.busy ? 30 : saving ? 15 : 20
        if view.preferredFramesPerSecond != fps { view.preferredFramesPerSecond = fps }
    }
    func applyPause() { let p = resting || screenOff || !panel.occlusionState.contains(.visible); if view.isPaused != p { view.isPaused = p }; if p { panel.ignoresMouseEvents = true } }
    /// Fully covered desktop: stop drawing.
    @objc func visibility() { if panel != nil { applyPause() } }

    func menuNeedsUpdate(_ m: NSMenu) {
        m.removeAllItems()
        func add(_ t: String, _ a: Selector?, _ on: Bool = false) { let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; i.state = on ? .on : .off; m.addItem(i) }
        add("Score: \(game.score)", nil); m.addItem(.separator())
        add("Release the Goose", #selector(gooseNow)); add("Release the Thief", #selector(thiefNow)); add("Disco", #selector(discoNow)); m.addItem(.separator())
        add("Sound", #selector(sound), !Sound.muted); add("Start at Login", #selector(login), SMAppService.mainApp.status == .enabled); m.addItem(.separator())
        add("Quit and Restore Old Wallpaper", #selector(restore))
    }
    @objc func gooseNow() { game.releaseGoose() }
    @objc func thiefNow() { game.caper.start(game) }
    @objc func discoNow() { game.disco() }
    @objc func sound() { Sound.muted.toggle() }
    @objc func login() {
        do { if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() } }
        catch { let a = NSAlert(error: error); NSApp.activate(ignoringOtherApps: true); a.runModal() }
    }
    @objc func restore() {
        if let d = try? Data(contentsOf: wallBackup) {
            try? d.write(to: wallStore); try? FileManager.default.removeItem(at: wallBackup)
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/killall"); p.arguments = ["WallpaperAgent"]; try? p.run(); p.waitUntilExit()
        }
        NSApp.terminate(nil)
    }
}

let args = CommandLine.arguments
if let i = args.firstIndex(of: "--selftest"), args.count > i + 1 { selfTest(URL(fileURLWithPath: args[i + 1])); exit(0) }
// Icon mover check: "crash" moves one icon and quits without restoring, "restore" puts the layout back.
if let i = args.firstIndex(of: "--icontest"), args.count > i + 1 {
    let ic = Icons()
    if args[i + 1] == "crash" { ic.load { l in guard let f = l.min(by: { $0.0 < $1.0 }) else { print("no icons"); exit(1) }
        ic.shove(f.0, from: f.1, to: CGPoint(x: f.1.x, y: f.1.y + (f.1.y < 450 ? 180 : -180))); DispatchQueue.main.asyncAfter(deadline: .now() + 4) { print("moved", f.0); exit(9) } }; RunLoop.main.run(until: Date() + 30) }
    ic.restore(wait: true); exit(0)
}
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = App()
app.delegate = delegate
if !UserDefaults.standard.bool(forKey: "stillSet") || args.contains("--set-still") {
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { delegate.setStill(); UserDefaults.standard.set(true, forKey: "stillSet") }
}
if args.contains("--thief") { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { delegate.thiefNow() } }
app.run()
