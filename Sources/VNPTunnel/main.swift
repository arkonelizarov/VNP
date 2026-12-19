import Foundation
import NetworkExtension
import VNPCore

/// Saves and deletes configs for the app, and for nobody else.
final class ConfigService: NSObject, NSXPCListenerDelegate, ConfigServiceProtocol {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: ConfigServiceProtocol.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    func hello(reply: @escaping @Sendable () -> Void) { reply() }

    func save(_ config: String, id: String, reply: @escaping @Sendable (String?) -> Void) {
        reply(failure { try ConfigStore.standard().save(config, id: id) })
    }

    func remove(id: String, reply: @escaping @Sendable (String?) -> Void) {
        reply(failure { try ConfigStore.standard().remove(id: id) })
    }

    func routesAllTraffic(id: String, reply: @escaping @Sendable (Bool, String?) -> Void) {
        do { reply(try ConfigStore.standard().load(id: id).routesAllTraffic, nil) } catch { reply(false, error.localizedDescription) }
    }

    func hosts(id: String, reply: @escaping @Sendable ([String], String?) -> Void) {
        do { reply(try ConfigStore.standard().load(id: id).hosts, nil) } catch { reply([], error.localizedDescription) }
    }

    func remember(_ addresses: [String: String], id: String, reply: @escaping @Sendable (Bool, String?) -> Void) {
        do { reply(try ConfigStore.standard().remember(addresses, id: id), nil) } catch { reply(false, error.localizedDescription) }
    }

    private func failure(_ action: () throws -> Void) -> String? {
        do { try action() } catch { return error.localizedDescription }
        return nil
    }
}

func info(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }

autoreleasepool { NEProvider.startSystemExtensionMode() }
let service = ConfigService()
let listener = NSXPCListener(machServiceName: (Bundle.main.object(forInfoDictionaryKey: "NetworkExtension") as? [String: Any])?["NEMachServiceName"] as? String ?? "")
listener.setConnectionCodeSigningRequirement(ConfigClient.requirement(identifier: info("VNPAppID"), team: info("VNPTeam")))
listener.delegate = service
listener.resume()
dispatchMain()
