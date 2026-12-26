// Moves desktop icons through Finder. Only positions change, never files.
// The layout is saved to disk before the first move and restored from there, even after a crash.
import AppKit

final class Icons {
    private let save = mine.appendingPathComponent("icon-layout.json"), q = DispatchQueue(label: "icons")
    private var layout: [String: [Int]] = [:]
    private(set) var allowed = true

    private func osa(_ script: String, _ args: [String]) -> String? {
        let p = Process(), o = Pipe(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript"); p.arguments = ["-e", script] + args; p.standardOutput = o; p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let d = o.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        return p.terminationStatus == 0 ? String(data: d, encoding: .utf8) : nil
    }
    /// Reads and saves the layout. Empty if Finder refuses.
    func load(_ done: @escaping ([(String, CGPoint)]) -> Void) {
        q.async { [self] in
            restoreNow()          // never save a layout that is already messed up
            let out = osa("""
            tell application "Finder"
                set o to ""
                repeat with i in (get items of desktop)
                    set p to desktop position of i
                    set o to o & (item 1 of p) & tab & (item 2 of p) & tab & (name of i) & linefeed
                end repeat
                return o
            end tell
            """, [])
            allowed = out != nil; layout = [:]
            for l in (out ?? "").split(separator: "\n") { let f = l.split(separator: "\t", maxSplits: 2).map(String.init); if f.count == 3, let x = Int(f[0]), let y = Int(f[1]) { layout[f[2]] = [x, y] } }
            // No saved copy, no mischief.
            if !layout.isEmpty { do { try JSONEncoder().encode(layout).write(to: save, options: .atomic) } catch { layout = [:] } }
            let r = layout.map { ($0.key, CGPoint(x: $0.value[0], y: $0.value[1])) }
            DispatchQueue.main.async { done(r) }
        }
    }
    func shove(_ name: String, from a: CGPoint, to b: CGPoint) {
        q.async { [self] in
            guard FileManager.default.fileExists(atPath: save.path) else { return }
            _ = osa("""
            on run a
                set x to (item 2 of a) as integer
                set y0 to (item 3 of a) as integer
                set y1 to (item 4 of a) as integer
                repeat with k from 1 to 6
                    tell application "Finder" to set desktop position of item (item 1 of a) of desktop to {x, y0 + ((y1 - y0) * k) div 6}
                    delay 0.03
                end repeat
            end run
            """, [name, "\(Int(a.x))", "\(Int(a.y))", "\(Int(b.y))"])
        }
    }
    func restore(wait: Bool = false) { if wait { q.sync { restoreNow() } } else { q.async { self.restoreNow() } } }
    private func restoreNow() {
        guard let d = try? Data(contentsOf: save), let l = try? JSONDecoder().decode([String: [Int]].self, from: d) else { return }
        let r = osa("""
        on run a
            repeat with k from 1 to (count of a) by 3
                try
                    tell application "Finder" to set desktop position of item (item k of a) of desktop to {(item (k + 1) of a) as integer, (item (k + 2) of a) as integer}
                end try
            end repeat
            tell application "Finder" to return name
        end run
        """, l.flatMap { [$0.key, "\($0.value[0])", "\($0.value[1])"] })
        if r != nil { try? FileManager.default.removeItem(at: save) }     // keep the copy if Finder did not answer
    }
}
