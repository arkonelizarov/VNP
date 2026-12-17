import Foundation
import Security

/// Configs contain private keys, so they live in the keychain group shared by the app and its
/// tunnel extension. The VPN settings of macOS only hold a reference to the item.
public enum TunnelKeychain {
    private static let service = "VNP"

    public static func save(_ config: String, name: String, group: String) throws -> Data {
        try? delete(name: name, group: group)
        var query = item(name, group)
        query[kSecValueData] = Data(config.utf8)
        query[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        query[kSecReturnPersistentRef] = true
        var result: CFTypeRef?
        try check(SecItemAdd(query as CFDictionary, &result))
        guard let reference = result as? Data else { throw TunnelError.failed("Could not save to the keychain.") }
        return reference
    }

    public static func load(reference: Data) throws -> String {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword, kSecValuePersistentRef: reference,
            kSecUseDataProtectionKeychain: true, kSecReturnData: true,
        ]
        var result: CFTypeRef?
        try check(SecItemCopyMatching(query as CFDictionary, &result))
        guard let data = result as? Data else { throw TunnelError.failed("Could not read the config.") }
        return String(decoding: data, as: UTF8.self)
    }

    public static func delete(name: String, group: String) throws {
        let status = SecItemDelete(item(name, group) as CFDictionary)
        if status != errSecItemNotFound { try check(status) }
    }

    private static func item(_ name: String, _ group: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: name,
         kSecAttrAccessGroup: group, kSecUseDataProtectionKeychain: true]
    }

    private static func check(_ status: OSStatus) throws {
        guard status != errSecSuccess else { return }
        throw TunnelError.failed(SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status).")
    }
}
