import Foundation

private func text(_ u: URL) -> String? { try? String(contentsOf: u, encoding: .utf8) }
private func names(_ s: [Stickies.Sticky]) -> [String] { s.map(\.name) }

func stickyTests() {
    let fm = FileManager.default, base = scratch.appendingPathComponent("board"), old = scratch.appendingPathComponent("old.txt")
    let dir = { (n: String) in base.appendingPathComponent(n) }
    // the old page becomes the first sticky, and stays where it was
    try! "- beli kopi\nx bayar listrik".write(to: old, atomically: true, encoding: .utf8)
    var b = Stickies(dir: dir("a"), old: old)
    equal(b.all.map(\.text), ["# Catatan\n- beli kopi\nx bayar listrik"], "the old notes are the first sticky")
    equal(text(old), "- beli kopi\nx bayar listrik", "the old file is kept")
    b.remove(b.all[0].id)
    equal(Stickies(dir: dir("a"), old: old).all.count, 0, "and it doesn't come back once it was removed")
    try! " \n".write(to: old, atomically: true, encoding: .utf8)
    check(Stickies(dir: dir("b"), old: old).all.isEmpty, "empty old notes: an empty board")
    check(!fm.fileExists(atPath: dir("b").path), "looking at an empty board writes nothing")
    check(Stickies(dir: dir("c"), old: dir("nowhere")).all.isEmpty, "no old notes at all")

    // add, write, colour, order
    b = Stickies(dir: dir("d"), old: nil)
    var words: [Bool] = []
    b.onChange = { words.append($0) }
    let kuliah = b.add("# Kuliah\n- revisi"), kerja = b.add("# Kerja"), wifi = b.add("wifi kos: melati"), ibu = b.add("# telpon ibu")
    equal(names(b.all), ["Kuliah", "Kerja", "wifi kos: melati", "telpon ibu"], "a new one goes last; a short one is all title")
    equal(Set([kuliah, kerja, wifi, ibu].map(\.colour)).count, 4, "colours take turns")
    b.set(kuliah.id, text: "# Kuliah\n- revisi\n- logbook")
    equal(words, [false, false, false, false, true], "writing is told apart from the rest")
    b.set(kerja.id, colour: "pink"); b.set(kerja.id, colour: "ungu")
    b.move(kerja.id, to: 0); b.move(wifi.id, to: 0); b.move(wifi.id, to: 9)
    equal(names(b.all), ["Kerja", "Kuliah", "telpon ibu", "wifi kos: melati"], "moved, never past the end")
    b.flush()
    b = Stickies(dir: dir("d"), old: nil)
    equal(names(b.all), ["Kerja", "Kuliah", "telpon ibu", "wifi kos: melati"], "the order is kept")
    equal(b[kerja.id]?.colour, "pink", "the colour is kept, one that doesn't exist isn't taken")
    equal(b[kuliah.id]?.text, "# Kuliah\n- revisi\n- logbook", "the words are kept")

    // ticking
    b.tick(kuliah.id, line: 1); equal(b[kuliah.id]?.text, "# Kuliah\nx revisi\n- logbook", "ticked")
    b.tick(kuliah.id, line: 1); b.tick(kuliah.id, line: 0); b.tick(kuliah.id, line: 7)
    equal(b[kuliah.id]?.text, "# Kuliah\n- revisi\n- logbook", "and not any more; the title has no box")

    // away and back
    b.set(kuliah.id, text: "# Kuliah\n- revisi\n- logbook\n- sidang")
    b.remove(kuliah.id)
    equal(text(dir("d").appendingPathComponent("dibuang/\(kuliah.id).txt")), "# Kuliah\n- revisi\n- logbook\n- sidang", "removed: its last words are in dibuang")
    equal(names(Stickies(dir: dir("d"), old: nil).all), ["Kerja", "telpon ibu", "wifi kos: melati"], "gone after a restart")
    b.putBack()
    equal(names(b.all), ["Kerja", "Kuliah", "telpon ibu", "wifi kos: melati"], "put back where it was")
    equal(names(Stickies(dir: dir("d"), old: nil).all), names(b.all), "for good")
    check(b.putBack() == nil, "only once")
    check(Stickies.Sticky(id: "1", colour: "pink", text: "# \n- \n{tebal}{/}").blank, "a title without words and an empty point: blank")
    let empty = b.add()
    b.remove(empty.id)
    check(b.canPutBack == nil && !fm.fileExists(atPath: dir("d").appendingPathComponent("dibuang/\(empty.id).txt").path), "an empty one leaves nothing behind")
    let again = b.add("# baru")
    check(![kuliah, kerja, wifi, ibu, empty].map(\.id).contains(again.id), "a number is never used twice")

    // the list is lost: the words are not
    try! "{ rusak".write(to: dir("d").appendingPathComponent("board.json"), atomically: true, encoding: .utf8)
    b = Stickies(dir: dir("d"), old: nil)
    equal(Set(names(b.all)), ["Kerja", "Kuliah", "telpon ibu", "wifi kos: melati", "baru"], "a damaged board.json loses no note")
    let one = b.add("# Satu")
    check(Set(b.all.map(\.id)).count == 6 && one.name == "Satu", "numbers go on after that")

    // a board from when there were two kinds
    let e = dir("e")
    try! fm.createDirectory(at: e, withIntermediateDirectories: true)
    try! "# Kuliah\n- revisi".write(to: e.appendingPathComponent("1.txt"), atomically: true, encoding: .utf8)
    try! "wifi kos:\nmelati".write(to: e.appendingPathComponent("2.txt"), atomically: true, encoding: .utf8)
    try! #"{"next":3,"stickies":[{"id":"2","colour":"pink","quick":true},{"id":"1","colour":"biru","quick":false}]}"#.write(to: e.appendingPathComponent("board.json"), atomically: true, encoding: .utf8)
    b = Stickies(dir: e, old: nil)
    equal(b.all.map { "\($0.id) \($0.colour) \($0.name)" }, ["2 pink wifi kos:", "1 biru Kuliah"], "is read as it is")
}

