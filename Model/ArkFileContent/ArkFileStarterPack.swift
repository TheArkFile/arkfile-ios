// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

import Darwin
import Foundation

/// A shortcut into either purchased library. Only stable IDs and short shelf
/// labels live here. The signed catalog determines editions, paths and sizes.
enum ArkFileStarterPack: String, CaseIterable, Identifiable, Sendable {
    case emergency, power, water, wilderness, home, food, pregnancy

    var id: Self { self }

    var title: String {
        switch self {
        case .emergency: "Emergency basics"
        case .power: "Power outages"
        case .water: "Clean water"
        case .wilderness: "Wilderness survival"
        case .home: "Home preparedness"
        case .food: "Food safety & preservation"
        case .pregnancy: "Pregnancy & birth"
        }
    }

    var subtitle: String {
        switch self {
        case .emergency: "Disaster response, first aid and safe water after an outage or flood."
        case .power: "Drinking water and fire safety when the power is out."
        case .water: "Water treatment, Giardia and cisterns after a flood."
        case .wilderness: "Map reading, navigation and shelter in summer and winter."
        case .home: "Disaster planning, carpentry and storing garden produce."
        case .food: "Home canning and safe handling of meat, poultry and wild game."
        case .pregnancy: "Birth planning and warning signs during pregnancy and after delivery."
        }
    }

    var symbol: String {
        switch self {
        case .emergency: "cross.case.fill"
        case .power: "bolt.fill"
        case .water: "drop.fill"
        case .wilderness: "tent.fill"
        case .home: "house.fill"
        case .food: "carrot.fill"
        case .pregnancy: "heart.fill"
        }
    }

    // A document can serve several packs. Keep a single ID and label for
    // each shared title so an installed copy counts in every relevant pack.
    fileprivate typealias Title = (id: String, name: String)
    private static let cert: Title = ("title-291ae05efa518621caf4781f", "FEMA CERT disaster response manual")
    private static let outageWater: Title = ("title-ca75a041e406a09096e4bd70", "Safe drinking water during an outage")
    private static let cisterns: Title = ("title-e72fb50a3ed3068604a668b2", "Cisterns after floods and heavy rain")
    private static let disinfection: Title = ("title-4c88e83c2108a480ebaeeab9", "EPA emergency drinking water disinfection (2017)")

    var titleIDs: [String] { titles.map(\.id) }
    func title(for id: String) -> String? { titles.first { $0.id == id }?.name }

    fileprivate var titles: [Title] {
        switch self {
        case .emergency:
            [
                Self.cert,
                ("title-0a75ff631bd7dbc5fc9412e5", "Casualty response and first aid"),
                Self.outageWater,
                Self.cisterns
            ]
        case .power:
            [Self.outageWater, Self.cert, Self.disinfection]
        case .water:
            [
                Self.outageWater,
                Self.cisterns,
                Self.disinfection,
                ("title-d277614490c94cbacb4e6f46", "EPA fact sheet on Giardia in drinking water (2002)")
            ]
        case .wilderness:
            [
                ("title-d09791c9229f7a58ec79da6d", "Army map reading and land navigation (1993)"),
                ("title-f0657371b23809fb6ba50dd6", "Marine Corps summer survival (2002)"),
                ("title-711c28b181760339a8ee88ee", "Marine Corps winter survival (2002)")
            ]
        case .home:
            [
                Self.cert,
                ("title-1d634b192d1d03ea88a8b289", "Army carpentry manual (1995)"),
                ("title-2c64a073cc189708633eb2e2", "Canning, freezing and storing garden produce")
            ]
        case .food:
            [
                ("title-174f6033ca799193b2768e0e", "USDA guide to home canning"),
                ("title-9971e7bd13a332c46543ba21", "Wild game safety and preservation"),
                ("title-34a8b437cd20b280dd6902bf", "Chicken from farm to table"),
                ("title-e8c4d159e0c059dc1bcd6398", "Duck and goose from farm to table"),
                ("title-b31f5996a3b559428d835228", "Fresh pork from farm to table"),
                ("title-65b2d58204708af5dea9ede4", "Lamb from farm to table"),
                ("title-e5e4e453d3b679b366b6506b", "Turkey from farm to table")
            ]
        case .pregnancy:
            [
                ("title-de181db50bd142a918e861c6", "Labor planning and birth emergencies"),
                ("title-8d6ec0c9934ce2c12d1d49d5", "Pregnancy and postpartum warning signs")
            ]
        }
    }
}

