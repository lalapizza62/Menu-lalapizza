import Foundation
import Security

/// Secrets dans le trousseau de l'iPhone, jamais dans un fichier.
enum Coffre {
    private static func base(_ nom: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "CoachPhoto", kSecAttrAccount as String: nom]
    }
    static func lire(_ nom: String) -> String {
        var q = base(nom); q[kSecReturnData as String] = true
        var r: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return "" }
        return String(decoding: d, as: UTF8.self)
    }
    static func ecrire(_ nom: String, _ valeur: String) {
        SecItemDelete(base(nom) as CFDictionary)
        guard !valeur.isEmpty else { return }
        var q = base(nom); q[kSecValueData as String] = Data(valeur.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}
