import Foundation

func matchTests() {
    let s = { (q: String, n: String) in Match.score(q, n, loose: true) ?? -1 }
    check(s("word", "Word") > s("word", "WordPad"), "the whole name beats its beginning")
    check(s("lap", "Laporan.docx") > s("lap", "Draf Laporan.docx"), "the beginning beats a later word")
    check(s("lap", "Draf Laporan.docx") > s("lap", "overlap.png"), "a word's beginning beats the inside")
    check(s("lap", "overlap.png") > s("lpr", "Laporan.docx"), "the inside beats letters in order")
    check(s("vsc", "Visual Studio Code") > 40, "initials")
    check(s("spfy", "Spotify") > 0, "letters in order")
    check(Match.score("spfy", "Spotify") == nil, "not letters in order unless loose")
    check(Match.score("lap xyz", "Laporan.docx") == nil, "every word must fit")
    check(Match.score("laporan ta", "Laporan bab 3.docx", folder: "Documents TA") != nil, "a later word may fit the folder")
    check(Match.score("ta", "Laporan bab 3.docx", folder: "Documents TA") == nil, "the first word may not")
    check(Match.score("resume", "Résumé.pdf") != nil, "accents don't matter")
    check(Match.score("LAPORAN", "laporan.pdf") != nil, "case doesn't matter")
    check(Match.score("", "x") == nil && Match.score("a", "") == nil, "nothing typed, or no name")
}

func indexTests() {
    let fm = FileManager.default, home = scratch.appendingPathComponent("home").path
    func file(_ p: String) { let f = home + "/" + p; try! fm.createDirectory(atPath: (f as NSString).deletingLastPathComponent, withIntermediateDirectories: true); fm.createFile(atPath: f, contents: Data()) }
    for p in ["Documents/TA/Laporan bab 3.docx", "Documents/laporan lama.pdf", "Koding/web/package.json", "Koding/web/node_modules/laporan/x.js",
              "Koding/web/build/laporan.html", "Koding/arsip/build/laporan.txt", "Koding/web/src/main.js", "Library/laporan.db", ".cache/laporan",
              "Movies/CapCut/User Data/Cache/laporan.bin", "Tools/Laporan.app/Contents/laporan.plist", "go/pkg/mod/laporan.go", "Desktop/~$laporan.docx", "Music/GarageBand/laporan.band", "Movies/TV/laporan.mov"] { file(p) }
    let ix = SearchIndex(home: home)
    check(ix.scan(home), "the home folder reads")
    let paths = { (q: String) in Set(ix.find(q, limit: 50).map { String($0.path.dropFirst(home.count + 1)) }) }
    equal(paths("laporan"), ["Documents/TA/Laporan bab 3.docx", "Documents/laporan lama.pdf", "Koding/arsip/build/laporan.txt", "Tools/Laporan.app"], "what is found and what is left out")
    equal(ix.find("laporan ta").first?.name, "Laporan bab 3.docx", "the folder decides between two")
    equal(ix.find("web").first?.kind, .folder, "folders are found")

    // changes: one folder read again
    file("Documents/laporan baru.docx")
    try! fm.removeItem(atPath: home + "/Documents/laporan lama.pdf")
    try! fm.moveItem(atPath: home + "/Documents/TA", toPath: home + "/Documents/Skripsi")
    ix.scan(home + "/Documents", deep: false)
    equal(Set(paths("laporan").filter { $0.hasPrefix("Documents") }), ["Documents/laporan baru.docx", "Documents/Skripsi/Laporan bab 3.docx"], "added, removed, and a renamed folder")
    try! fm.removeItem(atPath: home + "/Documents")
    ix.scan(home, deep: false)
    check(paths("laporan").allSatisfy { !$0.hasPrefix("Documents") }, "a removed folder takes its files along")
    check(!ix.scan(home + "/nowhere"), "a folder that can't be read says so")
    file("Koding/web/build/laporan baru.html"); ix.changed(home + "/Koding/web/build", below: false)
    check(!paths("laporan baru").contains("Koding/web/build/laporan baru.html"), "a change in a folder that is left out stays out")
    file("Koding/arsip/2026/laporan kp.txt"); ix.changed(home + "/Koding/arsip", below: false)
    check(paths("laporan kp") == ["Koding/arsip/2026/laporan kp.txt"], "a new folder is entered")
    file("Koding/arsip/2026/01/laporan jan.txt"); ix.changed(home + "/Koding/arsip/2026/01", below: true)
    check(paths("laporan jan") == ["Koding/arsip/2026/01/laporan jan.txt"], "a lost event reads again from the nearest known folder")

    check(ix.ignores(home + "/Library/x") && ix.ignores(home + "/a/node_modules/b") && ix.ignores("/tmp/x"), "events that don't matter")
    check(!ix.ignores(home + "/Documents/x"), "events that do")

    // a folder macOS hasn't opened yet: left alone by every way in, read once it is open
    file("Downloads/kwitansi.pdf"); file("Downloads/lama/kwitansi 2.pdf")
    ix.hold(home + "/Downloads")
    ix.scan(home); ix.changed(home, below: false); ix.changed(home + "/Downloads/lama", below: true); ix.changed(home + "/Downloads", below: false)
    check(paths("kwitansi").isEmpty && !ix.knows(home + "/Downloads"), "a held folder is not touched")
    ix.release(home + "/Downloads"); ix.changed(home, below: false)
    equal(paths("kwitansi"), ["Downloads/kwitansi.pdf", "Downloads/lama/kwitansi 2.pdf"], "and read after it is released")

    file("Tools/Chrome Apps.localized/x.txt"); ix.scan(home)
    equal(ix.find("chrome apps").first?.name, "Chrome Apps", "the name Finder shows")

    // usage lifts an equal one
    file("a/nota satu.txt"); file("a/nota dua.txt"); ix.scan(home)
    let lifted = home + "/a/nota satu.txt"
    equal(ix.find("nota", boosts: [lifted: 10]).first?.path, lifted, "opened often comes first")

    // speed: 60 000 names in 300 folders
    let words = ["laporan", "foto", "kuliah", "tugas", "invoice", "slide", "data", "musik", "rapat", "desain"], bx = SearchIndex(home: "/h")
    for d in 0..<300 {
        bx.put("/h/map \(d)", (0..<200).map { .init(name: "\(words[(d + $0) % 10]) \(words[($0 / 10) % 10]) \($0).txt", enters: false, modified: Double(d * 1000 + $0)) })
    }
    equal(bx.count, 60_000, "everything counted")
    let used = "/h/map 7/foto kuliah 24.txt"
    equal(bx.find("f", limit: 3, boosts: [used: 24]).first?.path, used, "a common letter does not crowd out what was opened before")
    var worst = 0.0
    for q in ["l", "la", "lap", "laporan ku", "zzz", "a", "t x t"] { _ = bx.find(q); worst = max(worst, bx.lastSearchMs) }
    print("   60 000 names: \(String(format: "%.1f", worst)) ms at most")
    check(worst < 30, "under 30 ms")
}

