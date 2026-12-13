import UIKit

/// 作品只存本机 Documents/Works。
enum LocalStore {
    static var worksDir: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Works", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @discardableResult
    static func saveWork(_ image: UIImage) -> URL? {
        guard let data = image.pngData() else { return nil }
        let url = worksDir.appendingPathComponent("work-\(Int(Date().timeIntervalSince1970)).png")
        do { try data.write(to: url); return url } catch { return nil }
    }

    static func listWorks() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: worksDir, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return files.filter { $0.pathExtension == "png" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
}
