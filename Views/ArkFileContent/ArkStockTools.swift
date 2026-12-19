// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

enum ArkSupplyUnit: String, Codable, CaseIterable, Identifiable {
    // Persist stable identifiers so editing a label cannot invalidate saved plans.
    case gallons, quarts, calories, wattHours, items
    var id: Self { self }

    var label: String {
        switch self {
        case .gallons: "Water • US gal"
        case .quarts: "Water • US qt"
        case .calories: "Food • kcal"
        case .wattHours: "Battery • usable Wh"
        case .items: "Other • items"
        }
    }
}

struct ArkStockTotals: Equatable {
    var quarts = 0
    var calories = 0
    var wattHours = 0
    var due = 0
    var gallons: Double { Double(quarts) / 4 }

    init(_ items: [ArkSupplyEntry], today: ArkReviewDay) {
        for item in items {
            if let date = item.review, date <= today {
                due += 1
                continue
            }
            guard (1...10_000_000).contains(item.quantity) else { continue }
            switch item.unit {
            case .gallons: quarts += item.quantity * 4
            case .quarts: quarts += item.quantity
            case .calories: calories += item.quantity
            case .wattHours: wattHours += item.quantity
            case .items: break
            }
        }
    }
}

struct ArkBudget: Equatable {
    let stored: Double
    let target: Double

    var remaining: Double { max(0, target - stored) }
    var proportion: Double { target > 0 ? min(1, max(0, stored / target)) : 0 }

    func summary(unit: String) -> String {
        if target == 0 { return "No load selected" }
        let amount = abs(target - stored).formatted(.number.precision(.fractionLength(0...2)))
        if stored == target { return "At your target" }
        return stored < target ? "\(amount) \(unit) still needed" : "\(amount) \(unit) above target"
    }
}

private struct ArkStockMeter: View {
    let title: String
    let unit: String
    let amount: ArkBudget
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.arkTextMuted)
            Text(amount.summary(unit: unit))
                .font(.system(.title2, design: .serif, weight: .bold))
                .foregroundStyle(Color.arkTextPrimary)
            ProgressView(value: amount.proportion)
                .tint(Color.arkInteractiveForeground).accessibilityHidden(true)
            Text("\(amount.stored.formatted()) \(unit) on hand · \(amount.target.formatted()) \(unit) target")
                .font(.subheadline).foregroundStyle(Color.arkTextMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .padding(.vertical, 6)
    }
}

struct ArkSupplyBudget: View {
    let supplies: ToolkitSupplies
    @Binding var editor: ArkToolkitEditor?
    var food = true
    var body: some View {
        ArkStockSection { totals in
            ArkStockMeter(title: "Water for \(supplies.waterDays) days", unit: "gal",
                          amount: ArkBudget(stored: totals.gallons, target: supplies.waterGallons), symbol: "drop")
            ArkAddSupplyButton(template: .gallons, editor: $editor)
            if food {
                ArkStockMeter(title: "Food for \(supplies.days) days · People only", unit: "kcal",
                              amount: ArkBudget(stored: Double(totals.calories), target: Double(supplies.calories)),
                              symbol: "fork.knife")
                ArkAddSupplyButton(template: .calories, editor: $editor)
            }
        }
    }
}

struct ArkEnergyBudget: View {
    let battery: ToolkitBattery
    @Binding var editor: ArkToolkitEditor?
    var body: some View {
        ArkStockSection { totals in
            ArkStockMeter(title: "Battery budget", unit: "Wh",
                          amount: ArkBudget(stored: Double(totals.wattHours), target: Double(battery.targetWh)),
                          symbol: "battery.75percent")
            Text("Enter usable stored energy in watt-hours before conversion. Check current charge, voltage, power limits and plugs. Excludes medical equipment.")
                .font(.subheadline)
            ArkAddSupplyButton(template: .wattHours, editor: $editor)
        }
    }
}

private struct ArkStockSection<Content: View>: View {
    @ViewBuilder let content: (ArkStockTotals) -> Content
    private let store = ArkFieldStore.shared

    var body: some View {
        ArkFieldSaveStatus()
        if !store.unavailable {
            Section {
                TimelineView(.everyMinute) { time in
                    let totals = ArkStockTotals(store.value.inventory, today: ArkReviewDay(time.date))
                    VStack(alignment: .leading, spacing: 12) {
                        content(totals)
                        if totals.due > 0 {
                            Label("\(totals.due) due for review, excluded from totals", systemImage: "calendar.badge.exclamationmark")
                                .font(.footnote.bold()).foregroundStyle(Color.arkLockedForeground)
                        }
                    }.buttonStyle(.borderless)
                }
                ArkToolLink(tool: .inventory, compact: true)
            } header: {
                Text("Your supplies").arkFieldHeading()
            } footer: {
                Text("Saved on this device. Check quantities, condition and dates before use. Review totals are estimates.")
            }.arkRows()
        }
    }
}

private struct ArkAddSupplyButton: View {
    let template: ArkSupplyUnit
    @Binding var editor: ArkToolkitEditor?

    private var name: String {
        switch template {
        case .gallons, .quarts: "Water"
        case .calories: "Food"
        case .wattHours: "Battery"
        case .items: "Item"
        }
    }

