// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

import Foundation

extension ArkFileContentReleaseProvider {
    /// The commit owns the files. An edition receipt describes those files
    /// and can outlive them so bookmarks and redownloads keep their identity.
    struct InstalledFiles {
        private let byPath: [String: [ArkFileInstalledContentAccess.CommitEntry]]

        init(_ entries: [ArkFileInstalledContentAccess.CommitEntry]) {
            byPath = Dictionary(grouping: entries) {
                ArkFileContentReleaseVerifier.canonicalPath($0.relativePath)
            }
        }

        func entry(at path: String) -> ArkFileInstalledContentAccess.CommitEntry? {
            guard let matches = byPath[ArkFileContentReleaseVerifier.canonicalPath(path)],
                  matches.count == 1, matches[0].relativePath == path else { return nil }
            return matches[0]
        }

        func matches(
            _ files: [ArkFileContentRelease.File],
            isReadable: (String) -> Bool
        ) -> Bool {
            !files.isEmpty && files.allSatisfy { file in
                guard let entry = entry(at: file.relativePath),
                      entry.byteCount == file.sizeBytes,
                      entry.sha256?.lowercased() == file.sha256.lowercased()
                else { return false }
                return isReadable(file.relativePath)
            }
        }
    }

    static func isReadableFile(at url: URL) -> Bool {
        guard case .committed = ArkFileInstalledContentAccess.decision(for: url) else { return false }
        return ArkFileInstalledContentAccess.resolvedURLForReading(url) != nil
    }

    /// One definition of "installed" for discovery, updates and starter packs.
    /// Regional maps also need the shared foundation, but must never own it.
    func liveItemIDs(
        _ receipts: [String: InstalledRevision], files: InstalledFiles, root: URL,
        requiringSharedFiles: Bool = true, isReadable: (URL) -> Bool = ArkFileContentReleaseProvider.isReadableFile
    ) -> Set<String> {
        var releases: [ArkFileContentReleaseBinding: ArkFileVerifiedContentRelease] = [:]
        var readable: [String: Bool] = [:]
        func canRead(_ path: String) -> Bool {
            if let result = readable[path] { return result }
            let result = isReadable(root.appendingPathComponent(path))
            readable[path] = result
            return result
        }
        return Set(receipts.compactMap { id, receipt in
            guard id == receipt.itemID, files.matches(receipt.files, isReadable: canRead) else { return nil }
            if requiringSharedFiles {
                guard let verified = releases[receipt.binding] ?? (try? verifiedRelease(receipt.binding)),
                      let item = verified.release.item(id) else { return nil }
                releases[receipt.binding] = verified
                let shared = Set(item.groupIDs).subtracting([item.primaryGroupID])
                if !shared.isEmpty && !files.matches(verified.release.files(for: shared), isReadable: canRead) {
                    return nil
                }
            }
            return id
        })
    }

    /// Translate verified public Choose Downloads installs into the same
    /// edition records as per-title downloads. Never infer the completion of
    /// a signed update from a committed dependency or a paused transaction.
    static func reconciledInstallations(
        baseline: ArkFileVerifiedContentRelease,
        migrations: [Migration.Entry],
        installed: [String: InstalledRevision],
        entries: [ArkFileInstalledContentAccess.CommitEntry],
        isReadable: (String) -> Bool
    ) -> [String: InstalledRevision] {
        let files = InstalledFiles(entries)
        let canonical = ArkFileContentReleaseVerifier.canonicalPath
        var claimed = Set(installed.values.flatMap { receipt in
            ([receipt.catalog.relativePath] + receipt.legacyPaths + receipt.files.map(\.relativePath)).map(canonical)
        })
        // Signed regional installs also deliver a separately listed map
        // foundation. Only a completed region from this very release can
        // identify it. A partial transfer alone never produces a receipt.
        func isCompletedFoundation(_ item: ArkFileContentRelease.Item) -> Bool {
            guard baseline.release.group(item.primaryGroupID)?.kind == "map-core" else { return false }
            return installed.values.contains { receipt in
                guard receipt.binding == baseline.binding, receipt.catalog.type == "map",
                      let region = baseline.release.item(receipt.itemID),
                      region.revisionID == receipt.revisionID,
                      region.primaryGroupID != item.primaryGroupID,
                      region.groupIDs.contains(item.primaryGroupID) else { return false }
                return files.matches(baseline.release.files(for: Set(region.groupIDs)), isReadable: isReadable)
            }
        }
        var next = installed
        for (id, candidates) in Dictionary(grouping: migrations, by: \.itemID) where installed[id] == nil {
            guard let item = baseline.release.item(id) else { continue }
            let primary = baseline.release.files(for: [item.primaryGroupID])
            let matches = candidates.filter { $0.matches(item, primary: primary) }
            guard matches.count == 1, let match = matches.first,
                  files.matches(primary, isReadable: isReadable) else { continue }
            let signed = primary.compactMap { files.entry(at: $0.relativePath)?.manifestProvenance }
                .filter { $0.manifestID.hasPrefix("v2-") }
            if !signed.isEmpty {
                guard signed.count == primary.count, signed.allSatisfy({
                    $0.manifestID == "v2-" + baseline.binding.releaseID &&
                        $0.semanticFingerprint == baseline.binding.releaseSHA256
                }), isCompletedFoundation(item) else { continue }
            }
            let shared = Set(item.groupIDs).subtracting([item.primaryGroupID])
            if !shared.isEmpty && !files.matches(baseline.release.files(for: shared), isReadable: isReadable) {
                continue
            }
            let paths = Set(([item.catalog.relativePath, match.legacyRelativePath] + primary.map(\.relativePath)).map(canonical))
            guard paths.isDisjoint(with: claimed) else { continue }
            claimed.formUnion(paths)
            next[id] = InstalledRevision(itemID: id, revisionID: item.revisionID,
                binding: baseline.binding, catalog: item.catalog, publicNotice: item.publicNotice,
                files: primary, legacyPaths: canonical(match.legacyRelativePath) == canonical(item.catalog.relativePath)
                    ? [] : [match.legacyRelativePath])
        }
        return next
    }
}