func lineTests() {
    let t = "# Kuliah\n- revisi {lingkar}bab 3{/}\nx baca\n[ ] slide\n[x] daftar\nhari jumat\n# Ujian\n-5 derajat"
    equal(NoteLines.parse(t).map(\.kind), [.title, .todo, .done, .todo, .done, .plain, .heading, .plain], "kinds of lines")
    equal(NoteLines.parse(t)[1].words, "revisi bab 3", "without its codes")
    equal(NoteLines.parse("- a", title: false).map(\.kind), [.todo], "a piece of a note has no title")
    equal(NoteLines.plain("{kuning tebal}a{/} {bukan kode} b"), "a {bukan kode} b", "braces of one's own stay")
    let shown = NoteLines.shown(t)
    equal(shown.components(separatedBy: "\n").prefix(3).joined(separator: "|"), "Kuliah|☐\trevisi {lingkar}bab 3{/}|☑\tbaca", "boxes in the text view")
    equal(NoteLines.stored(shown), "# Kuliah\n- revisi {lingkar}bab 3{/}\nx baca\n- slide\nx daftar\nhari jumat\n# Ujian\n-5 derajat", "and back in the file")
    for s in ["", "satu", "- a\n- b\n\nx c", "- "] { equal(NoteLines.stored(NoteLines.shown(s, title: false), title: false), s, "there and back") }
    equal(NoteLines.stored(""), "# ", "an empty title")

    let r = { (l: String, f: Bool) -> String in let x = NoteLines.onReturn(l, first: f); return x.insert.debugDescription + (x.unbox ? " unbox" : "") }
    equal(r("Kuliah", true), "\n☐\t".debugDescription, "after the title: a point")
    equal(r("☐\trevisi", false), "\n☐\t".debugDescription, "after a point: another")
    equal(r("☑\tbaca", false), "\n☐\t".debugDescription, "after a done one: an open one")
    equal(r("☐\t", false), "\"\" unbox", "on an empty point: the list ends")
    equal(r("hari jumat", false), "\n".debugDescription, "after words: words")
    equal(NoteLines.boxed("- "), "☐\t", "\"- \" becomes a box")
    equal(NoteLines.boxed("-- "), nil, "nothing else does")
}

