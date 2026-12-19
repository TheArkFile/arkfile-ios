// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

/// Only the scene and the Library own a typed path. Standalone sheets,
/// including those opened by Weather, keep their own NavigationStack.
extension EnvironmentValues {
    @Entry var arkFieldUsesLibraryPath = false
}

struct ArkFieldLink<Label: View>: View {
    let page: ArkFieldPage
    @ViewBuilder let label: () -> Label
    @Environment(\.arkFieldUsesLibraryPath) private var usesPath

    var body: some View {
        if usesPath {
            NavigationLink(value: ArkFileLibraryRoute.field(page), label: label)
        } else {
            NavigationLink(destination: page, label: label)
        }
    }
}

/// Routes contain stable keys. Family plan contents never enter the path.
enum ArkFieldPage: Hashable, View {
    case directory
    case card(String, query: String)
    case tool(ArkFieldTool, start: ArkToolSection?, remember: Bool)
    case saved, sources, food, paperCopy

    var body: some View {
        switch self {
        case .directory:
            List { ArkToolDirectory() }.arkFieldList().arkHorizonTitle("Tools")
        case .card(let id, let query):
            if let item = ArkFieldSearch.cards[id] {
                ArkGuideReader(item: item, query: query)
            }
        case .tool(let tool, let start, let remember):
            ArkFilePreparednessToolkitView(selectedViewID: start?.rawValue ?? tool.id)
                .onAppear {
                    if remember { UserDefaults.standard.set(tool.rawValue, forKey: "arkfile.toolkit.selected-view.v1") }
                }
        case .saved: ArkSavedGuidePages()
        case .sources: ArkSourceIndex()
        case .food: ArkFoodReference()
        case .paperCopy: ArkPlanPreview(plan: ArkFieldStore.shared.value.family)
        }
    }
}

struct ArkFileSurvivalGuideView: View {
    var initialSectionID: String?
    var initialBlockID: String?

    var body: some View {
        Group {
            if let key = initialBlockID ?? initialSectionID, let item = ArkFieldSearch.cards[key] {
                // Home emergency actions, saved weather and search skip browsing.
                ArkGuideReader(item: item)
            } else {
                ArkGuideHome()
            }
        }
        .tint(Color.arkInteractiveForeground)
    }
}

