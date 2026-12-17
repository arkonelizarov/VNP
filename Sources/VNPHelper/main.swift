// Root side of VNP, started with `sudo -n` by a sudoers rule that covers only this file.
//
// It lives in a root-owned folder together with its own copies of helper.sh, bash, wg, wg-quick
// and wireguard-go. The config comes from an unprivileged process and is untrusted: it is parsed
// again here, so no PostUp-style script can ever reach wg-quick.
//
// Usage: vnp-helper up NAME [NAME_TO_STOP] < config | vnp-helper down NAME < config
import Foundation

func fail(_ text: String) -> Never {
    FileHandle.standardError.write(Data((text + "\n").utf8))
    exit(1)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard getuid() == 0 else { fail("vnp-helper must run as root.") }
guard arguments.count >= 2, arguments.count <= 3 else { fail("Wrong arguments.") }
let action = arguments[0]
let names = Array(arguments.dropFirst())
guard names.allSatisfy(TunnelStore.isValidName) else { fail("Invalid tunnel name.") }

let home = URL(filePath: "/Library/PrivilegedHelperTools/local.vnp.client")
let configs = "/var/run/vnp"
umask(0o077)
try? FileManager.default.createDirectory(atPath: configs, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])

// One command at a time: a second one would delete files and change DNS under the first.
let lock = open("\(configs)/lock", O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
guard lock >= 0, flock(lock, LOCK_EX) == 0 else { fail("Could not start the helper.") }

func path(_ name: String) -> String { "\(configs)/\(name).conf" }
func write(_ text: String, _ name: String) {
    guard FileManager.default.createFile(atPath: path(name), contents: Data(text.utf8), attributes: [.posixPermissions: 0o600]) else {
        fail("Could not save the config.")
    }
}

guard let data = try? FileHandle.standardInput.read(upToCount: 65536), let text = String(data: data, encoding: .utf8) else {
    fail("No config received.")
}
let config: TunnelConfig
do { config = try TunnelConfig(parsing: text) } catch { fail(error.localizedDescription) }

let dns = SystemDNS(file: URL(filePath: "/var/db/vnp-dns.json")) { arguments in
    let process = Process()
    let pipe = Pipe()
    process.executableURL = URL(filePath: "/usr/sbin/networksetup")
    process.arguments = arguments
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return "" }
    let output = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return String(decoding: output, as: UTF8.self)
}

var command: [String]
switch (action, names.count) {
case ("up", _):
    write(config.renderedWithoutDNS, names[0])
    command = ["up", path(names[0])]
    // wg-quick down only needs the file to exist: there are no hooks to run.
    if names.count == 2 { write("[Interface]\n", names[1]); command.append(path(names[1])) }
    // The server's address has to be looked up without the VPN's DNS.
    dns.restore(vpnServers: config.dnsServers)
case ("down", 1):
    write("[Interface]\n", names[0])
    command = ["down", path(names[0])]
default: fail("Wrong arguments.")
}

let process = Process()
process.executableURL = URL(filePath: "/bin/bash")
process.arguments = [home.appending(path: "helper.sh").path, home.path] + command
process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": "/var/root",
                       "WG_ENDPOINT_RESOLUTION_RETRIES": "3"]
process.currentDirectoryURL = URL(filePath: "/")
process.standardInput = FileHandle.nullDevice
do { try process.run() } catch { fail(error.localizedDescription) }
process.waitUntilExit()
// wg-quick has read the files; do not keep private keys around.
for name in names { try? FileManager.default.removeItem(atPath: path(name)) }
guard process.terminationStatus == 0 else { exit(process.terminationStatus) }
if action == "up" {
    do { try dns.apply(servers: config.dnsServers, search: config.searchDomains) } catch { fail("Connected, but could not set the DNS.") }
} else {
    dns.restore(vpnServers: config.dnsServers)
}