struct ArkFileStarterPackPlan: Equatable, Identifiable, Sendable {
    struct Entry: Equatable, Identifiable, Sendable {
        enum Status: Equatable, Sendable {
            case missing, onDevice, savedCopy(ArkFileLocalContentItem), individualDownload
        }

        let id: String
        let revisionID: String
        let relativePath: String
        let title: String
        let bytes: Int64
        let status: Status

        var isOnDevice: Bool {
            switch status {
            case .onDevice, .savedCopy: true
            case .missing, .individualDownload: false
            }
        }
    }

    let pack: ArkFileStarterPack
    let binding: ArkFileContentReleaseBinding
    let items: [Entry]

    var id: ArkFileStarterPack { pack }
    var missingIDs: Set<String> { Set(items.filter { $0.status == .missing }.map(\.id)) }
    var individualDownloadCount: Int { items.filter { $0.status == .individualDownload }.count }

    func bytes(for ids: Set<String>) -> Int64 {
        items.reduce(0) { $0 + ($1.status == .missing && ids.contains($1.id) ? $1.bytes : 0) }
    }

    /// Recheck the frozen row just before a single-title download. A readable
    /// copy may have appeared while the confirmation was open.
    func canDownloadIndividually(_ entry: Entry, binding: ArkFileContentReleaseBinding) -> Bool {
        self.binding == binding && entry.status == .individualDownload && items.contains(entry)
    }

    func request(for ids: Set<String>, verified: ArkFileVerifiedContentRelease) throws -> ArkFileContentReleaseRequest {
        guard binding == verified.binding, !ids.isEmpty, ids.isSubset(of: missingIDs) else {
            throw ArkFileContentReleaseError.staleSelection
        }
        return try checkedRequest(items.filter { ids.contains($0.id) }, verified: verified)
    }

    private func checkedRequest(_ entries: [Entry], verified: ArkFileVerifiedContentRelease) throws -> ArkFileContentReleaseRequest {
        let selections = entries.map {
            ArkFileContentRevisionSelection(itemID: $0.id, revisionID: $0.revisionID, mode: .staged)
        }
        // Both tiers can download every selected document under Essentials.
        let request = ArkFileContentReleaseRequest(
            id: UUID(), binding: binding, tier: .lite, selections: selections,
            confirmedAt: Date(), isAdditivePack: true
        )
        _ = try ArkFileContentUpdateCoordinator.additivePackItems(for: request, in: verified)
        return request
    }

    /// Older bulk downloads can be readable without a per-title edition receipt.
    /// Use the library's actual managed document, never a filename-only match,
    /// an imported file or a sample. This grants no update or sharing authority.
    static func readableCopy(
        at relativePath: String, type: String, in library: [ArkFileLocalContentItem],
        isReadable: (URL) -> Bool = ArkFileContentReleaseProvider.isReadableFile
    ) -> ArkFileLocalContentItem? {
        let canonical = ArkFileContentReleaseVerifier.canonicalPath
        let path = canonical(relativePath)
        let matches = library.filter {
            !$0.isSampleContent && !$0.isBundledSampleAsset && canonical($0.relativePath) == path
        }
        guard matches.count == 1, let copy = matches.first,
              copy.type == .pdf || copy.type == .htmlBook, copy.type.rawValue == type,
              isReadable(copy.url) else { return nil }
        return copy
    }

