// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI
import CoreText
import PDFKit
import UniformTypeIdentifiers

struct ArkFamilySections: View {
    private let store = ArkFieldStore.shared
    @Binding var editor: ArkToolkitEditor?
    @State private var deleting = false

    var body: some View {
        ArkFieldSaveStatus()
        if !store.unavailable {
            Section {
                if !store.value.family.isEmpty {
                    ForEach(ArkFamilyPlan.fields, id: \.0) { label, key in
                        let value = store.value.family[keyPath: key]
                        if !value.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(label).font(.subheadline).foregroundStyle(Color.arkTextMuted)
                                Text(verbatim: value).textSelection(.enabled).privacySensitive()
                            }.fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else {
                    Text("Agree on two meeting places, an out-of-area contact and a backup route. Keep a paper copy with each person.")
                }
                Button {
                    editor = .plan(store.value.family)
                } label: {
                    Label(store.value.family.isEmpty ? "Create family plan" : "Edit plan", systemImage: "pencil")
                        .frame(minHeight: 44)
                }.accessibilityIdentifier("arkfile_family_edit")
            } footer: {
                Text("Private to this installation. Anyone with access to this app can read the plan. It isn’t in Local Sharing or device backups. Keep a separate copy before removing the app.")
            }.arkRows()

            Section {
                ArkFieldLink(page: .paperCopy) {
                    Label(store.value.family.isEmpty ? "Print a blank plan" : "Preview, print or share", systemImage: "printer")
                        .frame(minHeight: 44)
                }.accessibilityIdentifier("arkfile_family_preview")
                ArkToolLink(tool: .message)
                ArkToolLink(tool: .bag)
            } footer: {
                Text("Use current official evacuation routes. Leave promptly when ordered.")
            }.arkRows()
            if !store.value.family.isEmpty {
                Section {
                    Button("Delete family plan", role: .destructive) { deleting = true }
                        .confirmationDialog("Delete the family plan from this device?", isPresented: $deleting,
                                            titleVisibility: .visible) {
                            Button("Delete plan", role: .destructive) { store.update { $0.family = .init() } }
                        }
                }.arkRows()
            }
            ArkSourcesSection(sources: [.family, .reunite, .access, .pets])
        }
    }
}

struct ArkFamilyEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    private let store = ArkFieldStore.shared
    @State private var draft: ArkFamilyPlan
    @State private var discard = false
    private let original: ArkFamilyPlan

    init(plan: ArkFamilyPlan) {
        original = plan
        _draft = State(initialValue: plan)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Use short notes. Leave out passwords, ID numbers and private medical details.")
                        .font(.subheadline)
                }.arkRows()
                ForEach(Array(ArkFamilyPlan.fields.enumerated()), id: \.offset) { index, field in
                    let (label, key) = field
                    Section {
                        TextField(label, text: Binding(
                            get: { draft[keyPath: key] },
                            set: { draft[keyPath: key] = String($0.prefix(400)) }
                        ), axis: .vertical)
                        .lineLimit(2...8)
                        .autocorrectionDisabled()
                        .privacySensitive()
                        .accessibilityIdentifier("arkfile_plan_field_\(index)")
                    } header: {
                        Text(label)
                    } footer: {
                        if draft[keyPath: key].count >= 350 {
                            Text("\(draft[keyPath: key].count) of 400 characters")
                        }
                    }.arkRows()
                }
                if store.value.family != original {
                    Text("The plan changed in another window. Cancel and reopen the latest version.")
                        .foregroundStyle(Color.arkEmergency)
                }
                ArkFieldSaveStatus()
            }
            .arkFieldList()
            .arkHorizonTitle("Family plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if draft == original { dismiss() } else { discard = true }
                    }
                    .confirmationDialog("Discard changes?", isPresented: $discard, titleVisibility: .visible) {
                        Button("Discard changes", role: .destructive) { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard store.value.family == original else { return }
                        if store.update({ $0.family = draft }) { dismiss() }
                    }
                    .disabled(store.unavailable || draft.isEmpty || store.value.family != original)
                    .accessibilityIdentifier("arkfile_family_save")
                }
            }
            .overlay {
                if phase != .active { Color.arkAppBackground.ignoresSafeArea() }
            }
        }
        .interactiveDismissDisabled(draft != original)
    }
}