func notesTests() {
    let f = scratch.appendingPathComponent("notes/notes.txt"), read = { (u: URL) in try? String(contentsOf: u, encoding: .utf8) }
    let n = Notes(file: f)
    n.set("- beli kopi"); n.flush()
    equal(read(f), "- beli kopi", "written on closing")
    equal(Notes(file: f).text, "- beli kopi", "and read again")
    n.set(""); n.flush()
    equal(read(f), "", "emptied")
    equal(read(n.previous), "- beli kopi", "what was there is kept")
    n.set(" "); n.flush()
    equal(read(n.previous), "- beli kopi", "an empty page doesn't replace it")
}

func usageTests() {
    let f = scratch.appendingPathComponent("usage.json"), now = Date()
    let u = Usage(file: f)
    equal(u.boost("a"), 0, "never opened")
    u.used("a", now: now)
    let once = u.boost("a", now: now)
    check(once > 5 && once < 24, "opened once")
    u.used("a", now: now); u.used("a", now: now); u.used("file:/x", now: now)
    equal(Array(u.boosts(prefix: "file:", now: now).keys), ["/x"], "the opened files, by path")
    check(u.boost("a", now: now) > once, "more often, more")
    check(u.boost("a", now: now.addingTimeInterval(Usage.halfLife * 2)) < u.boost("a", now: now) * 0.55, "it fades")
    equal(Usage(file: f).top(1, now: now), ["a"], "kept in the file")
    try! Data("not json".utf8).write(to: f)
    equal(Usage(file: f).boost("a"), 0, "a broken file starts empty")
}

func keyTests() {
    typealias K = IslandKeys
    let act = { (key: UInt16, chars: String, cmd: Bool, c: K.Context) in K.action(key: key, chars: chars, command: cmd, c) }
    let file = K.Context(file: true, typed: true), row = K.Context(typed: true), tiles = K.Context(tiles: true)
    equal(act(K.return, "\r", false, file), .run, "↵ opens")
    equal(act(K.return, "\r", true, file), .openWith, "⌘↵ opens with")
    equal(act(K.return, "\r", true, row), .run, "⌘↵ on a plain row runs it")
    equal(act(K.return, "\r", true, K.Context(alt: true)), .openWith, "⌘↵ on a row with something else")
    equal(act(8, "c", true, file), .copyPath, "⌘C copies the path")
    equal(act(8, "c", true, K.Context(file: true, textSelected: true)), .edit(.copy), "⌘C copies selected text")
    equal(act(8, "c", true, row), .edit(.copy), "⌘C on a command")
    equal(act(9, "v", true, row), .edit(.paste), "⌘V")
    equal(act(37, "l", true, file), .toShelf, "⌘L")
    equal(act(15, "r", true, file), .reveal, "⌘R")
    equal(act(15, "r", true, row), nil, "⌘R means nothing on a command")
    equal(act(45, "n", true, row), .quickNote, "⌘N")
    equal(act(45, "n", true, tiles), nil, "⌘N with nothing typed")
    equal(act(K.esc, "", false, row), .back, "Esc")
    equal(act(K.down, "", false, row), .move(1), "↓ in rows")
    equal(act(K.down, "", false, tiles), .move(4), "↓ in tiles")
    equal(act(K.left, "", false, tiles), .move(-1), "← in tiles")
    equal(act(K.left, "", false, row), nil, "← stays with the text")
    equal(act(0, "a", false, row), nil, "letters are typed")
    equal(act(K.return, "\r", false, K.Context(composing: true)), nil, "nothing while composing")
    equal(act(K.return, "\r", false, K.Context(notes: true)), nil, "↵ in the notes is a new line")
    equal(act(K.esc, "", false, K.Context(notes: true)), .back, "Esc leaves the notes")
    equal(K.moved(0, by: -1, count: 5), 0, "stops at the top")
    equal(K.moved(4, by: 1, count: 5), 4, "stops at the end")
    equal(K.moved(6, by: 4, count: 8), 6, "no tile below")
    equal(K.moved(1, by: 4, count: 8), 5, "one row down")
    equal(K.moved(3, by: 1, count: 0), 0, "nothing there")
}
