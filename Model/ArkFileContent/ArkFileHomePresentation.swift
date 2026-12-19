// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.

import Foundation

enum ArkFileHomeOwnershipMode: Equatable, Sendable {
    case prospective
    case essentialsOwner
    case completeOwner
}

enum ArkFileHomeFirstDownloadAction: Equatable {
    case checkingPurchases
    case restorePurchases
    case chooseDownloads

    static func resolve(
        blocksForAppleAccountCheck: Bool,
        needsPurchaseRecovery: Bool,
        hasResolvedCurrentProof: Bool,
        hasCurrentProof: Bool
    ) -> Self {
        if blocksForAppleAccountCheck || !hasResolvedCurrentProof { return .checkingPurchases }
        if needsPurchaseRecovery || !hasCurrentProof { return .restorePurchases }
        return .chooseDownloads
    }

    var title: String {
        switch self {
        case .checkingPurchases: "Checking Apple Purchases…"
        case .restorePurchases: "Restore Purchases"
        case .chooseDownloads: "Choose Downloads"
        }
    }

    var message: String {
        switch self {
        case .checkingPurchases: "Checking which library is available with this Apple Account."
        case .restorePurchases: "Restore your purchase before choosing downloads. You won’t be charged again."
        case .chooseDownloads: "Your purchase is ready. Choose titles to keep offline on this device."
        }
    }
}

enum ArkFileLibraryBenefits {
    static let textbookCollection = "27 offline educational textbooks"
    static let fullLibraryAdditions = "full Wikipedia, \(textbookCollection) and regional street maps"
}

/// Keeps acquisition copy out of an existing owner's Home experience.
///
/// This state describes confirmed access, not local file authority. Downloaded
/// content remains readable independently of StoreKit, while the Home purchase
/// and upgrade affordances follow the access currently saved for this device.
struct ArkFileHomePresentation: Equatable, Sendable {
    let mode: ArkFileHomeOwnershipMode
    let hasLocalPaidContent: Bool

    static func resolve(
        hasEssentialsAccess: Bool,
        hasCompleteAccess: Bool,
        hasLocalPaidContent: Bool = false
    ) -> ArkFileHomePresentation {
        if hasCompleteAccess {
            return ArkFileHomePresentation(mode: .completeOwner, hasLocalPaidContent: hasLocalPaidContent)
        }
        if hasEssentialsAccess {
            return ArkFileHomePresentation(mode: .essentialsOwner, hasLocalPaidContent: hasLocalPaidContent)
        }
        return ArkFileHomePresentation(mode: .prospective, hasLocalPaidContent: hasLocalPaidContent)
    }

    static func ownerDownloadSummary(_ items: [ArkFileLibraryContentItem]) -> String {
        let ready = items.filter { $0.type != .map && ($0.isInstalled || $0.isSampleContent) }
        // The bundled samples are usable offline even before the first download.
        guard ready.contains(where: { !$0.isSampleContent && !$0.isBundledSampleAsset }) else {
            return "Start with Emergency basics or pick individual titles."
        }
        let count = ArkFileLibraryDiscovery.titleCount(ready)
        return count == 1 ? "1 title ready offline" : "\(count) titles ready offline"
    }

    var showsAcquisitionIntroduction: Bool {
        mode == .prospective && !hasLocalPaidContent
    }

    var heroTitle: String {
        switch mode {
        case .prospective:
            "Your offline library"
        case .essentialsOwner:
            "You own Essentials Library"
        case .completeOwner:
            "You own Full Library"
        }
    }

    var heroCopy: String {
        switch mode {
        case .prospective:
            "Essentials or Full Library. Pay once. Choose what to download."
        case .essentialsOwner:
            "Full Library adds \(ArkFileLibraryBenefits.fullLibraryAdditions)."
        case .completeOwner:
            "Manage which titles and regional maps stay on this device for offline use."
        }
    }

    var heroAccessibilityIdentifier: String {
        switch mode {
        case .prospective:
            "arkfile_acquisition_hero"
        case .essentialsOwner:
            "arkfile_essentials_owner_hero"
        case .completeOwner:
            "arkfile_complete_owner_hero"
        }
    }

    var showsAcquisitionArtwork: Bool {
        mode == .prospective
    }

    var showsPackComparison: Bool {
        mode != .completeOwner
    }

    var showsCompleteOwnerDashboard: Bool {
        mode == .completeOwner
    }

    var showsIncludedSamplesCallout: Bool {
        mode == .prospective
    }

    var showsStandardPackSection: Bool {
        mode != .completeOwner
    }
}

/// Formats only the file-derived titles that ArkFile itself records. Article
/// titles from ZIM and HTML readers retain their original wording.
struct ArkFileHomeReadingPresentation: Equatable {
    let title: String
    let subtitle: String?

    /// Keep technical file names out of the reading experience. Preserve the
    /// user's own bookmark title and show its page or chapter exactly once.
    static func saved(_ entry: ArkFileContentBookmark) -> Self {
        let reading = make(articleTitle: entry.articleTitle, fileName: entry.fileName,
            relativePath: entry.relativePath, contentType: entry.contentType, pageNumber: entry.pageNumber)
        var detail = [reading.subtitle].compactMap { $0 }
        if entry.contentType == .pdf, let number = entry.pageNumber, !reading.title.contains("(Page \(number))") {
            detail.append("Page \(number)")
        } else if entry.contentType == .htmlBook, let chapter = entry.chapterIndex {
            detail.append("Chapter \(chapter + 1)")
        }
        return Self(title: reading.title, subtitle: detail.isEmpty ? nil : detail.joined(separator: " · "))
    }

    static func make(
        articleTitle: String,
        fileName: String,
        relativePath: String,
        contentType: ArkFileLocalContentType,
        pageNumber: Int?
    ) -> Self {
        let fileTitle = ArkFileContentDisplayName.displayName(
            for: fileName,
            relativePath: relativePath
        )
        if articleTitle.isEmpty || articleTitle == fileName {
            return Self(title: fileTitle, subtitle: nil)
        }
        if contentType == .pdf, let pageNumber,
           articleTitle == "\(fileName) (Page \(pageNumber))" {
            return Self(title: "\(fileTitle) (Page \(pageNumber))", subtitle: nil)
        }
        return Self(title: articleTitle, subtitle: articleTitle == fileTitle ? nil : fileTitle)
    }
}