private struct ArkGuideHome: View {
    @State private var query = ""
    @FocusState private var typing: Bool
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        ScrollViewReader { reader in
            directory(reader)
        }
    }

    private func directory(_ reader: ScrollViewProxy) -> some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Color.arkTextMuted)
                        TextField("Search guides and tools", text: $query,
                                  prompt: Text(textSize.isAccessibilitySize ? "Search" : "Search guides and tools")
                                    .foregroundStyle(Color.arkTextMuted))
                            .accessibilityLabel("Search guides and tools")
                            .focused($typing)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .submitLabel(.search)
                            .onSubmit { typing = false }
                            .accessibilityIdentifier("arkfile_field_search")
                        if typing || !query.isEmpty {
                            Button {
                                query = ""
                                typing = false
                            } label: {
                                Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain).accessibilityLabel("Clear search")
                        }
                    }
                    .padding(.leading, 12)
                    .frame(minHeight: 46)
                    .background(Color.arkAppSurface, in: RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.arkAppBorder))
                    if !typing && query.isEmpty {
                        let layout = textSize >= .xxLarge
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                            : AnyLayout(HStackLayout(spacing: 20))
                        layout {
                            jump(reader).frame(minHeight: 44)
                            if textSize < .xxLarge { Spacer() }
                            ArkFieldLink(page: .directory) {
                                Label("Tools", systemImage: "wrench.and.screwdriver").frame(minHeight: 44)
                            }.buttonStyle(.plain)
                        }
                        .font(.headline).foregroundStyle(Color.arkInteractiveForeground)
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .id("top")
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 10, leading: 3, bottom: 6, trailing: 3))

            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                results
            } else {
                situations
            }
        }
        .arkFieldList()
        .scrollDismissesKeyboard(.immediately)

        .arkHorizonTitle("Survival Guide")
        .accessibilityIdentifier("arkfile_survival_guide_root")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if query.isEmpty {
                    Button { reader.scrollTo("top", anchor: .top) } label: {
                        Image(systemName: "arrow.up.to.line")
                    }.accessibilityLabel("Back to search")
                }
                ArkFieldLink(page: .saved) {
                    Image(systemName: "bookmark")
                }
                .accessibilityLabel("Favorites and recent pages")
                .accessibilityIdentifier("arkfile_field_saved")
            }
        }
    }

    @ViewBuilder private var results: some View {
        let matches = ArkFieldSearch.matches(query)
        let tools = ArkFieldTool.suggestions(query, firstGuide: matches.first)
        if matches.isEmpty && tools.isEmpty {
            ContentUnavailableView("No matches", systemImage: "magnifyingglass",
                                   description: Text("Try power, water, choking, vehicle or family."))
                .listRowBackground(Color.clear)
        }
        if !matches.isEmpty {
            Section("Guide") {
                ForEach(matches.prefix(4), id: \.routeID) { ArkGuideLink(item: $0, query: query) }
            }.arkRows()
        }
        if !tools.isEmpty {
            Section("Tools") {
                ForEach(tools) { tool in
                    ArkToolLink(tool: tool, start: ArkToolSection.target(tool, from: matches.first?.routeID, query: query))
                }
            }.arkRows()
        }
        if matches.count > 4 {
            Section("More in the Guide") {
                ForEach(matches.dropFirst(4), id: \.routeID) { ArkGuideLink(item: $0, query: query) }
            }.arkRows()
        }
    }

    private func jump(_ reader: ScrollViewProxy) -> some View {
        Menu {
            ForEach(ArkFieldSection.allCases) { category in
                Button {
                    reader.scrollTo(category.id, anchor: .top)
                } label: {
                    Label(category.label.title, systemImage: category.label.symbol)
                }
            }
            Button("All topics") { reader.scrollTo("topics", anchor: .top) }
        } label: {
            Label("Jump to", systemImage: "list.bullet")
        }
    }

    private let urgent = ["medical-choking", "medical-bleeding", "medical-cpr", "medical-child-cpr", "fire-home"]

    @ViewBuilder private var situations: some View {
        Section {
            ForEach(urgent, id: \.self) { key in
                if let card = ArkFieldSearch.cards[key] { ArkGuideLink(item: card) }
            }
        } header: {
            Text("Act now").arkFieldHeading()
        } footer: {
            Text("Works offline • U.S. guidance. Try 911 or your local emergency number for immediate danger.")
        }.arkRows()
        Section {
            ForEach(ArkSituation.featured) { situation in
                ArkGuideLink(item: situation.match, illustrated: true)
            }
        } header: {
            Text("Common emergencies").arkFieldHeading()
        }.arkRows()

        ForEach(ArkFieldSection.allCases) { category in
            Section {
                if category == .medical {
                    ForEach(ArkFieldSearch.immediateCare.filter { !urgent.contains($0) && $0 != "medical" }, id: \.self) { key in
                        if let item = ArkFieldSearch.cards[key] { ArkGuideLink(item: item) }
                    }
                }
                ForEach(ArkSituation.all.filter { $0.category == category }) { situation in
                    ArkGuideLink(item: situation.match)
                }
            } header: {
                Label(category.label.title, systemImage: category.label.symbol).arkFieldHeading()
            }.arkRows().id(category.id)
        }
        Section {
            Text("Full chapters").arkFieldHeading()
        }.id("topics").listRowBackground(Color.clear)
        ArkTopicIndex()
    }
}

