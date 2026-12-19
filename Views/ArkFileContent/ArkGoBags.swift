// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

struct ArkGoBag: Identifiable {
    struct Item: Identifiable {
        let id: String
        let text: String
    }

    let id: String
    let title: String
    let symbol: String
    let items: [Item]

    private init(_ category: String, _ title: String, _ icon: String, _ count: Int, _ entries: [(String, String)]) {
        id = category
        self.title = title
        symbol = icon
        // A tick for two children must never stand in for a third child's kit.
        items = entries.map { Item(id: "\(category).\(count).\($0.0)", text: $0.1) }
    }

    static func make(people: Int, children: Int, pets: Int) -> [Self] {
        let kids = min(people, max(children, 0))
        let adults = people - kids
        var groups = [Self("shared", "Shared supplies", "backpack", people + pets, [
            ("contacts", "Paper contacts, meeting places and local map"),
            ("radio", "Battery radio, flashlights and spare batteries"),
            ("power", "Charged power bank and cables"),
            ("aid", "First aid kit and hygiene supplies"),
            ("documents", "Protected copies of key documents, cash and spare keys")
        ])]
        if adults > 0 {
            groups.append(Self("adult", adults == 1 ? "1 adult" : "\(adults) adults", "person", adults, [
                ("food", "Water and food each person can carry or help transporting it"),
                ("care", "Prescription supplies, glasses, mobility aids and backup power"),
                ("layers", "Weather layers, sturdy shoes and personal hygiene items"),
                ("id", "ID and emergency contact card")
            ]))
        }
        if kids > 0 {
            groups.append(Self("child", kids == 1 ? "1 child" : "\(kids) children", "figure.and.child.holdinghands", kids, [
                ("food", "Age-appropriate food and safe water for each child"),
                ("feeding", "If needed, ready-to-feed formula, clean feeding supplies, diapers and wipes"),
                ("health", "Medicines, allergy plan and health supplies"),
                ("clothing", "Spare clothes and a familiar comfort item"),
                ("contacts", "Caregiver numbers, pickup plan and current photo")
            ]))
        }
        if pets > 0 {
            groups.append(Self("pet", pets == 1 ? "1 pet" : "\(pets) pets", "pawprint", pets, [
                ("control", "Carrier, harness or leash and identification"),
                ("food", "Water, food and bowls for each animal"),
                ("medication", "Medicines, vaccination records, veterinary contact and photo"),
                ("clean", "Waste bags, litter or cleanup supplies"),
                ("stay", "Confirmed pet-friendly destination")
            ]))
        }
        return groups
    }
}

struct ArkBagSections: View {
    @Binding var people: Int
    @Binding var children: Int
    @Binding var pets: Int
    private let store = ArkFieldStore.shared
    @State private var reset = false

    var body: some View {
        Section {
            Text("Leave immediately when ordered. Never delay to finish packing.")
                .fontWeight(.semibold).foregroundStyle(Color.arkEmergency)
            ArkHouseholdCounts(people: $people, children: $children, pets: $pets)
        } footer: {
            Text("Shared with Household supplies. Check a row when covered for everyone listed, including any help carrying bags. Recheck quantities after a household change.")
        }.arkRows()
        ArkFieldSaveStatus()
        let groups = ArkGoBag.make(people: people, children: children, pets: pets)
        let ids = Set(groups.flatMap { $0.items.map(\.id) })
        ForEach(groups) { group in
            Section {
                ForEach(group.items) { item in
                    let checked = store.value.packed.contains(item.id)
                    Button {
                        store.update { state in
                            state.packed.formIntersection(ids)
                            if checked { state.packed.remove(item.id) } else { state.packed.insert(item.id) }
                        }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(Color.arkInteractiveForeground)
                            Text(item.text).foregroundStyle(Color.arkTextPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }.frame(minHeight: 44)
                    }
                    .disabled(store.unavailable)
                    .accessibilityLabel(item.text)
                    .accessibilityValue(checked ? "Packed" : "Not packed")
                    .accessibilityIdentifier("arkfile_bag_\(item.id)")
                }
            } header: {
                let completed = group.items.filter { store.value.packed.contains($0.id) }.count
                Label("\(group.title) · \(completed)/\(group.items.count)", systemImage: group.symbol).arkFieldHeading()
            }.arkRows()
        }
        Section {
            Button("Reset go-bags", role: .destructive) { reset = true }
                .disabled(store.value.packed.isEmpty || store.unavailable)
                .confirmationDialog("Clear go-bag checkmarks only?", isPresented: $reset, titleVisibility: .visible) {
                    Button("Reset go-bags", role: .destructive) { store.update { $0.packed = [] } }
                }
        }.arkRows()
        Section { ArkDiagramPanel(diagram: .supplies) }.arkRows()
        ArkSourcesSection(sources: [.kit, .supplies, .pets, .formula, .access])
    }
}

struct ArkHouseholdCounts: View {
    @Binding var people: Int
    @Binding var children: Int
    @Binding var pets: Int

    var body: some View {
        Stepper(value: $people, in: 1...30) {
            Label(people == 1 ? "1 person" : "\(people) people", systemImage: "person.2")
        }
        .accessibilityIdentifier("arkfile_people")
        .onChange(of: people, initial: true) { _, count in
            if children > count { children = count }
        }
        Stepper(value: $children, in: 0...people) {
            Label(children == 1 ? "Includes 1 child" : "Includes \(children) children",
                  systemImage: "figure.and.child.holdinghands")
        }.accessibilityIdentifier("arkfile_children")
        Stepper(value: $pets, in: 0...12) {
            Label("\(pets) pet\(pets == 1 ? "" : "s")", systemImage: "pawprint")
        }.accessibilityIdentifier("arkfile_pets")
    }
}
#endif
