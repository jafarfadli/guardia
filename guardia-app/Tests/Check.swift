import Foundation

// Tests of the parts of Guardia that need no screen: ./guardia-app/test.sh
// (three small programs, built and run side by side: Search, Board and Remote)
var failures = 0, checks = 0
func check(_ ok: @autoclosure () -> Bool, _ what: String, line: Int = #line) {
    checks += 1
    if !ok() { failures += 1; print("✗ line \(line): \(what)") }
}
func equal<T: Equatable>(_ a: T, _ b: T, _ what: String, line: Int = #line) { check(a == b, "\(what): got \(a), wanted \(b)", line: line) }
let scratch: URL = {
    let u = FileManager.default.temporaryDirectory.appendingPathComponent("guardia-tests-\(UUID().uuidString)").resolvingSymlinksInPath()
    try! FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    return u
}()

func finish() -> Never {
    try? FileManager.default.removeItem(at: scratch)
    print(failures == 0 ? "ok: \(checks) checks" : "\(failures) of \(checks) checks failed")
    exit(failures == 0 ? 0 : 1)
}
