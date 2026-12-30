import AppKit
import WebKit

// `Guardia --snapshot <dir>` renders the island in each state and the hosted wallpaper to PNGs,
// so the native surfaces can be checked without screen-recording rights.
enum Snapshot {
    // GUARDIA_SNAPSHOT_TIME / _WEATHER pick the wallpaper's moment (default 16:30, clear)
    static var time: String { ProcessInfo.processInfo.environment["GUARDIA_SNAPSHOT_TIME"] ?? "16:30" }
    static var weather: String { ProcessInfo.processInfo.environment["GUARDIA_SNAPSHOT_WEATHER"] ?? "clear" }
    static func run(into dir: String, delegate: AppDelegate) {
        let out = URL(fileURLWithPath: dir)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let isl = delegate.island
        IslandRoot.still = true
        let fake = NowPlaying.Track(source: "Spotify", id: "x", title: "Sampai Jadi Debu", artist: "Banda Neira", playing: true,
                                    duration: 236, position: 81, stamp: Date(), art: nil, artHex: [])
        // files of nobody: what the search shows here is made up
        let home = NSHomeDirectory(), now = Date().timeIntervalSinceReferenceDate, ix = SearchIndex()
        ix.put(home, ["Documents", "Downloads", "Desktop", "Koding"].map { .init(name: $0, enters: true, modified: now) })
        ix.put(home + "/Documents", [.init(name: "TA", enters: true, modified: now), .init(name: "worksheet praktikum.docx", enters: false, modified: now - 3 * 86400)])
        ix.put(home + "/Documents/TA", [.init(name: "Laporan TA bab 3.docx", enters: false, modified: now - 86400), .init(name: "Laporan TA bab 2.docx", enters: false, modified: now - 9 * 86400)])
        ix.put(home + "/Downloads", [.init(name: "laporan praktikum.pdf", enters: false, modified: now - 18 * 86400), .init(name: "data laporan.xlsx", enters: false, modified: now - 40 * 86400)])
        ix.put(home + "/Desktop", [.init(name: "Laporan KP", enters: true, modified: now - 56 * 86400)])
        ix.put(home + "/Koding", [.init(name: "workshop-ui", enters: true, modified: now)])
        delegate.launcher.index = ix
        delegate.launcher.usage = Usage(file: FileManager.default.temporaryDirectory.appendingPathComponent("guardia-snapshot-usage.json"))
        let found = DispatchSemaphore(value: 0)
        delegate.apps.reload { found.signal() }
        while found.wait(timeout: .now()) != .success { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        delegate.launcher.apps = delegate.apps

        // each state on the grey of a window, so the black edge and its shadow can be seen
        func shot(_ name: String, _ p: IslandController.Preview = .init()) {
            guard let rep = isl.picture(p), let cg = rep.cgImage else { return }
            guard let ctx = CGContext(data: nil, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.setFillColor(NSColor(white: 0.62, alpha: 1).cgColor); ctx.fill(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            guard let img = ctx.makeImage() else { return }
            try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("island-\(name).png"))
        }
        // a pixel cover made from a generated gradient, to exercise the pixelation path
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        let g = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 256, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        g.setFillColor(NSColor.systemTeal.cgColor); g.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        g.setFillColor(NSColor.systemOrange.cgColor); g.fillEllipse(in: CGRect(x: 14, y: 30, width: 36, height: 36))
        g.setFillColor(NSColor.black.cgColor); g.fill(CGRect(x: 0, y: 0, width: 64, height: 18))
        var track = fake
        if let (pix, hex) = Pixelate.cover(g.makeImage()!, size: 16, colors: 6) { track.art = pix; track.artHex = hex }
        track.cover = Pixelate.small(g.makeImage()!)

        isl.nowPlaying = nil
        shot("status")
        shot("status-hover", .init(hover: true))
        isl.nowPlaying = track
        shot("status-music")
        shot("music", .init(hover: true))
        shot("home-music", .init(search: ""))
        delegate.focus.start(minutes: 25)
        shot("status-both")
        shot("home-both", .init(search: "", selected: 2))
        isl.nowPlaying = nil
        shot("status-timer")
        shot("timer", .init(hover: true))
        shot("home-timer", .init(search: ""))
        delegate.focus.stop()
        shot("home", .init(search: ""))
        shot("drop", .init(dropping: 2))
        shot("dragging", .init(search: "laporan", dragging: true))
        shot("search-files", .init(search: "laporan"))
        shot("search-mixed", .init(search: "wo"))
        shot("search-note", .init(search: "beli susu"))
        shot("search-timer", .init(search: "timer 10 masak"))
        shot("search-many", .init(search: "a", selected: 6))
        shot("search-music", .init(search: "putar sheila on 7"))
        shot("search-switches", .init(search: "maes"))
        for (name, list, text) in [("claude", Launcher.List.claude, ""), ("code", .code, ""), ("newfolder", .newFolder, "proyek-baru"), ("photos", .photos, ""), ("timer", .timer, ""),
                                   ("alarm", .alarm, ""), ("alarm-typed", .alarm, "7.30 bangun"), ("focus", .focus, ""), ("shelf", .shelf, "")] {
            shot("list-" + name, .init(search: text, list: list))
        }
        shot("notes", .init(notes: "# {kuning}besok\n- kirim {lingkar}revisi bab 3{/} {pink kecil}jam 9!\n- beli {biru tebal}kopi{/} dan {garis}gula\n- {hijau kotak}telpon ibu\nx bayar listrik\n{cetak besar}UTS {pink}JUMAT"))
        shot("notes-empty", .init(notes: ""))
        isl.ring(title: "Alarm 07.30", subtitle: "bangun", action: ("tunda 5 menit", {}), dismiss: {})
        shot("ring")
        isl.endRing()
        isl.showToast(icon: "tray", text: "2 file masuk Laci", expand: true); shot("toast")
        isl.showToast(icon: "plug", text: "Ngecas · 82%"); shot("status-toast")
        if ProcessInfo.processInfo.environment["GUARDIA_SNAPSHOT_ISLAND"] != nil { exit(0) }

        // the cats: one frame from each animation on paper, to check how the sheets are sliced
        let picks = [("idle", 0), ("walk", 6), ("tap", 1), ("purr", 3), ("sleep", 0), ("stretch", 5), ("dangle", 2), ("swipe", 3),
                     ("watch", 0), ("meow", 3), ("loaf", 6), ("startle", 2), ("bob", 2), ("flop", 0), ("hot", 1), ("stalk", 2),
                     ("bite", 2), ("beg", 3), ("eat", 2), ("groom", 1)]
        for (file, cat) in [("pet.png", delegate.pet), ("maestra.png", delegate.maestra)] {
            let cats = picks.compactMap { cat.snapshot($0.0, frame: $0.1) }
            guard let c0 = cats.first, let strip = CGContext(data: nil, width: c0.width * 10, height: c0.height * 2, bitsPerComponent: 8, bytesPerRow: 0,
                                                             space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
            strip.setFillColor(NSColor(srgbRed: 0xE9 / 255, green: 0xDF / 255, blue: 0xC8 / 255, alpha: 1).cgColor)
            strip.fill(CGRect(x: 0, y: 0, width: strip.width, height: strip.height))
            for (n, c) in cats.enumerated() { strip.draw(c, in: CGRect(x: (n % 10) * c0.width, y: (1 - n / 10) * c0.height, width: c0.width, height: c0.height)) }
            if let img = strip.makeImage() {
                try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent(file))
            }
        }
        // the balloons
        for (n, text) in ["meong! DESKTOP: giliranmu", "lapar…", "MEONG!"].enumerated() {
            if let img = Balloon.image(text) {
                try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("balloon\(n).png"))
            }
        }

        // the wallpaper, as WebKit renders it inside the app
        let cfg = WKWebViewConfiguration()
        let handler = ResourceScheme()
        cfg.setURLSchemeHandler(handler, forURLScheme: "guardia")
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 1440, height: 900), configuration: cfg)
        let win = NSWindow(contentRect: web.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        win.contentView = web
        win.setFrameOrigin(NSPoint(x: -3000, y: -3000))
        win.orderFrontRegardless()
        web.load(URLRequest(url: URL(string: "guardia://app/wallpaper/index.html?still=1&time=\(Snapshot.time)&demo=1&weather=\(Snapshot.weather)")!))
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            web.evaluateJavaScript("JSON.stringify(window.__guardia || null)") { res, err in
                try? "\(res ?? "nil") \(err.map { "\($0)" } ?? "")".write(to: out.appendingPathComponent("wallpaper-state.txt"), atomically: true, encoding: .utf8)
                web.takeSnapshot(with: nil) { img, _ in
                    if let img, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                        try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("wallpaper-webkit.png"))
                    }
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
