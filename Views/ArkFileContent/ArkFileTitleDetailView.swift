// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

struct ArkFileTitleDetailView: View {
    let item: ArkFileLibraryContentItem
    let title: String
    let presentation: ArkFileLockedContentPresentation
    let transferStatus: String?
    let actionTitle: String
    let actionSystemImage: String
    let isActionEnabled: Bool
    let licenseEntry: ArkFileContentLicenseEntry?
    var publicNotice: ArkFileContentPublicNotice? = nil
    let primaryAction: () -> Void
    let restoreAction: () -> Void
    let updateBytes: Int64?
    let reviewUpdate: () -> Void
    let repairAction: (() -> Void)?

    private var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: item.sizeBytes, countStyle: .file)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: item.type.systemImage)
                        .font(.title2)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(Color.arkFoam)
                        .frame(width: 48, height: 48)
                        .background(Color.arkHorizon, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.system(.title, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(Color.arkTextPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(presentation.statusTitle, systemImage: presentation.statusSystemImage)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.arkTextMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    if let summary = ArkFileLibraryDiscovery.titleSummary(
                        item.summary, path: item.relativePath, type: item.type
                    ) {
                        Text(summary).font(.body)
                            .foregroundStyle(Color.arkTextPrimary)
                    } else {
                        LabeledContent("Topic", value: item.sampleOriginalSubcategory ?? item.subcategory)
                    }
                    LabeledContent("Format", value: item.type.displayLabel)
                    LabeledContent(item.isInstalled ? "On this device" : "Download size", value: formattedSize)
                        .monospacedDigit()
                    if let variant = item.variantLabel, !variant.isEmpty {
                        LabeledContent("Edition", value: variant)
                    }
                }
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 12) {
                    if let transferStatus {
                        Label(transferStatus, systemImage: "arrow.down.circle")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.arkTextMuted)
                    }
                    Button(action: primaryAction) {
                        Label(actionTitle, systemImage: actionSystemImage)
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.arkPrimary)
                    .disabled(!isActionEnabled)
                    .accessibilityIdentifier("arkfile_title_detail_primary_action")

                    if presentation.accessState == .locked {
                        Text(presentation.message)
                            .font(.subheadline)
                            .foregroundStyle(Color.arkTextMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        if presentation.isRestoreAvailable {
                            Button("Restore Purchases", action: restoreAction)
                                .disabled(!presentation.isRestoreActionEnabled)
                                .frame(minHeight: 44)
                        }
                    } else if presentation.accessState == .downloadable {
                        Text("Your purchase unlocks this title. Downloading saves a copy on this device for use without a connection.")
                            .font(.subheadline)
                            .foregroundStyle(Color.arkTextMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if let publicNotice {
                    NavigationLink {
                        ArkFilePublicContentNoticeView(notice: publicNotice)
                    } label: {
                        Label("Source & Notice", systemImage: "info.circle").frame(minHeight: 44)
                    }
                } else if let licenseEntry {
                    NavigationLink {
                        ArkFileContentLicenseDetailView(entry: licenseEntry)
                    } label: {
                        Label("Source & License", systemImage: "info.circle")
                            .frame(minHeight: 44)
                    }
                }
                if let updateBytes {
                    Button(action: reviewUpdate) {
                        Label("Review update · \(ByteCountFormatter.string(fromByteCount: updateBytes, countStyle: .file))",
                              systemImage: "arrow.triangle.2.circlepath").frame(minHeight: 48)
                    }
                }
                if let repairAction {
                    DisclosureGroup("Trouble opening this title?") {
                        Text("If your copy won’t open, review the replacement and how much space it needs. You can cancel before anything downloads.")
                            .font(.body).foregroundStyle(Color.arkTextPrimary)
                        Button("Repair download", action: repairAction).frame(minHeight: 48)
                    }
                    .frame(minHeight: 48)
                }
            }
            .padding(24)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.arkAppBackground.ignoresSafeArea())
        .tint(Color.arkInteractiveForeground)
        .arkHorizonTitle("About this title")
        .accessibilityIdentifier("arkfile_title_detail")
    }
}
#endif
