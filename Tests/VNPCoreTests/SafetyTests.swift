import Foundation
import Security
import Testing
@testable import VNPCore

@Suite struct UpdateTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "vnp-" + UUID().uuidString)

    private func make(_ name: String, holding text: String) throws -> URL {
        let app = folder.appending(path: name)
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        try text.write(to: app.appending(path: "version"), atomically: true, encoding: .utf8)
        return app
    }

    private func version(_ app: URL) -> String? { try? String(contentsOf: app.appending(path: "version"), encoding: .utf8) }

    @Test func takesOnlyANewerVersion() throws {
        let current = try #require(Version("0.5.4"))
        for newer in ["v0.5.5", "v0.5.10", "v0.6.0", "v1"] { #expect(try current < #require(Version(newer))) }
        for other in ["v0.5.4", "v0.5.4.0", "v0.5.3", "v0.4.9", "v0"] { #expect(try !(current < #require(Version(other)))) }
        #expect(Version("99999999999999999999") == nil && Version("1.2.3.4.5") == nil && Version("0.6.0-beta") == nil)
    }

    /// Only what can be tried without our certificate: Apple's own apps and unsigned ones must not pass.
    @Test func acceptsNobodyElsesSignature() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        func check(_ app: String, _ text: String) throws -> OSStatus {
            var code: SecStaticCode?
            var requirement: SecRequirement?
            try #require(SecStaticCodeCreateWithPath(URL(filePath: app) as CFURL, [], &code) == errSecSuccess)
            try #require(SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess)
            let file = try #require(code)
            return SecStaticCodeCheckValidity(file, [], requirement)
        }
        let apple = "/usr/bin/true", identifier = "com.apple.true"
        // Apple's own tool is sound and has this name, so what is refused below is the signer.
        #expect(try check(apple, "anchor apple generic and identifier \"\(identifier)\"") == errSecSuccess)
        #expect(try check(apple, Signature.requirement(identifier: identifier, team: "ABCDE12345")) == errSecCSReqFailed)
        let unsigned = try make("VNP.app", holding: "new").appending(path: "version").path
        #expect(try check(unsigned, Signature.requirement(identifier: "com.example.vnp", team: "ABCDE12345")) == errSecCSUnsigned)
    }

    @Test func asksForEverythingAtOnce() {
        let text = Signature.requirement(identifier: "com.example.vnp", team: "ABCDE12345")
        #expect(text.components(separatedBy: " and ") == [
            "anchor apple generic", "identifier \"com.example.vnp\"", "certificate leaf[subject.OU] = \"ABCDE12345\"",
            "certificate 1[field.1.2.840.113635.100.6.2.6] exists", "notarized",
        ])
    }

    @Test func replacesTheAppOrLeavesTheOldOne() throws {
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.appending(path: "locked").path)
            try? FileManager.default.removeItem(at: folder)
        }
        let installed = try make("VNP.app", holding: "old"), new = try make("new/VNP.app", holding: "new")
        #expect(throws: (any Error).self) { try Update.replace(installed, with: folder.appending(path: "missing.app")) }
        #expect(version(installed) == "old")
        // A folder where nothing can be changed.
        let locked = try make("locked/VNP.app", holding: "old")
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.appending(path: "locked").path)
        #expect(throws: (any Error).self) { try Update.replace(locked, with: new) }
        #expect(version(locked) == "old" && version(new) == "new")
        try Update.replace(installed, with: new)
        #expect(version(installed) == "new")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["VNP.app", "locked", "new"])
    }

    @Test @MainActor func installsOnlyWhileAutoUpdateIsOn() async throws {
        var looks = 0, checks = 0, installs = 0
        // In use for a while, then free.
        try await Update.whenUnused(isEnabled: { true }, mayRestart: { looks += 1; return looks > 3 }, pause: .zero, check: { checks += 1 }, install: { installs += 1 })
        #expect(checks == 1 && installs == 1)
        // Turned off while it waits.
        looks = 0
        try await Update.whenUnused(isEnabled: { looks < 3 }, mayRestart: { looks += 1; return false }, pause: .zero, check: { checks += 1 }, install: { installs += 1 })
        #expect(checks == 1 && installs == 1)
        // Turned off during the last check.
        var isOn = true
        try await Update.whenUnused(isEnabled: { isOn }, mayRestart: { true }, pause: .zero, check: { isOn = false }, install: { installs += 1 })
        #expect(installs == 1)
        // The window is opened during the last check: it waits again and checks again.
        var isFree = true
        checks = 0
        try await Update.whenUnused(isEnabled: { true }, mayRestart: { defer { isFree = true }; return isFree }, pause: .zero,
                                    check: { checks += 1; isFree = checks > 1 }, install: { installs += 1 })
        #expect(checks == 2 && installs == 2)
        // What no longer passes is not installed.
        await #expect(throws: TunnelError.self) {
            try await Update.whenUnused(isEnabled: { true }, mayRestart: { true }, pause: .zero, check: { throw TunnelError("Changed.") }, install: { installs += 1 })
        }
        #expect(installs == 2)
    }

    @Test func keepsADownloadInItsFolder() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let inner = folder.appending(path: "inner"), zip = folder.appending(path: "up.zip"), out = folder.appending(path: "a/b")
        try FileManager.default.createDirectory(at: inner, withIntermediateDirectories: true)
        try "x".write(to: folder.appending(path: "outside"), atomically: true, encoding: .utf8)
        try run("/usr/bin/zip", "-q", zip.path, "../outside", in: inner)
        // Refused or put inside: either is fine, as long as it does not get out.
        try? await Unpack.zip(zip, to: out, maxSize: 1_000_000)
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "a/outside").path))

        // A link in place of the app could lead to anything on this Mac.
        let link = inner.appending(path: "VNP.app"), linked = folder.appending(path: "linked")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder)
        try run("/usr/bin/zip", "-q", "-y", folder.appending(path: "link.zip").path, "VNP.app", in: inner)
        try await Unpack.zip(folder.appending(path: "link.zip"), to: linked, maxSize: 1_000_000)
        #expect(FileManager.default.fileExists(atPath: linked.appending(path: "VNP.app").path))
        #expect(Unpack.app(named: "VNP.app", in: linked) == nil)
        #expect(Unpack.app(named: "Other.app", in: linked) == nil)
        _ = try make("real/VNP.app", holding: "new")
        #expect(Unpack.app(named: "VNP.app", in: folder.appending(path: "real")) != nil)
    }

    @Test func passesOnABrokenConnection() async {
        let answer = AsyncThrowingStream<UInt8, any Error> { stream in
            stream.yield(7)
            stream.finish(throwing: URLError(.networkConnectionLost))
        }
        await #expect(throws: URLError.self) { try await Data(answer, limit: 10) }
    }
}

