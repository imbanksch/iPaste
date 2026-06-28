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
}

