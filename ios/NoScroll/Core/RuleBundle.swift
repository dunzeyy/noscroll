import CryptoKit
import Foundation

/// A rule bundle is DATA, fetched and verified natively before it ever reaches
/// the WebView. Shipping a new selector must never require an App Store release —
/// that is the whole point, and the reason selector rot does not become a
/// week-long outage the way it does when selectors are hardcoded in the binary.
struct RuleBundle: Codable, Sendable {
    let version: Int
    let minEngine: Int
    var signature: String?
    let services: [String: Service]

    struct Service: Codable, Sendable {
        let match: [String]
        var authAllowList: [String]?
        let surfaces: [String: Surface]
    }

    /// Decoded loosely: the engine is the interpreter, so the shell only needs
    /// the fields it actually shows in settings UI.
    struct Surface: Codable, Sendable {
        let kind: String
        var locked: Bool?
        var defaultEnabled: Bool?
        var label: String?
        var source: String?
    }
}

enum BundleError: Error, LocalizedError {
    case badSignature
    case engineTooOld(required: Int, have: Int)
    case malformed(String)

    var errorDescription: String? {
        switch self {
        case .badSignature:
            return "Rule bundle signature did not verify."
        case let .engineTooOld(required, have):
            return "Rule bundle requires engine \(required); this build has \(have)."
        case let .malformed(detail):
            return "Rule bundle malformed: \(detail)"
        }
    }
}

actor RuleStore {
    static let engineVersion = 1

    private let publicKey: Curve25519.Signing.PublicKey
    init(publicKeyRaw: Data) throws {
        self.publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: publicKeyRaw)
    }

    /// Canonical form for signing: the bundle JSON with `signature` removed,
    /// serialised with sorted keys. Must match tools/sign-bundle.mjs exactly.
    ///
    /// `.withoutEscapingSlashes` is NOT optional here. JSONSerialization escapes
    /// every forward slash as `\/` by default, while JSON.stringify does not —
    /// so without it, the canonical bytes differ by one byte per slash (69 of
    /// them in instagram.json) and EVERY signature fails on device while
    /// passing in both languages' own tests. Verified by
    /// tools/verify-canonical.swift, which exists solely to catch this.
    nonisolated static func canonicalize(_ raw: Data) throws -> Data {
        guard var obj = try JSONSerialization.jsonObject(with: raw) as? [String: Any] else {
            throw BundleError.malformed("top level is not an object")
        }
        obj.removeValue(forKey: "signature")
        return try JSONSerialization.data(
            withJSONObject: obj,
            options: [.sortedKeys, .withoutEscapingSlashes]
        )
    }

    nonisolated func verify(_ raw: Data) throws -> RuleBundle {
        let bundle = try JSONDecoder().decode(RuleBundle.self, from: raw)

        guard bundle.minEngine <= Self.engineVersion else {
            throw BundleError.engineTooOld(required: bundle.minEngine, have: Self.engineVersion)
        }
        guard let sigB64 = bundle.signature, let sig = Data(base64Encoded: sigB64) else {
            throw BundleError.badSignature
        }
        let canonical = try Self.canonicalize(raw)
        guard publicKey.isValidSignature(sig, for: canonical) else {
            throw BundleError.badSignature
        }
        return bundle
    }

}
