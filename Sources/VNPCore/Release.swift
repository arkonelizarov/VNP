import Foundation

extension Data {
    /// Collects an answer from the network and stops as soon as it is longer than it may be.
    public init<Bytes: AsyncSequence>(_ bytes: Bytes, limit: Int) async throws where Bytes.Element == UInt8 {
        self.init()
        for try await byte in bytes {
            guard count < limit else { throw TunnelError("The answer is too long.") }
            append(byte)
        }
    }
}

extension URLSession {
    /// A fresh answer from GitHub, or an error.
    public func fetch(_ request: URLRequest, limit: Int) async throws -> Data {
        var request = request
        // Otherwise an answer up to a minute old may come from a cache.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        let (bytes, response) = try await bytes(for: request)
        // Leaving early, for any reason, also ends the download.
        defer { bytes.task.cancel() }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw TunnelError("GitHub did not answer.") }
        return try await Data(bytes, limit: limit)
    }
}

/// The newest release, as GitHub describes it.
public struct Release: Equatable, Sendable {
    public let version: Version
    public let zip: URL
    public let size: Int
    /// VNP is about 2 MB. Anything far larger is not VNP.
    public static let maxSize = 50_000_000

    public init(json: Data) throws {
        struct Asset: Decodable { let name: String; let size: Int; let browser_download_url: URL }
        struct Body: Decodable { let tag_name: String; let assets: [Asset] }
        let body = try JSONDecoder().decode(Body.self, from: json)
        guard let version = Version(body.tag_name), let asset = body.assets.first(where: { $0.name == "VNP.zip" }),
              asset.browser_download_url.scheme == "https" else { throw TunnelError("The release has no VNP.zip.") }
        guard (1...Self.maxSize).contains(asset.size) else { throw TunnelError("The download has a wrong size.") }
        self.version = version
        zip = asset.browser_download_url
        size = asset.size
    }
}

/// When an update may replace the app: not while someone uses its window.
public enum Idle {
    /// An open window that nobody has touched for this long does not hold back an update.
    public static let patience: TimeInterval = 300

    /// `untouched` is how long ago the window was used, `isAsking` whether a question such as a file dialog is open.
    public static func mayRestart(isWindowOpen: Bool, untouched: TimeInterval, isAsking: Bool) -> Bool {
        !isAsking && (!isWindowOpen || untouched >= patience)
    }
}
