import AppKit

// What's playing in Spotify or Music. State arrives through the players' own distributed
// notifications (no permission needed); play/pause/next go through Apple Events (asks once).
final class NowPlaying {
    struct Track: Equatable {
        var source: String          // "Spotify" | "Music"
        var id: String
        var title: String
        var artist: String
        var playing: Bool
        var duration: Double         // seconds
        var position: Double         // seconds at `stamp`
        var stamp: Date
        var cover: CGImage? = nil    // small, for the island
        var currentPosition: Double { playing ? min(duration, position + Date().timeIntervalSince(stamp)) : position }
        static func == (a: Track, b: Track) -> Bool { a.id == b.id && a.playing == b.playing && a.title == b.title }
    }

    private(set) var track: Track?
    var onChange: ((Track?, _ newTrack: Bool) -> Void)?
    private var covers: [String: CGImage] = [:]

    func start() {
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(self, selector: #selector(spotify(_:)), name: NSNotification.Name("com.spotify.client.PlaybackStateChanged"), object: nil)
        dnc.addObserver(self, selector: #selector(music(_:)), name: NSNotification.Name("com.apple.Music.playerInfo"), object: nil)
        if NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").first != nil { querySpotify() }
    }

    @objc private func spotify(_ n: Notification) {
        let u = n.userInfo ?? [:]
        let state = u["Player State"] as? String ?? "Stopped"
        if state == "Stopped" { update(nil); return }
        let id = u["Track ID"] as? String ?? ""
        let t = Track(source: "Spotify", id: id, title: u["Name"] as? String ?? "", artist: u["Artist"] as? String ?? "",
                      playing: state == "Playing", duration: (u["Duration"] as? Double ?? 0) / 1000,
                      position: u["Playback Position"] as? Double ?? 0, stamp: Date())
        update(t)
    }

    @objc private func music(_ n: Notification) {
        let u = n.userInfo ?? [:]
        let state = u["Player State"] as? String ?? "Stopped"
        if state == "Stopped" { update(nil); return }
        let pid = (u["PersistentID"] as? NSNumber)?.stringValue ?? (u["Name"] as? String ?? "")
        let t = Track(source: "Music", id: "music:" + pid, title: u["Name"] as? String ?? "", artist: u["Artist"] as? String ?? "",
                      playing: state == "Playing", duration: (u["Total Time"] as? Double ?? 0) / 1000,
                      position: 0, stamp: Date())
        update(t)
    }

    private func update(_ t: Track?) {
        let isNew = t?.id != track?.id
        var t = t
        if let id = t?.id { t?.cover = covers[id] }
        track = t
        onChange?(t, isNew)
        if let t, t.cover == nil, t.source == "Spotify", t.id.hasPrefix("spotify:track:") { fetchCover(for: t.id) }
    }

    // ------------------------------------------------------------------ controls
    func playPause() { send("playpause") }
    func play() { send("play") }
    func next() { send("next track") }
    func previous() { send(track?.source == "Music" ? "back track" : "previous track") }

    /// A playlist, album, artist or track URI (from the favourites in the island's search).
    func play(uri: String) {
        let safe = uri.filter { $0.isLetter || $0.isNumber || $0 == ":" }
        AppleScript.run("tell application \"Spotify\" to play track \"\(safe)\"")
    }

    /// Opens Spotify's own search on the query; picking a result stays in Spotify.
    func search(_ q: String) {
        let enc = q.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? q
        if let url = URL(string: "spotify:search:\(enc)") { NSWorkspace.shared.open(url) }
    }

    private func send(_ cmd: String) {
        let app = track?.source ?? "Spotify"
        DispatchQueue.global(qos: .userInitiated).async {
            var err: NSDictionary?
            NSAppleScript(source: "tell application \"\(app)\" to \(cmd)")?.executeAndReturnError(&err)
        }
    }

    private func querySpotify() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let src = """
            tell application "Spotify"
              if player state is stopped then return ""
              set t to current track
              return (name of t) & "\\n" & (artist of t) & "\\n" & (id of t) & "\\n" & (duration of t) & "\\n" & (player position) & "\\n" & (player state as string)
            end tell
            """
            var err: NSDictionary?
            guard let out = NSAppleScript(source: src)?.executeAndReturnError(&err).stringValue, !out.isEmpty else { return }
            let f = out.components(separatedBy: "\n")
            guard f.count >= 6 else { return }
            let t = Track(source: "Spotify", id: f[2], title: f[0], artist: f[1], playing: f[5] == "playing",
                          duration: (Double(f[3]) ?? 0) / 1000, position: Double(f[4].replacingOccurrences(of: ",", with: ".")) ?? 0,
                          stamp: Date())
            DispatchQueue.main.async { self?.update(t) }
        }
    }

    // ------------------------------------------------------------------ the cover
    private func fetchCover(for id: String) {
        let trackID = id.replacingOccurrences(of: "spotify:track:", with: "")
        guard let url = URL(string: "https://open.spotify.com/oembed?url=https://open.spotify.com/track/\(trackID)") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data, let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let thumb = obj["thumbnail_url"] as? String, let turl = URL(string: thumb) else { return }
            URLSession.shared.dataTask(with: turl) { data, _, _ in
                guard let data, let img = NSImage(data: data), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil),
                      let small = NowPlaying.small(cg) else { return }
                DispatchQueue.main.async {
                    guard let self else { return }
                    if self.covers.count > 60 { self.covers = [:] }
                    self.covers[id] = small
                    if self.track?.id == id { self.track?.cover = small; self.onChange?(self.track, false) }
                }
            }.resume()
        }.resume()
    }

    /// The cover as it is, 160 pixels wide.
    static func small(_ img: CGImage, size n: Int = 160) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: n, height: n))
        return ctx.makeImage()
    }
}
