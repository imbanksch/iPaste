import CryptoKit
import Foundation
import Security

enum EncryptionServiceError: Error {
    case keychain(OSStatus)
    case invalidData
}

final class EncryptionService {
    static let shared = EncryptionService()

    private let service = "com.local.ipaste.encryption"
    private let account = "local-aes-gcm-key"
    private let lock = NSLock()
    private var cachedKey: SymmetricKey?

    private init() {}

    func encrypt(_ data: Data) throws -> Data {
        let key = try symmetricKey()
        let sealedBox = try AES.GCM.seal(data, using: key)
        guard let combined = sealedBox.combined else { throw EncryptionServiceError.invalidData }
        return combined
    }

    func decrypt(_ data: Data) throws -> Data {
        let key = try symmetricKey()
        let box = try AES.GCM.SealedBox(combined: data)
        return try AES.GCM.open(box, using: key)
    }

    private func symmetricKey() throws -> SymmetricKey {
        lock.lock()
        if let cachedKey {
            lock.unlock()
            return cachedKey
        }
        lock.unlock()

        if let existing = try loadKeyData() {
            let key = SymmetricKey(data: existing)
            cache(key)
            return key
        }

        let key = SymmetricKey(size: .bits256)
        let data = key.withUnsafeBytes { Data($0) }
        try saveKeyData(data)
        cache(key)
        return key
    }

    private func cache(_ key: SymmetricKey) {
        lock.lock()
        cachedKey = key
        lock.unlock()
    }

    private func loadKeyData() throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw EncryptionServiceError.keychain(status) }
        return result as? Data
    }

    private func saveKeyData(_ data: Data) throws {
        // 密钥只保存到本机 Keychain，iPaste 不提供云同步或远程备份。
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess || status == errSecDuplicateItem else {
            throw EncryptionServiceError.keychain(status)
        }
    }
}
