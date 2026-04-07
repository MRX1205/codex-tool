import Foundation

protocol AtomicFileCoordinating {
    func replaceManagedFiles(relativePaths: [String], from sourceRoot: URL, to destinationRoot: URL) throws
    func resetDirectory(_ url: URL) throws
}

struct AtomicFileCoordinator: AtomicFileCoordinating {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func replaceManagedFiles(relativePaths: [String], from sourceRoot: URL, to destinationRoot: URL) throws {
        try fileManager.createDirectory(at: destinationRoot, withIntermediateDirectories: true)

        for relativePath in relativePaths {
            let sourceURL = sourceRoot.appendingPathComponent(relativePath)
            let destinationURL = destinationRoot.appendingPathComponent(relativePath)
            let destinationDirectory = destinationURL.deletingLastPathComponent()

            try fileManager.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

            if fileManager.fileExists(atPath: sourceURL.path) {
                let temporaryURL = destinationDirectory.appendingPathComponent(".\(destinationURL.lastPathComponent).tmp-\(UUID().uuidString)")

                if fileManager.fileExists(atPath: temporaryURL.path) {
                    try fileManager.removeItem(at: temporaryURL)
                }

                try fileManager.copyItem(at: sourceURL, to: temporaryURL)

                if fileManager.fileExists(atPath: destinationURL.path) {
                    _ = try fileManager.replaceItemAt(destinationURL, withItemAt: temporaryURL)
                } else {
                    try fileManager.moveItem(at: temporaryURL, to: destinationURL)
                }
            } else if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
        }
    }

    func resetDirectory(_ url: URL) throws {
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
