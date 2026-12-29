import Foundation

@main
struct RejectFileMoverSmoke {
    static func main() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        let rejects = base.appendingPathComponent("rejects", isDirectory: true)
        try fm.createDirectory(at: rejects, withIntermediateDirectories: true)
        try Data("original".utf8).write(to: rejects.appendingPathComponent("bad.jpg"))
        try Data("reject".utf8).write(to: base.appendingPathComponent("bad.jpg"))
        try Data("another reject".utf8).write(to: base.appendingPathComponent("bad2.png"))
        try Data("keep".utf8).write(to: base.appendingPathComponent("good.jpg"))
        try Data("not image".utf8).write(to: base.appendingPathComponent("other.txt"))
        let report = RejectFileMover.move(knownDuds: ["bad.jpg", "bad2.png", "other.txt"],
            in: base, imageExtensions: ["jpg", "png"])
        precondition(report.movedSourceURLs.count == 2, "expected exactly 2 moved images")
        precondition(report.renamedCount == 1, "expected rename to avoid overwrite")
        precondition(report.errors.isEmpty, "unexpected failure: \(report.errors)")
        precondition(fm.fileExists(atPath: rejects.appendingPathComponent("bad (2).jpg").path))
        let originalContents = try Data(contentsOf: rejects.appendingPathComponent("bad.jpg"))
        precondition(originalContents == Data("original".utf8))
        precondition(fm.fileExists(atPath: base.appendingPathComponent("good.jpg").path))
        precondition(fm.fileExists(atPath: base.appendingPathComponent("other.txt").path))
        precondition(!fm.fileExists(atPath: base.appendingPathComponent("bad2.png").path))
        let again = RejectFileMover.move(knownDuds: ["bad.jpg", "bad2.png"],
            in: base, imageExtensions: ["jpg", "png"])
        precondition(again.movedSourceURLs.isEmpty, "move must be idempotent")
        print("RejectFileMover smoke tests passed")
    }
}