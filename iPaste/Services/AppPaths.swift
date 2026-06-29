import Foundation

enum AppPaths {
    static let folderName = "剪贴板记录工具"

    static var supportDirectory: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(folderName, isDirectory: true)
    }

    static var databaseURL: URL {
        supportDirectory.appendingPathComponent("iPaste.sqlite")
    }

    static var imageDirectory: URL {
        supportDirectory.appendingPathComponent("Images", isDirectory: true)
    }

    static var thumbnailDirectory: URL {
        supportDirectory.appendingPathComponent("Thumbnails", isDirectory: true)
    }

    static func prepareDirectories() {
        // 所有剪贴数据仅写入用户本机 Application Support 目录，不做任何网络传输。
        [supportDirectory, imageDirectory, thumbnailDirectory].forEach { url in
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }

    static func directorySize(at url: URL = supportDirectory) -> Int64 {
        let resourceKeys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(resourceKeys),
            options: []
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard
                let values = try? fileURL.resourceValues(forKeys: resourceKeys),
                values.isRegularFile == true
            else { continue }
            total += Int64(values.fileSize ?? 0)
        }
        return total
    }

    static func formattedByteCount(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