func layoutTests() {
    // heights of every kind, from the same seed each time
    var seed: UInt64 = 7
    let rnd = { (lo: CGFloat, hi: CGFloat) -> CGFloat in seed = seed &* 6364136223846793005 &+ 1442695040888963407; return lo + (hi - lo) * CGFloat((seed >> 33) % 1000) / 1000 }
    var bad = 0, cut = 0
    for n in 0...30 {
        for _ in 0..<6 {
            let hs = (0..<n).map { _ in rnd(40, 700) }, p = BoardLayout.plan((0..<n).map { "\($0)" }) { id, _ in hs[Int(id)!] }
            for (i, a) in p.places.enumerated() {
                if !BoardLayout.area.insetBy(dx: -0.5, dy: -0.5).contains(a.frame) { bad += 1 }
                for b in p.places[(i + 1)...] where a.frame.insetBy(dx: -4, dy: -4).intersects(b.frame) { bad += 1 }
                if a.frame.height < BoardLayout.least - 1 { bad += 1 }
            }
            if p.next != nil { bad += 1 }
            let q = BoardLayout.plan((0..<n).map { "\($0)" }, more: true) { id, _ in hs[Int(id)!] }
            if let f = q.next, !BoardLayout.area.insetBy(dx: -0.5, dy: -0.5).contains(f) || q.places.contains(where: { $0.frame.insetBy(dx: -4, dy: -4).intersects(f) }) || q.places != p.places { bad += 1 }
            if p.places.count + p.more != n || p.places.map(\.id) != (0..<p.places.count).map({ "\($0)" }) { bad += 1 }
            if n <= 12 && p.more > 0 { bad += 1 }
            cut += p.more
        }
    }
    equal(bad, 0, "no sticky overlaps another, leaves the board, gets too small or is forgotten")
    check(cut > 0, "too many are counted")
    let four = BoardLayout.plan(["a", "b", "c", "d"]) { id, _ in id == "b" ? 100 : 200 }.places
    check(four[0].frame.maxX < four[1].frame.minX && four[0].frame.minY == BoardLayout.area.minY, "side by side")
    check(four[2].frame.minX == four[1].frame.minX && four[2].frame.minY > four[1].frame.maxY, "the next one under the shortest")
    check(BoardLayout.plan([], more: true) { _, _ in 0 }.next?.origin == BoardLayout.area.origin, "the first place on an empty board")
    let six = BoardLayout.plan((0..<Stickies.limit).map { "\($0)" }) { _, _ in 700 }
    check(six.places.count == Stickies.limit && six.places.allSatisfy { $0.frame.height > 120 }, "as many as there may be still have room")
    // what hangs beside them
    let beside = BoardLayout.photos + [BoardLayout.alarms, BoardLayout.month], inner = CGRect(x: 87, y: 85, width: 808, height: 532)
    for (i, a) in beside.enumerated() {
        check(inner.contains(a) && !a.insetBy(dx: -8, dy: 0).intersects(BoardLayout.area), "\(i) on the board, clear of the stickies")
        for b in beside[(i + 1)...] { check(!a.intersects(b), "nothing hangs over \(i)") }
    }
    equal(BoardLayout.slot(CGPoint(x: four[2].frame.midX + 30, y: four[2].frame.midY), in: four), 2, "where a dragged one would go")
    equal(BoardLayout.cap([50, 100, 400], into: 300), 150, "only the tall one is cut")
    equal(BoardLayout.cap([50, 100], into: 300), .greatestFiniteMagnitude, "nothing to cut")
}