    /// A pack only adds absent files. A stale receipt or occupied path must
    /// still go through the normal single-title flow for any new download.
    static func plans(
        verified: ArkFileVerifiedContentRelease,
        installedIDs: Set<String> = [],
        receiptIDs: Set<String> = [],
        receipts: [String: ArkFileContentReleaseProvider.InstalledRevision] = [:],
        legacyIDs: Set<String> = [],
        occupiedPaths: Set<String> = [],
        library: [ArkFileLocalContentItem] = [],
        isReadable: (URL) -> Bool = ArkFileContentReleaseProvider.isReadableFile
    ) -> [Self] {
        let paths = Set(occupiedPaths.map(ArkFileContentReleaseVerifier.canonicalPath))
        return ArkFileStarterPack.allCases.compactMap { pack in
            var entries: [Entry] = []
            for title in pack.titles {
                guard let item = verified.release.item(title.id) else { return nil }
                let bytes = verified.release.itemBytes(item)
                let status: Entry.Status
                if installedIDs.contains(title.id) {
                    status = .onDevice
                } else if let copy = readableCopy(at: item.catalog.relativePath, type: item.catalog.type,
                                                   in: library, isReadable: isReadable),
                          ArkFileContentUpdateCoordinator.packReceiptAllowsDownload(
                            item, verified: verified, receipts: receipts.filter { $0.key != title.id }
                          ) {
                    status = .savedCopy(copy)
                } else if receiptIDs.contains(title.id) || legacyIDs.contains(title.id)
                            || !ArkFileContentUpdateCoordinator.packReceiptAllowsDownload(
                                item, verified: verified, receipts: receipts)
                            || paths.contains(ArkFileContentReleaseVerifier.canonicalPath(item.catalog.relativePath)) {
                    status = .individualDownload
                } else {
                    status = .missing
                }
                entries.append(.init(id: title.id, revisionID: item.revisionID,
                                     relativePath: item.catalog.relativePath,
                                     title: title.name, bytes: bytes, status: status))
            }
            let plan = Self(pack: pack, binding: verified.binding, items: entries)
            // Validate the whole set, including rows already on this device,
            // against the same independence and size limits as the installer.
            // This preview is never submitted or persisted.
            guard (try? plan.checkedRequest(entries, verified: verified)) != nil else { return nil }
            return plan
        }
    }

    /// Take a new snapshot on presentation and again just before confirmation.
    /// No StoreKit refresh, migration, network request or file mutation.
    @MainActor
    static func currentPlans() -> [Self] {
        let snapshot = ArkFileContentReleaseProvider.shared.snapshot
        guard let verified = snapshot.available,
              let root = try? ArkFileContentPackInstaller.protectedActiveContentRoot() else { return [] }
        let updates = ArkFileContentUpdateCoordinator.shared
        var occupied = Set(ArkFileLocalContentLibrary.shared.allLibraryItems.filter(\.isInstalled).map(\.relativePath))
        switch ArkFileInstalledContentAccess.commitRecordLoadState(at: root) {
        case .absent: break
        case .valid(let record): occupied.formUnion(record.payload.entries.map(\.relativePath))
        case .invalid, .unavailable: return []
        }
        let titleIDs = Set(ArkFileStarterPack.allCases.flatMap(\.titles).map { $0.id })
        for id in titleIDs {
            guard let item = verified.release.item(id) else { continue }
            let path = item.catalog.relativePath
            // Match the activation guard, including unreadable files and dangling symlinks.
            var info = Darwin.stat()
            if Darwin.lstat(root.appendingPathComponent(path).fileSystemPath, &info) == 0 || errno != ENOENT {
                occupied.insert(path)
            }
        }
        return plans(verified: verified, installedIDs: updates.installedItemIDs(),
                     receipts: snapshot.installed, legacyIDs: updates.legacyItemIDs(includeReceipted: true),
                     occupiedPaths: occupied, library: ArkFileLocalContentLibrary.shared.allItems)
    }
}
