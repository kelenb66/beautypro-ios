//
//  Manifest.swift
//  可乐美化包 Pro — 替换清单
//
//  by可乐
//

import Foundation

struct ManifestEntry: Codable {
    let name: String
    let relative: String
    let source: String
    let size: Int64
    let sha256: String
    let kind: String
}

struct ManifestFile: Codable {
    let project: String
    let bundleID: String
    let author: String
    let appVersion: String
    let mode: String
    let generatedAt: String
    let sourceLabel: String
    let note: String
    let entries: [ManifestEntry]
}

enum ManifestWriter {

    static func build(entries: [ManifestEntry],
                      mode: BridgeMode,
                      sourceLabel: String,
                      note: String) -> ManifestFile {
        ManifestFile(
            project: "可乐美化包 Pro",
            bundleID: "com.cola.beautypro",
            author: "by可乐",
            appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0",
            mode: mode.rawValue,
            generatedAt: FileOps.isoNow(),
            sourceLabel: sourceLabel,
            note: note,
            entries: entries
        )
    }

    @discardableResult
    static func write(_ manifest: ManifestFile, to url: URL) -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(manifest) else { return false }
        do {
            try FileOps.ensureDirectory(url.deletingLastPathComponent())
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    static func read(_ url: URL) -> ManifestFile? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ManifestFile.self, from: data)
    }
}