struct ArkChoiceBar<Choice: Hashable & RawRepresentable>: View where Choice.RawValue == String {
    let options: [Choice]
    @Binding var selection: Choice
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let layout = textSize >= .xxLarge ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 3))
        return layout {
            ForEach(options, id: \.self) { option in
                Button { selection = option } label: {
                    Text(option.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(option == selection ? Color.white : Color.arkTextPrimary)
                        .background(option == selection ? Color.arkPrimary : Color.clear, in: RoundedRectangle(cornerRadius: 11))
                }
                .accessibilityAddTraits(option == selection ? .isSelected : [])
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color.arkAppSurfaceSecondary, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct ArkChoiceSection<Choice: Hashable & RawRepresentable & CaseIterable>: View where Choice.RawValue == String {
    @Binding var selection: Choice
    var body: some View {
        Section {
            ArkChoiceBar(options: Array(Choice.allCases), selection: $selection)
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 5, leading: 3, bottom: 5, trailing: 3))
    }
}

extension View {
    func arkFieldList() -> some View {
        self.listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.arkAppBackground)
            .tint(Color.arkInteractiveForeground)
    }

    func arkRows() -> some View {
        self.listRowBackground(Color.arkAppSurface)
    }

    func arkFieldHeading() -> some View {
        self.font(.system(.title3, design: .serif, weight: .bold))
            .textCase(nil).foregroundStyle(Color.arkTextPrimary)
            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 6, trailing: 0))
    }
}

struct ArkToolDirectory: View {
    var standalone = false

    static let groups: [(String, [ArkFieldTool])] = [
        ("Supplies & equipment", [.plan, .food, .water, .power, .inventory]),
        ("Family & travel", [.family, .message, .bag, .evacuation]),
        ("Lists & sources", [.lists, .references])
    ]

    var body: some View {
        ForEach(Self.groups, id: \.0) { group in
            Section {
                ForEach(group.1) { ArkToolLink(tool: $0, standalone: standalone) }
            } header: { Text(group.0).arkFieldHeading() }.arkRows()
        }
    }
}

struct ArkTopicIndex: View {
    static let groups = [
        ("Emergency & first aid", ["intro", "medical", "special-care"]),
        ("Water, food & hygiene", ["water", "food", "sanitation"]),
        ("Home & power", ["shelter", "fire", "power"]),
        ("Weather & travel", ["hazards", "vehicle", "navigation"]),
        ("Communication & personal safety", ["communications", "security", "psychology"]),
        ("Preparing & rebuilding", ["planning", "recovery", "sources"])
    ]

    var body: some View {
        ForEach(Self.groups, id: \.0) { group in
            Section {
                ForEach(group.1, id: \.self) { key in
                    if let item = ArkFieldSearch.cards[key] { ArkGuideLink(item: item) }
                }
            } header: { Text(group.0).arkFieldHeading() }.arkRows()
        }
    }
}

struct ArkGuideLink: View {
    let item: ArkFileGuideSearchMatch
    var illustrated = false
    var query = ""

    var body: some View {
        ArkFieldLink(page: .card(item.routeID, query: query)) {
            HStack(spacing: 12) {
                if illustrated {
                    ArkFilePackIllustration(pack: illustration)
                        .frame(width: 54, height: 54).accessibilityHidden(true)
                } else {
                    Image(systemName: item.systemImage).foregroundStyle(Color.arkInteractiveForeground)
                        .frame(width: 24).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title).font(.body.weight(.semibold)).foregroundStyle(Color.arkTextPrimary)
                    if illustrated {
                        Text(summary).font(.subheadline).foregroundStyle(Color.arkTextMuted)
                    }
                }.fixedSize(horizontal: false, vertical: true)
            }.frame(minHeight: 44)
        }
        .accessibilityIdentifier("arkfile_field_\(item.routeID)")
    }

    private var illustration: ArkFileStarterPack {
        switch item.id {
        case "situation-outage": .power
        case "situation-water-notice": .water
        case "situation-basement": .home
        default: .emergency
        }
    }

    private var summary: String {
        switch item.id {
        case "situation-outage": "Food, medical devices and heat"
        case "situation-water-notice": "Boil, do not drink or do not use"
        case "situation-basement": "Electricity and safe reentry"
        default: "Family, medication and pets"
        }
    }
}
#endif
