import Foundation

public struct Shell: Sendable {
    public let status: Int32
    public let output: String

    public static func run(_ path: String, _ arguments: [String], input: String? = nil) async throws -> Shell {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global().async {
                let process = Process()
                let pipe = Pipe()
                process.executableURL = URL(filePath: path)
                process.arguments = arguments
                let inputPipe = input.map { _ in Pipe() }
                process.standardInput = inputPipe ?? FileHandle.nullDevice
                process.standardOutput = pipe
                process.standardError = pipe
                do {
                    try process.run()
                    if let input, let inputPipe {
                        try? inputPipe.fileHandleForWriting.write(contentsOf: Data(input.utf8))
                        try? inputPipe.fileHandleForWriting.close()
                    }
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    continuation.resume(returning: Shell(status: process.terminationStatus,
                                                         output: String(decoding: data, as: UTF8.self)))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Single-quotes a value for /bin/sh.
    static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

public enum TunnelError: LocalizedError, Equatable {
    case cancelled
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .cancelled: "Cancelled."
        case .failed(let text): text
        }
    }
}

/// Controls tunnels through the root helper. The password is needed once, to install it.
public struct TunnelController: Sendable {
    /// Folder inside the app with the files to install.
    let bundled: URL
    let installed: URL

    public init(bundled: URL, installed: URL = URL(filePath: "/Library/PrivilegedHelperTools/local.vnp.client")) {
        self.bundled = bundled
        self.installed = installed
    }

    /// The oldest installed helper this app can work with. Raising it makes every user enter the
    /// password again, so do that only when the app truly cannot run with an older helper.
    static let minimumHelperVersion = 1

    /// Deliberately not a comparison with the bundled files: app updates must not ask for a password.
    public var isInstalled: Bool {
        guard FileManager.default.isExecutableFile(atPath: installed.appending(path: "vnp-helper").path) else { return false }
        // Version 1 had no version file.
        let text = try? String(contentsOf: installed.appending(path: "version"), encoding: .utf8)
        let version = text.flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 1
        return version >= Self.minimumHelperVersion
    }

    public func install() async throws {
        let script = bundled.deletingLastPathComponent().appending(path: "install.sh")
        let command = ["/bin/bash", script.path, bundled.path, String(getuid())].map(Shell.quote).joined(separator: " ")
        // Passed through argv, so nothing has to be escaped for AppleScript.
        let source = """
        on run argv
            do shell script (item 1 of argv) with prompt (item 2 of argv) with administrator privileges
        end run
        """
        let prompt = "VNP needs your password once to install its helper. After that it connects without asking."
        try check(await Shell.run("/usr/bin/osascript", ["-e", source, command, prompt]))
    }

    /// Brings `tunnel` up, taking `current` down first.
    public func up(_ tunnel: Tunnel, replacing current: Tunnel?) async throws {
        try await helper(["up", tunnel.name] + (current.map { [$0.name] } ?? []), input: tunnel.config.rendered)
    }

    public func down(_ tunnel: Tunnel) async throws {
        try await helper(["down", tunnel.name], input: tunnel.config.rendered)
    }

    private func helper(_ arguments: [String], input: String) async throws {
        // A previous command may still be running, for example if VNP was restarted while connecting.
        for _ in 0..<80 {
            guard let found = try? await Shell.run("/usr/bin/pgrep", ["-x", "vnp-helper"]), found.status == 0 else { break }
            try await Task.sleep(for: .milliseconds(500))
        }
        try check(await Shell.run("/usr/bin/sudo", ["-n", installed.appending(path: "vnp-helper").path] + arguments, input: input))
    }

    private func check(_ result: Shell) throws {
        guard result.status != 0 else { return }
        if result.output.contains("(-128)") { throw TunnelError.cancelled }
        throw TunnelError.failed(Self.readable(result.output))
    }

    /// Turns osascript + wg-quick output into the one line that matters.
    static func readable(_ output: String) -> String {
        // wg reports a failed lookup of the server's name as a "parsing error".
        if ["nodename nor servname", "Name or service not known", "Temporary failure in name"].contains(where: output.contains) {
            return "Could not find the server. Check your internet connection."
        }
        func strip(_ line: String) -> String {
            line.replacingOccurrences(of: #"^\d+:\d+: execution error: "#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #" \(-?\d+\)$"#, with: "", options: .regularExpression)
        }
        return output.components(separatedBy: CharacterSet(charactersIn: "\r\n"))
            .map { strip($0.trimmingCharacters(in: .whitespaces)) }
            .last { !$0.isEmpty && !$0.hasPrefix("[#]") && !$0.hasPrefix("[+]") } ?? "Unknown error."
    }
}
