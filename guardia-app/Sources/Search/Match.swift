import Foundation

// How well a typed text fits a name. Plain bytes, no AppKit: it runs over every file name on each
// key press. Better first: the whole name, its beginning, the beginning of a word in it, somewhere
// inside, the initials, the letters in order.
enum Match {
    typealias Bytes = [UInt8]

    /// Lower case, without accents, as UTF-8.
    static func fold(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil).lowercased() }
    static func bytes(_ s: String) -> Bytes { Array(fold(s).utf8) }
    static func words(_ query: String) -> [Bytes] { fold(query).split(whereSeparator: { $0 == " " || $0 == "/" }).map { Array($0.utf8) } }

    /// Every word must fit the name; a word after the first may fit the folder instead ("laporan ta").
    static func score(_ words: [Bytes], name: UnsafeBufferPointer<UInt8>, folder: Bytes = [], loose: Bool = false) -> Double? {
        guard !words.isEmpty, !name.isEmpty else { return nil }
        var total = 0.0
        for (i, w) in words.enumerated() {
            if let s = word(w, in: name, loose: loose) { total += s; continue }
            guard i > 0, !folder.isEmpty, let s = folder.withUnsafeBufferPointer({ word(w, in: $0, loose: false) }) else { return nil }
            total += min(s, 60) * 0.4
        }
        // a short name says more than a long one that happens to contain the same letters
        return total / Double(words.count) - min(12, Double(name.count) * 0.12)
    }

    static func score(_ query: String, _ name: String, folder: String = "", loose: Bool = false) -> Double? {
        bytes(name).withUnsafeBufferPointer { score(words(query), name: $0, folder: bytes(folder), loose: loose) }
    }

    private static func isLetter(_ b: UInt8) -> Bool { (b >= 97 && b <= 122) || (b >= 48 && b <= 57) || b >= 128 }

    /// One word against one name. `loose` also takes initials and letters in order (for app names).
    private static func word(_ w: Bytes, in h: UnsafeBufferPointer<UInt8>, loose: Bool) -> Double? {
        let n = w.count, m = h.count
        var best: Double?
        if n <= m {
            var i = 0
            let last = m - n, first = w[0]
            while i <= last {
                if h[i] == first {
                    var k = 1
                    while k < n && h[i + k] == w[k] { k += 1 }
                    if k == n {
                        // the end of the name, or of the part before ".docx"
                        let ends = i + n == m || h[i + n] == 46
                        if i == 0 { return ends ? 100 : 80 }
                        let s: Double = !isLetter(h[i - 1]) ? (ends ? 66 : 60) : 36
                        if s > (best ?? 0) { best = s }
                        if s >= 60 { break }
                    }
                }
                i += 1
            }
        }
        if best != nil || !loose || n < 2 { return best }
        // initials: "vsc" → Visual Studio Code
        var k = 0
        for i in 0..<m where k < n && isLetter(h[i]) && (i == 0 || !isLetter(h[i - 1])) { if h[i] == w[k] { k += 1 } else { break } }
        if k == n { return 58 }
        // letters in order, from the first letter of the name on
        guard n >= 3, h[0] == w[0] else { return nil }
        k = 0
        for i in 0..<m where k < n && h[i] == w[k] { k += 1 }
        return k == n ? 18 : nil
    }
}