@Suite struct StoredConfigTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "vnp-" + UUID().uuidString), id = UUID().uuidString

    /// The same happens when the disk is full: the new file cannot be written.
    @Test func keepsTheOldConfigWhenTheNewOneCannotBeWritten() throws {
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
        }
        let store = ConfigStore(folder: folder)
        try store.save(conf(), id: id)
        let old = try store.load(id: id)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        #expect(throws: TunnelError.self) { try store.save(conf(interface: "MTU = 1380"), id: id) }
        #expect(throws: (any Error).self) { try store.remove(id: id) }
        #expect(try store.load(id: id) == old)
    }

    @Test func neitherUsesNorDeletesADamagedFile() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ConfigStore(folder: folder), file = folder.appending(path: id + ".conf"), addresses = folder.appending(path: id + ".addresses")
        try store.save(conf(), id: id)
        try Data("{\"vpn.exa".utf8).write(to: addresses)
        #expect(try store.addresses(id: id).isEmpty)
        #expect(try store.remember(["vpn.example.com": "192.0.2.7"], id: id))
        for damage in [Data(), Data([0xFF, 0xFE]), Data(conf().utf8.prefix(40))] {
            try damage.write(to: file)
            #expect(throws: (any Error).self) { try store.load(id: id) }
            #expect(try Data(contentsOf: file) == damage)
        }
    }
}

private final class FakeService: NSObject, NSXPCListenerDelegate, ConfigServiceProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var calls: Int { lock.withLock { count } }
    private func called() { lock.withLock { count += 1 } }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: ConfigServiceProtocol.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    func save(_ config: String, id: String, reply: @escaping @Sendable (String?) -> Void) { called(); reply(nil) }
    func remove(id: String, reply: @escaping @Sendable (String?) -> Void) { called(); reply(nil) }
    func routesAllTraffic(id: String, reply: @escaping @Sendable (Bool, String?) -> Void) { called(); reply(true, nil) }
    func hosts(id: String, reply: @escaping @Sendable ([String], String?) -> Void) { called(); reply([], nil) }
    func remember(_ addresses: [String: String], id: String, reply: @escaping @Sendable (Bool, String?) -> Void) { called(); reply(true, nil) }
}

/// The test itself plays the program that is not VNP: it is not signed by the team.
@Suite struct StrangerTests {
    private static let stranger = ConfigClient.requirement(identifier: "com.example.vnp", team: "ABCDE12345")

    /// Whether a call got an answer, with a check on either side.
    private func answers(_ service: FakeService, app: String? = nil, theExtension: String? = nil) async -> Bool {
        let listener = NSXPCListener.anonymous()
        listener.delegate = service
        if let app { listener.setConnectionCodeSigningRequirement(app) }
        listener.resume()
        defer { listener.invalidate() }
        let connection = NSXPCConnection(listenerEndpoint: listener.endpoint)
        connection.remoteObjectInterface = NSXPCInterface(with: ConfigServiceProtocol.self)
        if let theExtension { connection.setCodeSigningRequirement(theExtension) }
        connection.resume()
        defer { connection.invalidate() }
        return await withCheckedContinuation { continuation in
            let proxy = connection.remoteObjectProxyWithErrorHandler { _ in continuation.resume(returning: false) } as? ConfigServiceProtocol
            proxy?.save("secret", id: "") { _ in continuation.resume(returning: true) }
        }
    }

    @Test func isRefusedByTheExtension() async {
        let service = FakeService()
        // Without the check it would get through.
        #expect(await answers(service))
        #expect(service.calls == 1)
        #expect(await !answers(service, app: Self.stranger))
        #expect(service.calls == 1)
    }

    @Test func getsNoConfigFromTheApp() async {
        let service = FakeService()
        #expect(await !answers(service, theExtension: Self.stranger))
    }
}
