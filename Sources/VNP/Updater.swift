import AppKit
import Security
import VNPCore

/// Installs new releases from GitHub by itself. A download is used only if it is signed with the
/// same team's Developer ID, notarized by Apple and newer than this copy; otherwise it is ignored.
@MainActor
final class Updater {
    private let repository: String
    private let team: String
    private let bundleID = Bundle.main.bundleIdentifier ?? ""
    private let current = Version(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") ?? Version("0")!
    /// Keeps no cache or cookies on the Mac.
    private let session = URLSession(configuration: .ephemeral)
    private var isRunning = false
    private var clearing: Task<Void, Never>?
    private var isEnabled: @MainActor () -> Bool = { false }
    private var canRestart: @MainActor () -> Bool = { false }
    /// What the updater is doing, in a few words, or nil when there is nothing to say.
    var onNote: (String?) -> Void = { _ in }

    init(repository: String, team: String) {
        self.repository = repository
        self.team = team
    }

    /// Checks a minute after launch and then every hour, while `isEnabled` says so.
    func start(isEnabled: @escaping @MainActor () -> Bool, canRestart: @escaping @MainActor () -> Bool) {
        self.isEnabled = isEnabled
        self.canRestart = canRestart
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(60))
            while let self {
                await self.check()
                try? await Task.sleep(for: .seconds(3600))
            }
        }
    }

    /// Looks for a newer release right now and installs it.
    func check() async {
        guard !repository.isEmpty, !team.isEmpty, isEnabled(), !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        clearing?.cancel()
        onNote("Checking…")
        do {
            let release = try await latestRelease()
            if current < release.version {
                onNote("Updating to \(release.version)…")
                let folder = FileManager.default.temporaryDirectory.appending(path: "VNP-update-" + UUID().uuidString)
                defer { try? FileManager.default.removeItem(at: folder) }
                let app = try await download(release, to: folder)
                try verify(app, version: release.version)
                // Never while VNP is in use, and not if auto-update was turned off meanwhile.
                while isEnabled(), !canRestart() { try await Task.sleep(for: .seconds(1)) }
                if isEnabled() {
                    // The wait may have been long: what is installed must be what was checked.
                    try verify(app, version: release.version)
                    try install(app)
                }
                onNote(nil)
                return
            }
            onNote("Up to date · \(current)")
        } catch {
            // Tried again at the next check; nothing the user must do.
            NSLog("VNP update failed: %@", error.localizedDescription)
            onNote("Could not update")
        }
        // The result stays for a moment; a new check does not have to wait for it.
        clearing = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { self?.onNote(nil) }
        }
    }

    private struct Release { let version: Version; let zip: URL }

    private func latestRelease() async throws -> Release {
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!)
        // Otherwise an answer up to a minute old may come from a cache.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw TunnelError("GitHub did not answer.") }
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        struct Body: Decodable { let tag_name: String; let assets: [Asset] }
        let body = try JSONDecoder().decode(Body.self, from: data)
        guard let version = Version(body.tag_name),
              let zip = body.assets.first(where: { $0.name == "VNP.zip" })?.browser_download_url,
              zip.scheme == "https" else { throw TunnelError("The release has no VNP.zip.") }
        return Release(version: version, zip: zip)
    }

    private func download(_ release: Release, to folder: URL) async throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "VNP.zip")
        try await Self.fetch(release.zip, to: file, with: session)
        let unzip = Process()
        unzip.executableURL = URL(filePath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", file.path, folder.path]
        try unzip.run()
        unzip.waitUntilExit()
        try? FileManager.default.removeItem(at: file)
        let app = folder.appending(path: "VNP.app")
        guard unzip.terminationStatus == 0, FileManager.default.fileExists(atPath: app.path) else {
            throw TunnelError("The download is not a VNP app.")
        }
        return app
    }

    /// VNP is about 2 MB. Anything far bigger is not VNP and must not fill the disk.
    nonisolated private static let maximumSize = 50_000_000

    nonisolated private static func fetch(_ url: URL, to file: URL, with session: URLSession) async throws {
        let (bytes, response) = try await session.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.expectedContentLength <= maximumSize else {
            throw TunnelError("The download failed.")
        }
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            guard data.count <= maximumSize else { throw TunnelError("The download is too big.") }
        }
        try data.write(to: file)
    }

    /// Same identifier, same team, Developer ID, notarized, every nested part intact, and the version
    /// the release promised.
    private func verify(_ app: URL, version: Version) throws {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let text = "anchor apple generic and identifier \"\(bundleID)\" and certificate leaf[subject.OU] = \"\(team)\""
            + " and certificate 1[field.1.2.840.113635.100.6.2.6] exists and notarized"
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess, let requirement else {
            throw TunnelError("Could not check the download.")
        }
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        guard SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess else {
            throw TunnelError("The download is not signed by VNP's developer.")
        }
        let info = Bundle(url: app)?.infoDictionary
        guard info?["CFBundleIdentifier"] as? String == bundleID,
              Version(info?["CFBundleShortVersionString"] as? String ?? "") == version else {
            throw TunnelError("The download is not the expected version.")
        }
    }

    /// Swaps the app in place and opens the new copy, which then updates the network extension.
    private func install(_ app: URL) throws {
        let installed = Bundle.main.bundleURL
        _ = try FileManager.default.replaceItemAt(installed, withItemAt: app)
        // Quitting skips the usual cleanup.
        try? FileManager.default.removeItem(at: app.deletingLastPathComponent())
        let reopen = Process()
        reopen.executableURL = URL(filePath: "/bin/sh")
        reopen.arguments = ["-c", "sleep 2; /usr/bin/open \"$0\"", installed.path]
        try reopen.run()
        NSApp.terminate(nil)
    }
}
