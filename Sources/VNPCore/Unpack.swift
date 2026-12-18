import Foundation

/// Unpacks a downloaded archive before its signature can be checked, so within limits.
public enum Unpack {
    /// VNP takes about 4 MB. Anything far larger is not VNP.
    public static let maxSize = 200_000_000

    public static func zip(_ file: URL, to folder: URL, maxSize: Int = maxSize, timeout: Duration = .seconds(60)) async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let unzip = Process()
        unzip.executableURL = URL(filePath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", file.path, folder.path]
        try unzip.run()
        defer { if unzip.isRunning { unzip.terminate() } }
        let end = ContinuousClock.now + timeout
        while unzip.isRunning {
            guard size(of: folder) <= maxSize, .now < end else { throw TunnelError("The download is too large.") }
            try await Task.sleep(for: .milliseconds(50))
        }
        guard unzip.terminationStatus == 0, size(of: folder) <= maxSize else { throw TunnelError("The download could not be unpacked.") }
    }

    private static func size(of folder: URL) -> Int {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey])
        // A file that is still being written may be gone a moment later; the next look counts it.
        return files?.reduce(0) { $0 + ((try? ($1 as? URL)?.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) } ?? 0
    }
}