func monthTests() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Jakarta")!
    let on = { (y: Int, m: Int, d: Int, first: Int) -> Month in cal.firstWeekday = first; return Month(cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!, cal) }
    let dec = on(2026, 12, 30, 2)
    equal(dec.title, "Desember 2026", "the month by name"); equal(dec.today, 30, "today")
    equal([dec.lead, dec.count, dec.weeks, dec.sunday], [1, 31, 5, 6], "December 2026 starts on a Tuesday")
    equal(dec.days, ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"], "a week from Monday")
    let same = on(2026, 12, 30, 1)
    equal([same.lead, same.sunday], [2, 0], "a week from Sunday"); equal(same.days.first, "Min", "its first day")
    equal([on(2027, 2, 1, 2).lead, on(2027, 2, 1, 2).weeks], [0, 4], "February 2027 fills four weeks"); equal(on(2028, 2, 1, 2).count, 29, "a leap year")
    equal(on(2027, 8, 1, 2).weeks, 6, "six weeks in August 2027")
}

func penTests() {
    let text = "# {kuning}besok\n- kirim {lingkar}revisi bab 3{/} {pink kecil}jam 9!\n- beli kopi\nx {hijau}bayar{/} listrik\n{apa ini} tetap"
    let s = NoteStyle.open(text)
    equal(s.string, "besok\n☐\tkirim revisi bab 3 jam 9!\n☐\tbeli kopi\n☑\tbayar listrik\n{apa ini} tetap", "an editor shows no codes")
    equal(NoteStyle.save(s), text, "and the file gets the same ones back")
    let all = s.string as NSString
    func at(_ w: String) -> NSRange { all.range(of: w) }
    equal(NoteStyle.active(s, at("revisi")), ["lingkar"], "the pen of a selection")
    equal(NoteStyle.active(s, NSRange(location: at("kopi").location, length: 0)), [], "no pen in a plain line")

    let t = NSMutableAttributedString(attributedString: s)
    check(NoteStyle.apply("tebal", to: t, at("kopi")) != nil, "a pen on a word")
    check(NoteStyle.save(t).contains("- beli {tebal}kopi\n"), "only on that word")
    _ = NoteStyle.apply("biru", to: t, NSRange(location: at("kopi").location, length: 0))
    check(NoteStyle.save(t).contains("- {biru}beli {tebal biru}kopi\n"), "a caret means the whole line")
    _ = NoteStyle.apply("biru", to: t, NSRange(location: at("kopi").location, length: 0))
    check(NoteStyle.save(t).contains("- beli {tebal}kopi\n"), "again takes it off")
    _ = NoteStyle.apply("hijau", to: t, at("jam 9!"))
    check(NoteStyle.save(t).contains("{kecil hijau}jam 9!"), "one colour at a time")
    _ = NoteStyle.apply("putih", to: t, at("jam 9!"))
    check(NoteStyle.save(t).contains("{kecil}jam 9!"), "plain ink takes the colour off")
    _ = NoteStyle.apply("garis", to: t, NSRange(location: at("kirim").location, length: at("kopi").location + 4 - at("kirim").location))
    equal(NoteStyle.save(t).components(separatedBy: "\n")[2], "- {garis}beli {tebal garis}kopi", "over more lines, each its own code")
    let empty = NoteStyle.open("# ")
    check(NoteStyle.apply("tebal", to: empty, NSRange(location: 0, length: 0)) == nil, "nothing to write on")
    equal(NoteStyle.save(empty), "# ", "an empty title stays one")
}

func closeTests() {
    let dir = scratch.appendingPathComponent("tutup"), b = Stickies(dir: dir, old: nil)
    let a = b.add("# Kuliah\n- revisi"), n = b.add()
    b.close(n.id, was: "")
    check(b[n.id] == nil && b.canPutBack == nil, "a new sticky without words is gone without a trace")
    b.close(a.id, was: a.text)
    check(b[a.id] != nil, "one with words stays")
    b.set(a.id, text: "# \n")
    b.close(a.id, was: a.text)
    check(b[a.id] == nil, "one rubbed out goes")
    equal((try? String(contentsOf: dir.appendingPathComponent("dibuang/\(a.id).txt"), encoding: .utf8)) ?? "", a.text, "with its words in the bin")
    b.putBack()
    equal(b[a.id]?.text ?? "", a.text, "and they come back")
}
