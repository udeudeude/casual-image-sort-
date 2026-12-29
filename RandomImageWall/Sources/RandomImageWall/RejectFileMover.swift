import Foundation

/// File movement is separate from AppKit so it can be tested on non-Mac systems.
struct RejectMoveReport {
    var movedSourceURLs: [URL] = []
    var renamedCount = 0
    var errors: [String] = []
}

enum RejectFileMover {
    /// Only move regular image files in the selected folder whose names are
    /// present in the saved dud ratings. Never overwrite files in `rejects`.
    static func move(knownDuds: Set<String>, in folder: URL,
                     imageExtensions: Set<String>) -> RejectMoveReport {
        var result = RejectMoveReport()
        let manager = FileManager.default
        let sourceFiles: [URL]
        do {
            sourceFiles = try manager.contentsOfDirectory(at: folder,
                includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
        } catch {
            result.errors.append("Cannot read image folder: \(error.localizedDescription)")
            return result
        }
        let rejected = sourceFiles.filter { url in
            imageExtensions.contains(url.pathExtension.lowercased()) &&
            knownDuds.contains(url.lastPathComponent) &&
            ((try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true)
        }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        guard !rejected.isEmpty else { return result }
        let destinationFolder = folder.appendingPathComponent("rejects", isDirectory: true)
        do {
            try manager.createDirectory(at: destinationFolder, withIntermediateDirectories: true)
        } catch {
            result.errors.append("Cannot create rejects folder: \(error.localizedDescription)")
            return result
        }
        for source in rejected {
            let ext = source.pathExtension
            let stem = source.deletingPathExtension().lastPathComponent
            var destination = destinationFolder.appendingPathComponent(source.lastPathComponent)
            var suffix = 2
            while manager.fileExists(atPath: destination.path) {
                let name = "\(stem) (\(suffix))" + (ext.isEmpty ? "" : ".\(ext)")
                destination = destinationFolder.appendingPathComponent(name)
                suffix += 1
            }
            do {
                try manager.moveItem(at: source, to: destination)
                result.movedSourceURLs.append(source)
                if destination.lastPathComponent != source.lastPathComponent {
                    result.renamedCount += 1
                }
            } catch {
                result.errors.append("\(source.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return result
    }
}