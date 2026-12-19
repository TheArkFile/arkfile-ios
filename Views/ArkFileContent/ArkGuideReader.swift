// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

struct ArkGuideReader: View {
    let item: ArkFileGuideSearchMatch
    var query = ""
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var systemSize
    @AppStorage("arkfile.guide.largeText") private var largeText = false
    @State private var focus = false
    private let store = ArkFieldStore.shared
    @State private var showTreatment = false
    @State private var treatment = ToolkitTreatment()
    @State private var people = 1
    @State private var gallons = 0
    @State private var food = ""
    @State private var frozen = false
    @Environment(\.scenePhase) private var phase

    private var section: ArkFileSurvivalGuideSection? {
        ArkFieldSearch.sections.first { $0.id == item.id }
    }

    var body: some View {
        List {
            if let situation = ArkSituation.find(item.id) {
                situationPage(situation)
            } else if let section {
                if let block = section.blocks.first(where: { $0.id == item.blockID }) {
                    if block.id == "medical-cpr" { variations(["medical-child-cpr"]) }
                    reference(block, section)
                    if let id = Self.continuations[block.id], let procedure = ArkSituation.find(id) {
                        stages(procedure)
                        if !focus { ArkSourcesSection(sources: procedure.sources) }
                    }
                    variations(Self.companions(for: block.id))
                    if !focus {
                        relatedTools(Self.tools(for: block.id))
                        if block.id == "medical-bleeding" { ArkSourcesSection(sources: [.pressure, .shock]) }
                        if Self.continuations[block.id] == nil, let diagram = ArkFieldDiagram.forPage(block.id) {
                            ArkSourcesSection(sources: diagram.sources)
                        }
                    }
                } else {
                    if section.id == "sources" { Section { ArkSourceIndexLink() }.arkRows() }
                    ForEach(section.blocks) { block in reference(block, section) }
                }
            }
            ArkFieldSaveStatus()
        }
        .arkFieldList()
        .environment(\.dynamicTypeSize, largeText ? max(.xxLarge, systemSize) : systemSize)
        .arkHorizonTitle("Survival Guide")
        .toolbarColorScheme(scheme, for: .navigationBar)
        .accessibilityIdentifier("arkfile_survival_guide_root")
        .onAppear { store.record(item.routeID) }
        .scrollDismissesKeyboard(.immediately)
        .onDisappear { resetInputs() }
        .onChange(of: phase) { _, next in if next == .background { resetInputs() } }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                let favorite = store.value.favorites.contains(item.routeID)
                Button {
                    store.update { data in
                        if favorite { data.favorites.remove(item.routeID) }
                        else { data.favorites.insert(item.routeID) }
                    }
                } label: {
                    Image(systemName: favorite ? "bookmark.fill" : "bookmark")
                }
                .accessibilityLabel(favorite ? "Remove favorite" : "Add favorite")
                .accessibilityIdentifier("arkfile_toggle_favorite")
                .disabled(store.unavailable)

                Menu {
                    Toggle("Larger text", isOn: $largeText)
                    if item.blockID != nil || ArkSituation.find(item.id) != nil {
                        Toggle("Focus on instructions", isOn: $focus)
                    }
                    ArkFieldLink(page: .saved) { Text("Favorites and recent pages") }
                } label: {
                    Image(systemName: "textformat.size")
                }.accessibilityLabel("Reading options")
            }
        }
    }

    @ViewBuilder private func situationPage(_ situation: ArkSituation) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text(situation.title).font(.system(.title2, design: .serif, weight: .bold))
                Label("Do this first", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.arkEmergency).font(.headline)
                Text(situation.first).fontWeight(.semibold)
            }
            ForEach(Array(situation.steps.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1).").fontWeight(.bold).foregroundStyle(Color.arkInteractiveForeground)
                    Text(line)
                }
            }
            VStack(alignment: .leading, spacing: 5) {
                Label("Avoid", systemImage: "nosign").font(.headline).foregroundStyle(Color.arkLockedForeground)
                Text(situation.avoid)
            }
        }.foregroundStyle(Color.arkTextPrimary).arkRows()

        let diagram = ArkFieldDiagram.forPage(situation.id)
        if let diagram { Section { ArkDiagramPanel(diagram: diagram) }.arkRows() }
        stages(situation)
        Section {
            Label(situation.help, systemImage: "cross.case").foregroundStyle(Color.arkTextPrimary)
        }.arkRows()

        if ["situation-food", "situation-outage", "situation-night", "situation-restore"].contains(situation.id) {
            foodLookup
        }
        let essential = Self.companions(for: situation.id)
        variations(essential)
        if !focus { relatedTools(situation.tools) }
        variations(situation.blocks.filter { !essential.contains($0) })
        if !focus {
            ArkSourcesSection(sources: situation.sources + (diagram?.sources ?? []).filter { !situation.sources.contains($0) })
        }
    }

    // Old bookmarks and Home shortcuts share the same field instructions.
    static let continuations = [
        "water-hidden": "situation-tap",
        "shelter-warm-room": "situation-heat-out",
        "shelter-cooling": "situation-hot",
        "shelter-carbon-monoxide": "situation-co",
        "shelter-field": "situation-tarp",
        "fire-home": "situation-fire",
        "fire-one-match": "situation-lay",
        "fire-fuel": "situation-lay",
        "sanitation-flood": "situation-sewage",
        "food-cooking": "situation-cook",
        "power-priority": "situation-outage",
        "power-lighting": "situation-night",
        "power-generator": "situation-generator",
        "comms-alerts": "situation-radio",
        "comms-rumors": "situation-conflict",
        "comms-plan": "situation-calls",
        "nav-stop": "situation-lost",
        "nav-signals": "situation-rescue",
        "hazards-radiation": "situation-radiation",
        "vehicle-kit": "situation-car-kit",
        "care-power": "situation-device",
        "planning-kits": "situation-pack",
        "recovery-return": "situation-return",
        "recovery-document": "situation-claim",
        "recovery-scams": "situation-fraud"
    ]

    private func stages(_ situation: ArkSituation) -> some View {
        ForEach(situation.stages.indices, id: \.self) { index in
            let step = situation.stages[index]
            Section {
                VStack(alignment: .leading, spacing: 9) {
                    Text(step.title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
                    Text(step.body)
                    if let figure = step.diagram { ArkDiagramPanel(diagram: figure) }
                }.foregroundStyle(Color.arkTextPrimary).fixedSize(horizontal: false, vertical: true)
            }.arkRows()
            if situation.id == "situation-tap" {
                if index == 0 { waterBalance }
                if index == 2 { treatmentOptions }
            }
        }
    }

    // One level only. A reference can mention its parent or another reference.
    @ViewBuilder private func variations(_ ids: [String]) -> some View {
        if !ids.isEmpty {
            Section {
                ForEach(ids, id: \.self) { key in
                    if let card = ArkFieldSearch.cards[key],
                       let chapter = ArkFieldSearch.sections.first(where: { $0.id == card.id }),
                       let block = chapter.blocks.first(where: { $0.id == key }) {
                        DisclosureGroup {
                            ArkFileSurvivalGuideBlockView(block: block, accent: chapter.accent)
                        } label: {
                            Text(card.title).font(.headline).frame(minHeight: 44)
                        }.accessibilityIdentifier("arkfile_inline_\(key)")
                    }
                }
            }.arkRows()
        }
    }

    @ViewBuilder private func reference(_ block: ArkFileSurvivalGuideBlock, _ chapter: ArkFileSurvivalGuideSection) -> some View {
        Section {
            ArkFileSurvivalGuideBlockView(block: block, accent: chapter.accent, highlightQuery: query)
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            if let diagram = ArkFieldDiagram.forPage(block.id) { ArkDiagramPanel(diagram: diagram) }
        }.arkRows()
        if block.id == "water-treatment" { treatmentOptions }
        if block.id == "food-safety" { foodLookup }
        if block.id == "water-store" { waterBalance }
    }

    private var waterBalance: some View {
        let supplies = ToolkitSupplies(people: people, pets: 0, days: 3, waterReserve: .normal, food: .light)
        let amount = ArkBudget(stored: Double(gallons), target: supplies.waterGallons)
        return Section {
            Stepper("People • \(people)", value: $people, in: 1...50).accessibilityIdentifier("arkfile_water_people")
            Stepper("Safe gallons • \(gallons)", value: $gallons, in: 0...500).accessibilityIdentifier("arkfile_water_gallons")
            Text("\(supplies.containers) gal minimum • \(amount.summary(unit: "gal"))").font(.headline)
        } header: {
            Text("Three days of water").arkFieldHeading()
        } footer: {
            Text("One US gallon per person per day for drinking and sanitation. Allow extra for heat, illness and pets. This is a storage goal. Don’t ration drinking water to match it.")
        }.arkRows()
    }

    @ViewBuilder private var treatmentOptions: some View {
        Section {
            Toggle("No heat • Check bleach treatment for germs", isOn: $showTreatment)
                .onChange(of: showTreatment) { _, _ in treatment = ToolkitTreatment() }
        }.arkRows()
        if showTreatment { ArkTreatmentSections(treatment: $treatment) }
    }

    private var foodLookup: some View {
        Section {
            Picker("Appliance", selection: $frozen) {
                Text("Fridge").tag(false)
                Text("Freezer").tag(true)
            }.pickerStyle(.segmented)
            TextField("Find a food", text: $food).autocorrectionDisabled()
                .accessibilityIdentifier("arkfile_inline_food")
            if !food.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let matches = ArkFoodRow.matches(food, frozen: frozen)
                if matches.isEmpty { Text("No match here. Check the appliance and preparation. If uncertain, discard.") }
                ForEach(matches) { row in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(row.name).font(.headline)
                        Text(row.rule.guidance)
                    }
                }
            }
        } header: {
            Text("Check a food").arkFieldHeading()
        } footer: {
            Text("Choose the exact food and preparation. Discard flood-exposed food. Never taste to test.")
        }.arkRows()
    }

    private func resetInputs() {
        treatment = ToolkitTreatment()
        showTreatment = false
        frozen = false
        food = ""
    }

    @ViewBuilder private func relatedTools(_ tools: [ArkFieldTool]) -> some View {
        if !tools.isEmpty {
            Section("Tools · Works offline") {
                ForEach(tools) { tool in
                    ArkToolLink(tool: tool, compact: true, start: ArkToolSection.target(tool, from: item.routeID))
                }
            }.arkRows()
        }
    }

    static func companions(for id: String) -> [String] {
        switch id {
        case "shelter-carbon-monoxide", "shelter-warm-room", "shelter-cooling", "care-power": ["medical-cpr", "medical-child-cpr"]
        case "water-chemicals", "water-boil-advisory": ["water-treatment"]
        case "water-treatment": ["water-chemicals"]
        case "fire-one-match", "fire-fuel": ["fire-do-not", "fire-extinguish"]
        case "medical-bleeding", "medical-burns", "medical-anaphylaxis", "medical-hypothermia", "medical-heat-stroke",
             "situation-child-car", "situation-heat-out", "situation-device", "situation-ingestion", "situation-co", "situation-rip":
            ["medical-cpr", "medical-child-cpr"]
        case "situation-battery": ["medical-choking", "medical-cpr", "medical-child-cpr"]
        case "medical-child-cpr": ["medical-cpr"]
        case "medical-call": ["medical-choking", "medical-cpr", "medical-child-cpr", "medical-anaphylaxis"]
        case "medical-choking", "medical-drowning", "medical-overdose": ["medical-cpr", "medical-child-cpr"]
        case "situation-infant": ["care-infant-feeding"]
        case "medical-stroke", "medical-heart-attack": ["medical-cpr"]
        default: []
        }
    }

    static func tools(for id: String) -> [ArkFieldTool] {
        switch id {
        case "food-safety": [.food]
        case "power-generator", "power-lighting", "power-triage": [.power, .food]
        case "water-store", "water-storage", "water-treatment": [.water, .plan]
        case "food-store", "planning-maintenance", "food-rotation": [.inventory, .plan]
        case "vehicle-kit", "planning-kits": [.bag, .lists]
        case "planning-household", "care-sheet", "comms-plan": [.family, .message]
        case "planning-triggers", "nav-carry": [.evacuation, .family]
        default: []
        }
    }
}

