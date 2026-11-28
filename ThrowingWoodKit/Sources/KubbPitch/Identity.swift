import Foundation
import Security

// Who this device is on one pitch (the pitch protocol's revision 2, the web repository's
// backend/pitch-server/PROTOCOL.md section 3a; the web's `pitchIdentity` in
// src/net/pitch-client.js). The member id is a public name; the key the pitch mints on the
// first revision 2 join is the credential, kept for that pitch only and shown on every
// later join and reconnect, including after the app is opened again. A key is never logged,
// printed, sent anywhere but that pitch's own `join`, or put in a report.

/// One pitch's kept member: its id, and the key the pitch minted for it (nil: a member an
/// older build made, which has none and is joined by its id alone).
public struct PitchIdentity: Equatable, Sendable {
  public let member: String
  public let key: String?
  public init(member: String, key: String?) {
    self.member = member
    self.key = key
  }
}

/// Where a device keeps its member of each pitch, a player's apart from a watcher's.
@MainActor public protocol PitchIdentityStore: AnyObject {
  func load(pitch: String, observing: Bool) -> PitchIdentity?
  func save(pitch: String, observing: Bool, _ identity: PitchIdentity)
  func forget(pitch: String, observing: Bool)
}

/// A player's members in the Keychain (this device only, after its first unlock), one item
/// per pitch: service `com.throwingwood.pitch`, account the pitch's code. A watcher's are
/// kept for the app's run only (`ObserverPitchIdentities`), as a watcher's id is.
@MainActor public final class KeychainPitchIdentities: PitchIdentityStore {
  public static let shared = KeychainPitchIdentities()
  let service: String
  public init(service: String = "com.throwingwood.pitch") { self.service = service }

  private func query(_ pitch: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
      kSecAttrAccount as String: pitch,
    ]
  }
  public func load(pitch: String, observing: Bool) -> PitchIdentity? {
    guard !observing else { return ObserverPitchIdentities.shared.load(pitch: pitch, observing: true) }
    var q = query(pitch)
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
    return Self.decode(data)
  }
  public func save(pitch: String, observing: Bool, _ identity: PitchIdentity) {
    guard !observing else { return ObserverPitchIdentities.shared.save(pitch: pitch, observing: true, identity) }
    let data = Self.encode(identity)
    let found = SecItemUpdate(query(pitch) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    guard found == errSecItemNotFound else { return }
    var add = query(pitch)
    add[kSecValueData as String] = data
    add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(add as CFDictionary, nil)
  }
  public func forget(pitch: String, observing: Bool) {
    guard !observing else { return ObserverPitchIdentities.shared.forget(pitch: pitch, observing: true) }
    SecItemDelete(query(pitch) as CFDictionary)
  }

  static func encode(_ i: PitchIdentity) -> Data {
    Data(JS.object([("member", .string(i.member)), ("key", i.key.map(JS.string) ?? .null)]).ascii.utf8)
  }
  static func decode(_ data: Data) -> PitchIdentity? {
    guard let node = try? JSONNode.parse(String(decoding: data, as: UTF8.self)),
      let member = node["member"]?.string, PitchClient.validMember(member)
    else { return nil }
    return PitchIdentity(member: member, key: node["key"]?.string)
  }
}

/// Members kept in memory: a watcher's for the app's run (the web keeps one for the tab),
/// and every member in tests.
@MainActor public final class ObserverPitchIdentities: PitchIdentityStore {
  public static let shared = ObserverPitchIdentities()
  private var kept: [String: PitchIdentity] = [:]
  public init() {}
  private func slot(_ pitch: String, _ observing: Bool) -> String { (observing ? "watch." : "") + pitch }
  public func load(pitch: String, observing: Bool) -> PitchIdentity? { kept[slot(pitch, observing)] }
  public func save(pitch: String, observing: Bool, _ identity: PitchIdentity) { kept[slot(pitch, observing)] = identity }
  public func forget(pitch: String, observing: Bool) { kept[slot(pitch, observing)] = nil }
}

// MARK: - The blind throw to go's reveals (engine 1.5.0)

/// Where a device keeps the blind throw to go's reveals it holds for a pitch's match, from
/// before its commitment is sent until its baton is in: an app closed between the
/// commitment and the reveal would otherwise leave the round waiting for good (the web
/// keeps them per pitch too). Never in iCloud, never logged.
@MainActor public protocol PitchRevealStore: AnyObject {
  func load(pitch: String) -> (n: Int, reveals: [String: JSONText])?
  func save(pitch: String, n: Int, reveals: [String: JSONText])
  func forget(pitch: String)
}

/// The reveals in the Keychain, this device only: service `com.throwingwood.pitch.reveal`,
/// account the pitch's code.
@MainActor public final class KeychainPitchReveals: PitchRevealStore {
  public static let shared = KeychainPitchReveals()
  let service: String
  public init(service: String = "com.throwingwood.pitch.reveal") { self.service = service }
  private func query(_ pitch: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
      kSecAttrAccount as String: pitch,
    ]
  }
  public func load(pitch: String) -> (n: Int, reveals: [String: JSONText])? {
    var q = query(pitch)
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
    return MemoryPitchReveals.decode(data)
  }
  public func save(pitch: String, n: Int, reveals: [String: JSONText]) {
    guard !reveals.isEmpty else { return forget(pitch: pitch) }
    let data = MemoryPitchReveals.encode(n, reveals)
    let found = SecItemUpdate(query(pitch) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    guard found == errSecItemNotFound else { return }
    var add = query(pitch)
    add[kSecValueData as String] = data
    add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(add as CFDictionary, nil)
  }
  public func forget(pitch: String) { SecItemDelete(query(pitch) as CFDictionary) }
}

/// The reveals in memory (tests).
@MainActor public final class MemoryPitchReveals: PitchRevealStore {
  private var kept: [String: Data] = [:]
  public init() {}
  public func load(pitch: String) -> (n: Int, reveals: [String: JSONText])? { kept[pitch].flatMap(Self.decode) }
  public func save(pitch: String, n: Int, reveals: [String: JSONText]) {
    kept[pitch] = reveals.isEmpty ? nil : Self.encode(n, reveals)
  }
  public func forget(pitch: String) { kept[pitch] = nil }

  static func encode(_ n: Int, _ reveals: [String: JSONText]) -> Data {
    Data(
      JS.object([("n", .int(n)), ("reveals", .object(reveals.sorted { $0.key < $1.key }.map { ($0.key, JS.raw($0.value)) }))])
        .ascii.utf8)
  }
  static func decode(_ data: Data) -> (n: Int, reveals: [String: JSONText])? {
    guard let node = try? JSONNode.parse(String(decoding: data, as: UTF8.self)), let n = node["n"]?.int else { return nil }
    var out: [String: JSONText] = [:]
    for (side, r) in node["reveals"]?.members ?? [] where side == "A" || side == "B" { out[side] = r.raw }
    return (n, out)
  }
}