/// The app creates the preview in memory. After an explicit share, the
/// system and the chosen recipient may create their own copies.
struct ArkPlanPDF: Transferable, Identifiable {
    let id = UUID()
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { $0.data }
            .suggestedFileName("ArkFile Family Plan.pdf")
    }

    @MainActor
    init(plan: ArkFamilyPlan, date: Date = .now) {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let content = CGRect(x: 42, y: 112, width: 528, height: 615)
        let ink = UIColor(red: 0.05, green: 0.21, blue: 0.22, alpha: 1)
        let text = NSMutableAttributedString()
        let heading = NSMutableParagraphStyle()
        heading.paragraphSpacing = 4
        heading.paragraphSpacingBefore = 10
        let body = NSMutableParagraphStyle()
        body.lineSpacing = 2
        body.paragraphSpacing = 5

        for (label, key) in ArkFamilyPlan.fields {
            let entry = plan[keyPath: key].trimmingCharacters(in: .whitespacesAndNewlines)
            text.append(NSAttributedString(string: label + "\n", attributes: [
                .font: UIFont.boldSystemFont(ofSize: 14), .foregroundColor: ink, .paragraphStyle: heading
            ]))
            let blank = String(repeating: "_", count: 56)
            text.append(NSAttributedString(string: (entry.isEmpty ? "\(blank)\n\(blank)" : entry) + "\n", attributes: [
                .font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.black, .paragraphStyle: body
            ]))
        }

        let setter = CTFramesetterCreateWithAttributedString(text)
        let path = CGPath(rect: CGRect(x: content.minX, y: page.height - content.maxY,
                                       width: content.width, height: content.height), transform: nil)
        data = UIGraphicsPDFRenderer(bounds: page).pdfData { renderer in
            var offset = 0
            var number = 0
            while offset < text.length {
                renderer.beginPage()
                number += 1
                let title = "Family emergency plan" as NSString
                title.draw(at: CGPoint(x: 42, y: 38), withAttributes: [
                    .font: UIFont.boldSystemFont(ofSize: 23), .foregroundColor: ink
                ])
                let line = "ArkFile  /  \(date.formatted(date: .long, time: .omitted))  /  Page \(number)" as NSString
                let fine: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: ink]
                line.draw(at: CGPoint(x: 43, y: 74), withAttributes: fine)
                let context = renderer.cgContext
                context.setFillColor(ink.cgColor)
                context.fill(CGRect(x: 42, y: 99, width: 528, height: 2))
                context.saveGState()
                context.textMatrix = .identity
                context.translateBy(x: 0, y: page.height)
                context.scaleBy(x: 1, y: -1)
                let frame = CTFramesetterCreateFrame(setter, CFRange(location: offset, length: 0), path, nil)
                CTFrameDraw(frame, context)
                context.restoreGState()
                let footer = "Keep private. Follow current official orders. For immediate danger call 911 in the U.S. or local emergency services." as NSString
                footer.draw(in: CGRect(x: 42, y: 738, width: 528, height: 40), withAttributes: fine)
                let visible = CTFrameGetVisibleStringRange(frame).length
                guard visible > 0 else { break }
                offset += visible
            }
        }
    }
}

struct ArkPlanPreview: View {
    let plan: ArkFamilyPlan
    @State private var document: ArkPlanPDF?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(spacing: 14) {
            Text("This copy includes everything on the plan. Share only with someone you trust.")
                .font(.subheadline).padding(.horizontal)
            if let document {
                ArkPlanDocument(data: document.data).id(document.id)
                ShareLink(item: document, preview: SharePreview("Family emergency plan")) {
                    Label("Print or share PDF", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                }
                .accessibilityIdentifier("arkfile_family_share")
            } else {
                ProgressView()
            }
        }
        .padding(.vertical, 12)
        .background(Color.arkAppBackground)
        .arkHorizonTitle("Paper copy")
        .overlay { if phase != .active { Color.arkAppBackground.ignoresSafeArea() } }
        // A saved edit or deletion must replace both the visible and shareable copy.
        .onChange(of: plan, initial: true) { _, current in document = ArkPlanPDF(plan: current) }
    }
}

private struct ArkPlanDocument: UIViewRepresentable {
    let data: Data
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = PDFDocument(data: data)
        return view
    }
    func updateUIView(_ uiView: PDFView, context: Context) {}
}

struct ArkCheckInDraft: Equatable {
    var status = ""
    var location = ""
    var next = ""

    var message: String {
        [status, location, next].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

struct ArkCheckInSections: View {
    @Binding var draft: ArkCheckInDraft
    var body: some View {
        Section {
            Label("For immediate danger, call emergency services. This draft cannot summon help.",
                  systemImage: "exclamationmark.triangle")
                .foregroundStyle(Color.arkEmergency).font(.subheadline.weight(.semibold))
        }.arkRows()
        Section {
            field("Who’s here and how we’re doing", $draft.status, id: "status")
            field("Our location or destination", $draft.location, id: "location")
            field("Next check-in or what we need", $draft.next, id: "next")
        } header: {
            Text("Write an update").arkFieldHeading()
        } footer: {
            Text("No location is added automatically. The draft clears when you leave or the app goes into the background.")
        }.arkRows()
        Section {
            if draft.message.isEmpty {
                Text("Example — We’re together at the library. We’ll check in at 6 pm.")
                    .foregroundStyle(Color.arkTextMuted)
            } else {
                Text(verbatim: draft.message).privacySensitive().textSelection(.enabled)
                ShareLink(item: draft.message) {
                    Label("Choose how to share", systemImage: "square.and.arrow.up").frame(minHeight: 44)
                }.accessibilityIdentifier("arkfile_message_share")
                Button("Clear draft", role: .destructive) { draft = .init() }
            }
        } header: {
            Text("Preview")
        } footer: {
            Text("Send it yourself and check delivery. A connection may be required. Only share with trusted contacts.")
        }.arkRows()
    }

    private func field(_ title: String, _ binding: Binding<String>, id: String) -> some View {
        TextField(title, text: binding, axis: .vertical)
            .lineLimit(1...4)
            .privacySensitive()
            .accessibilityIdentifier("arkfile_message_\(id)")
            .onChange(of: binding.wrappedValue) { _, text in
                if text.count > 180 { binding.wrappedValue = String(text.prefix(180)) }
            }
    }
}
#endif