struct ArkSourcesSection: View {
    let sources: [ArkFieldSource]
    var body: some View {
        Section {
            DisclosureGroup("Sources and review date") {
                ForEach(sources) { source in
                    ArkCitationRow(source: source)
                }
                Text("Checked against these references on \(ArkFieldSource.checked).").font(.footnote)
            }
        }.arkRows()
    }
}

private struct ArkCitationRow: View {
    let source: ArkFieldSource
    var body: some View {
        let cite = source.citation
        VStack(alignment: .leading, spacing: 5) {
            Text(cite.publisher).font(.subheadline.bold())
            Text(cite.title).font(.subheadline)
            Text(verbatim: cite.address).font(.footnote).foregroundStyle(Color.arkTextMuted)
                .textSelection(.enabled)
        }.fixedSize(horizontal: false, vertical: true)
    }
}

struct ArkSourceIndexLink: View {
    var body: some View {
        ArkFieldLink(page: .sources) {
            Label("Situation and tool sources", systemImage: "books.vertical").frame(minHeight: 44)
        }.accessibilityIdentifier("arkfile_source_index")
    }
}

struct ArkSourceIndex: View {
    @State private var query = ""
    @FocusState private var searching: Bool
    var body: some View {
        let matches = ArkFieldSource.allCases.filter { source in
            let cite = source.citation
            return query.isEmpty || [cite.publisher, cite.title, cite.address].contains { $0.localizedCaseInsensitiveContains(query) }
        }.sorted { $0.citation.title < $1.citation.title }
        List {
            Section {
                Text("Situation cards and diagrams were checked against these references on \(ArkFieldSource.checked). The summaries work offline. Source websites require a connection.")
                    .font(.subheadline)
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.arkTextMuted)
                    TextField("Find an agency or subject", text: $query,
                              prompt: Text("Find an agency or subject").foregroundStyle(Color.arkTextMuted))
                        .autocorrectionDisabled()
                        .focused($searching)
                        .submitLabel(.search)
                        .onSubmit { searching = false }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("arkfile_source_search")
                    if !query.isEmpty {
                        Button { query = ""; searching = true } label: {
                            Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.borderless).accessibilityLabel("Clear source search")
                    }
                }
            }.arkRows()
            Section {
                if matches.isEmpty { Text("No references match this search.") }
                ForEach(matches) { source in ArkCitationRow(source: source) }
            } header: {
                Text("\(matches.count) references").arkFieldHeading()
            }.arkRows()
        }.arkFieldList().scrollDismissesKeyboard(.immediately).arkHorizonTitle("Sources")
    }
}

