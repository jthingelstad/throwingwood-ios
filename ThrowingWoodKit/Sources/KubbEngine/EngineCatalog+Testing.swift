import CryptoKit
import Foundation

extension EngineCatalog {
  /// The bundled engines and a second, older one made at test time (as the web's tests
  /// make theirs, tests/engine/engine-fixture.mjs): the newest engine's files copied into
  /// `directory` with only the version changed (version.lua and engine.json, its hash
  /// made again), by default `<major>.<minor - 1>.9` (`<major - 1>.99.9` for a `.0`), so it plays exactly as the newest
  /// does but names itself the engine before it. Nothing in the bundle is written. For
  /// tests of the two-engine rule (docs/ENGINES.md) while the app carries one.
  @_spi(Testing) public static func withOlderCopy(in directory: URL, version: String? = nil) throws -> EngineCatalog {
    let from = EngineCatalog.bundled
    let parts = from.newest.split(separator: ".").compactMap { Int($0) }
    guard parts.count == 2 else { throw EngineError.missingSources("no newest engine") }
    // the minor before the newest's, or the last of the major before (3.0's is 2.99.9)
    let version = version ?? (parts[1] > 0 ? "\(parts[0]).\(parts[1] - 1).9" : "\(parts[0] - 1).99.9")
    guard let mm = Engine.majorMinor(version) else { throw EngineError.missingSources("version \(version)") }
    let dir = directory.appending(path: mm)
    let fm = FileManager.default
    try? fm.removeItem(at: dir)
    try fm.createDirectory(at: directory, withIntermediateDirectories: true)
    try fm.copyItem(at: from.newestDirectory, to: dir)
    let versionFile = dir.appending(path: "version.lua")
    let lua = try String(contentsOf: versionFile, encoding: .utf8)
    let changed = lua.replacing(/local VERSION <const> = "[^"]+"/) { _ in #"local VERSION <const> = "\#(version)""# }
    guard changed != lua else { throw EngineError.missingSources("version.lua has no VERSION line") }
    try fm.removeItem(at: versionFile)
    try Data(changed.utf8).write(to: versionFile)
    let manifestFile = dir.appending(path: "engine.json")
    guard var manifest = try JSONSerialization.jsonObject(with: Data(contentsOf: manifestFile)) as? [String: Any],
      var files = manifest["files"] as? [String: Any]
    else { throw EngineError.missingSources("engine.json") }
    files["version.lua"] = SHA256.hash(data: Data(changed.utf8)).map { String(format: "%02x", $0) }.joined()
    manifest["files"] = files
    manifest["version"] = version
    try fm.removeItem(at: manifestFile)
    try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys]).write(to: manifestFile)
    // the made engine is the previous release's: it stands in for the bundle's own older
    // engine, so the catalog carries two, as a build does (docs/ENGINES.md)
    return EngineCatalog(newest: from.newestDirectory, older: [mm: dir])
  }
}
