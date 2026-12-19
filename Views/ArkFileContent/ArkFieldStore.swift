// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import Foundation
import Observation

/// Personal information stays under Library, outside Documents and the Application Support
/// tree whose background-read protection migration would weaken this file.
/// Absence, lock, corruption and newer file formats have different consequences.
struct ArkFieldData: Codable, Equatable {
    var version = 1
    var favorites: Set<String> = []
    var recent: [String] = []
    var savesHistory = true
    var family = ArkFamilyPlan()
    var inventory: [ArkSupplyEntry] = []
    var packed: Set<String> = []

    private enum CodingKeys: CodingKey {
        case version, favorites, recent, savesHistory, family, inventory, packed
    }

    init() {}

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        version = try fields.decode(Int.self, forKey: .version)
        guard version == 1 else { throw CocoaError(.fileReadUnknown) }
        favorites = try fields.decodeIfPresent(Set<String>.self, forKey: .favorites) ?? []
        recent = try fields.decodeIfPresent([String].self, forKey: .recent) ?? []
        savesHistory = try fields.decodeIfPresent(Bool.self, forKey: .savesHistory) ?? true
        family = try fields.decodeIfPresent(ArkFamilyPlan.self, forKey: .family) ?? .init()
        inventory = try fields.decodeIfPresent([ArkSupplyEntry].self, forKey: .inventory) ?? []
        packed = try fields.decodeIfPresent(Set<String>.self, forKey: .packed) ?? []
    }
}

struct ArkFamilyPlan: Codable, Equatable {
    var nearby = ""
    var away = ""
    var contacts = ""
    var route = ""
    var backup = ""
    var needs = ""

    static var fields: [(String, WritableKeyPath<Self, String>)] { [
        ("Meet outside home", \.nearby), ("Meet outside the neighborhood", \.away),
        ("Out-of-area contact and phone numbers", \.contacts), ("Destination and route", \.route),
        ("Alternate route or transport", \.backup), ("Family, access and pet arrangements", \.needs)
    ] }

    var isEmpty: Bool {
        Self.fields.allSatisfy { self[keyPath: $0.1].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

struct ArkSupplyEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var quantity = 1
    var unit = ArkSupplyUnit.items
    // Civil date on the package, independent of time zone.
    var review: ArkReviewDay?
}

struct ArkReviewDay: Codable, Equatable, Comparable {
    let year: Int
    let month: Int
    let day: Int

    init(_ date: Date, zone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        year = calendar.component(.year, from: date)
        month = calendar.component(.month, from: date)
        day = calendar.component(.day, from: date)
    }

    var date: Date? {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}

@MainActor @Observable
final class ArkFieldStore {
    static let shared = ArkFieldStore(root: URL.libraryDirectory)
    static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtection]
    let url: URL
    private(set) var value = ArkFieldData()
    private(set) var unavailable = false
    private(set) var message: String?

    init(root: URL) {
        url = root.appending(path: "ArkFilePrivatePlans", directoryHint: .isDirectory)
            .appending(path: "field-v1.json")
        reload()
    }

    func reload() {
        let bytes: Data
        do {
            bytes = try Data(contentsOf: url)
        } catch CocoaError.fileReadNoSuchFile {
            value = ArkFieldData()
            unavailable = false
            message = nil
            return
        } catch {
            unavailable = true
            message = "Saved plans are unavailable. Unlock this device and try again. The original file is unchanged."
            return
        }
        do {
            value = try JSONDecoder().decode(ArkFieldData.self, from: bytes)
            unavailable = false
            message = nil
        } catch {
            unavailable = true
            message = "This version of ArkFile can’t read your saved plans. Check for an app update. The original file is unchanged."
        }
    }

    /// One store serializes small, discrete edits across windows. Never write
    /// after a failed read and never display a change as saved if it failed.
    @discardableResult
    func update(_ edit: (inout ArkFieldData) -> Void) -> Bool {
        guard !unavailable else { return false }
        var next = value
        edit(&next)
        if next == value { return true }
        do {
            var directory = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                    attributes: [.protectionKey: FileProtectionType.complete])
            var flags = URLResourceValues()
            flags.isExcludedFromBackup = true
            try directory.setResourceValues(flags)
            try JSONEncoder().encode(next).write(to: url, options: Self.writeOptions)
            value = next
            message = nil
            return true
        } catch {
            message = "Couldn’t save on this device. Make sure the device is unlocked and has free space, then try again."
            return false
        }
    }

    func record(_ key: String) {
        guard value.savesHistory else { return }
        update { data in
            data.recent = [key] + data.recent.filter { $0 != key }.prefix(11)
        }
    }
}
#endif
