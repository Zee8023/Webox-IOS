//
//  BundledSources.swift
//  WeBox for iOS
//
//  Content sources shipped inside the app bundle. They are installed into the
//  library on first launch, so a fresh install already has a working 内容源 with no
//  file import, no document picker and no UTType matching involved.
//
//  Each entry maps a script in Resources/bundled to a stable source id. Bumping
//  `revision` re-installs the source on the next launch and overwrites whatever the
//  user edited, so a corrected script can reach an existing install.
//

import Foundation

enum BundledSources {
    struct Entry {
        let id: String
        let title: String
        let file: String
        let revision: Int
    }

    /// Installed in order. `id` must match the `id` field inside the script.
    static let entries: [Entry] = [
        Entry(id: "tv.dbku.webox", title: "独播库", file: "dbku.webox.js", revision: 1)
    ]

    private static let markerPrefix = "webox.bundled."

    /// Install or refresh every bundled source whose revision has not been applied yet.
    @MainActor
    static func installIfNeeded() {
        let defaults = UserDefaults.standard
        for entry in entries {
            let marker = markerPrefix + entry.id
            if defaults.integer(forKey: marker) >= entry.revision { continue }
            do {
                try install(entry)
                defaults.set(entry.revision, forKey: marker)
                Log.shared.info("已内置内容源 \(entry.id) r\(entry.revision)")
            } catch {
                Log.shared.error("内置内容源 \(entry.id) 失败：\(error.localizedDescription)")
            }
        }
    }

    @MainActor
    private static func install(_ entry: Entry) throws {
        guard let text = ScriptAssets.text(entry.file), !text.isEmpty else {
            throw ScriptError.message("缺少内置脚本 \(entry.file)")
        }

        let fileName = entry.id.replacingOccurrences(of: "/", with: "_") + ".js"
        try text.write(to: Files.scriptsDirectory.appendingPathComponent(fileName),
                       atomically: true, encoding: .utf8)

        let existing = Library.shared.source(id: entry.id)
        let source = ContentSource(
            id: entry.id,
            kind: .javascript,
            name: existing?.name ?? entry.title,
            version: existing?.version ?? "1",
            icon: existing?.icon,
            scriptFile: fileName,
            scriptText: nil,
            sourceURL: existing?.sourceURL,
            payload: nil,
            params: existing?.params ?? [:],
            enabled: true,
            updatedAt: Date(),
            sizeBytes: text.utf8.count
        )
        SourceManager.shared.invalidate(sourceID: entry.id)
        Library.shared.upsert(source)

        // Resolve the real title / version / icon from the script so the library row
        // does not stay on the seed values.
        Task { @MainActor in
            let engine = ScriptEngine(source: source)
            do {
                let metadata = try await engine.prepare()
                var updated = source
                if !metadata.title.isEmpty { updated.name = metadata.title }
                if !metadata.version.isEmpty { updated.version = metadata.version }
                if let icon = metadata.icon, !icon.isEmpty { updated.icon = icon }
                updated.kind = engine.isXPTV ? .xptv : .javascript
                Library.shared.upsert(updated)
            } catch {
                Log.shared.error("内置内容源 \(entry.id) 校验失败：\(error.localizedDescription)")
            }
            SourceManager.shared.invalidate(sourceID: entry.id)
        }
    }
}