struct ArkFieldSaveStatus: View {
    private let store = ArkFieldStore.shared
    var body: some View {
        if let message = store.message {
            Section {
                Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(Color.arkEmergency)
                if store.unavailable { Button("Try again") { store.reload() } }
            }
        }
    }
}

struct ArkSavedGuidePages: View {
    @Environment(\.scenePhase) private var phase
    private let store = ArkFieldStore.shared
    var body: some View {
        List {
            ArkFieldSaveStatus()
            Section("Favorites") {
                let items = store.value.favorites.compactMap { ArkFieldSearch.cards[$0] }.sorted { $0.title < $1.title }
                if items.isEmpty { Text("Tap the bookmark on a guide page to save it here.") }
                ForEach(items, id: \.routeID) { item in
                    ArkGuideLink(item: item)
                        .swipeActions {
                            Button("Remove", role: .destructive) {
                                store.update { $0.favorites.remove(item.routeID) }
                            }
                        }
                }
            }.arkRows()
            Section {
                Toggle("Remember recent pages", isOn: Binding(get: { store.value.savesHistory }, set: { enabled in
                    store.update {
                        $0.savesHistory = enabled
                        if !enabled { $0.recent = [] }
                    }
                }))
                ForEach(store.value.recent.compactMap { ArkFieldSearch.cards[$0] }, id: \.routeID) { item in
                    ArkGuideLink(item: item)
                }
                if !store.value.recent.isEmpty {
                    Button("Clear history", role: .destructive) { store.update { $0.recent = [] } }
                }
            } header: {
                Text("Recent pages")
            } footer: {
                Text("Saved on this device. Turning history off also clears it. Anyone using this app on the device can see these pages.")
            }.arkRows()
        }.arkFieldList().arkHorizonTitle("Saved pages")
        .overlay { if phase != .active { Color.arkAppBackground.ignoresSafeArea() } }
    }
}
#endif