    var body: some View {
        Button {
            editor = .supply(ArkSupplyEntry(name: name, unit: template), existing: false)
        } label: {
            Label("Add \(name.lowercased())", systemImage: "plus.circle").frame(minHeight: 44)
        }
        .accessibilityIdentifier("arkfile_stock_\(template == .gallons ? "water" : name.lowercased())")
    }
}

struct ArkInventorySections: View {
    private let store = ArkFieldStore.shared
    @Binding var editor: ArkToolkitEditor?

    var body: some View {
        ArkFieldSaveStatus()
        if !store.unavailable {
            Section {
                Button {
                    editor = .supply(ArkSupplyEntry(), existing: false)
                } label: {
                    Label("Add a supply", systemImage: "plus.circle").frame(minHeight: 44)
                }
                .accessibilityIdentifier("arkfile_supply_add")
            } footer: {
                Text("Choose the date to check or replace an item. Items due today or earlier are excluded from totals until you review them. Check here for dates. No notifications are sent.")
            }.arkRows()
            Section {
                if store.value.inventory.isEmpty {
                    Text("Add water, food, batteries or other items. Use total quantities for each entry.")
                }
                ForEach(sorted) { entry in
                    Button { editor = .supply(entry, existing: true) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(verbatim: entry.name).font(.headline)
                            Text("\(entry.unit.label) · \(entry.quantity.formatted())")
                                .font(.subheadline).foregroundStyle(Color.arkTextMuted)
                            if let review = entry.review, let date = review.date {
                                TimelineView(.everyMinute) { time in
                                    let due = review <= ArkReviewDay(time.date)
                                    Label("\(due ? "Review due" : "Review") · \(date.formatted(date: .abbreviated, time: .omitted))",
                                          systemImage: due ? "exclamationmark.triangle" : "calendar")
                                        .font(.subheadline).foregroundStyle(due ? Color.arkLockedForeground : Color.arkTextMuted)
                                }
                            }
                        }.multilineTextAlignment(.leading).frame(minHeight: 44)
                    }
                }
            } header: {
                Text("On hand").arkFieldHeading()
            } footer: {
                Text("Tap an item to update or remove it. Stored privately on this device, outside the shared library and device backups.")
            }.arkRows()
        }
    }

    private var sorted: [ArkSupplyEntry] {
        store.value.inventory.sorted { lhs, rhs in
            if lhs.review == rhs.review { return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending }
            guard let left = lhs.review else { return false }
            guard let right = rhs.review else { return true }
            return left < right
        }
    }
}

struct ArkSupplyEditor: View {
    @Environment(\.scenePhase) private var phase
    private let store = ArkFieldStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ArkSupplyEntry
    @State private var amount: String
    @State private var confirmRemoval = false
    @State private var conflict = false
    private let original: ArkSupplyEntry
    private let existing: Bool

    init(entry: ArkSupplyEntry, existing: Bool = false) {
        original = entry
        self.existing = existing
        _draft = State(initialValue: entry)
        _amount = State(initialValue: existing ? String(entry.quantity) : "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Item name", text: $draft.name).accessibilityIdentifier("arkfile_supply_name")
                        .onChange(of: draft.name) { _, text in draft.name = String(text.prefix(100)) }
                    Picker("Measure", selection: $draft.unit) {
                        ForEach(ArkSupplyUnit.allCases) { unit in Text(unit.label).tag(unit) }
                    }
                    TextField("Total quantity", text: $amount).keyboardType(.numberPad)
                        .accessibilityIdentifier("arkfile_supply_quantity")
                } footer: {
                    Text("Enter 1 to 10,000,000 whole units. Count safe drinking water in US gallons or quarts. Use total label calories for people or usable battery watt-hours, not mAh. Other items are tracked separately.")
                }
                Section {
                    Toggle("Review or expiration date", isOn: Binding(get: { draft.review != nil }, set: {
                        draft.review = $0 ? ArkReviewDay(.now) : nil
                    }))
                    if draft.review != nil {
                        DatePicker("Review on", selection: Binding(get: { draft.review?.date ?? .now },
                                                                 set: { draft.review = ArkReviewDay($0) }),
                                   displayedComponents: .date)
                    }
                }
                if existing {
                    Section {
                        Button("Remove supply", role: .destructive) { confirmRemoval = true }
                            .confirmationDialog("Remove this supply?", isPresented: $confirmRemoval, titleVisibility: .visible) {
                                Button("Remove", role: .destructive) { save(remove: true) }
                            }
                    }
                }
                if conflict { Text("This item changed in another window. Cancel and reopen the item.").foregroundStyle(Color.arkEmergency) }
                ArkFieldSaveStatus()
            }
            .overlay { if phase != .active { Color.arkAppBackground.ignoresSafeArea() } }
            .arkFieldList().arkHorizonTitle(existing ? "Edit supply" : "Add supply")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(remove: false) }
                        .disabled(!valid || conflict || store.unavailable)
                        .accessibilityIdentifier("arkfile_supply_save")
                }
            }
        }
    }

    private var valid: Bool {
        !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            (1...10_000_000).contains(Int(amount) ?? 0)
    }

    private func save(remove: Bool) {
        if existing && !store.value.inventory.contains(original) { conflict = true; return }
        guard remove || valid else { return }
        draft.quantity = Int(amount) ?? original.quantity
        if store.update({ data in
            data.inventory.removeAll { $0.id == draft.id }
            if !remove { data.inventory.append(draft) }
        }) { dismiss() }
    }
}
#endif
