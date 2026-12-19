// This file is part of Kiwix for iOS & macOS.
//
// Kiwix is free software; you can redistribute it and/or modify it
// under the terms of the GNU General Public License as published by
// the Free Software Foundation; either version 3 of the License, or
// any later version.
//
// Kiwix is distributed in the hope that it will be useful, but
// WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Kiwix; If not, see https://www.gnu.org/licenses/.

#if os(iOS)
import Foundation
import SwiftUI

enum ArkFilePreparednessTabLayoutPolicy {
    static let minimumControlHeight: CGFloat = 48
}

/// Present editors from the list itself. A lazy section can disappear
/// while a sheet is being presented, losing the user's draft.
enum ArkToolkitEditor: Identifiable {
    case plan(ArkFamilyPlan)
    case supply(ArkSupplyEntry, existing: Bool)

    var id: String {
        switch self {
        case .plan: "family"
        case .supply(let entry, _): entry.id.uuidString
        }
    }
}

private enum WaterPage: String, CaseIterable {
    case storage = "Storage", treatment = "Treatment", rain = "Rain"
}
private enum PowerPage: String, CaseIterable {
    case battery = "Battery", generator = "Generator"
}
private enum TripPage: String, CaseIterable {
    case vehicle = "Vehicle", walking = "On foot"
}
private enum ChecklistPage: String, CaseIterable {
    case first = "First hour", three = "72 hours", two = "2 weeks", leaving = "Leaving"
}

struct ArkFilePreparednessToolkitView: View {
    private let focused: ArkFieldTool?

    init(selectedViewID: String? = nil) {
        let start = selectedViewID.flatMap(ArkToolSection.init(rawValue:))
        focused = start?.tool ?? selectedViewID.flatMap(ArkFieldTool.init(rawValue:))
        _waterPage = State(initialValue: start == .treatment ? .treatment : start == .rain ? .rain : .storage)
        _powerPage = State(initialValue: start == .generator ? .generator : .battery)
    }

    // Household plans persist. An outage or water treatment decision must start fresh.
    @Environment(\.scenePhase) private var scenePhase
    @State private var waterPage: WaterPage
    @State private var powerPage: PowerPage
    @State private var tripPage = TripPage.vehicle
    @State private var checklistPage = ChecklistPage.first
    @State private var confirmReset = false
    @State private var editor: ArkToolkitEditor?
    @State private var checkIn = ArkCheckInDraft()
    @State private var treatment = ToolkitTreatment()
    @State private var outage = ToolkitOutage.unknown
    @State private var freezerState = ToolkitFreezer.unknown

    @AppStorage("arkfile.toolkit.people.v1") private var people = 4
    @AppStorage("arkfile.toolkit.children.v1") private var children = 0
    @AppStorage("arkfile.toolkit.days.v1") private var days = 14
    @AppStorage("arkfile.toolkit.pets.v1") private var pets = 1
    @AppStorage("arkfile.toolkit.water-climate.v1") private var waterClimate = WaterClimate.normal
    @AppStorage("arkfile.toolkit.food-activity.v1") private var foodActivity = FoodActivity.light

    @AppStorage("arkfile.toolkit.roof-area.v1") private var roofAreaSquareFeet = 800
    @AppStorage("arkfile.toolkit.rainfall.v1") private var rainfallInches = 1.0
    @AppStorage("arkfile.toolkit.rain-efficiency.v1") private var rainCollectionEfficiency = 80

    @AppStorage("arkfile.toolkit.phone-charges.v1") private var phoneCharges = 10
    @AppStorage("arkfile.toolkit.radio-hours.v1") private var radioHours = 36
    @AppStorage("arkfile.toolkit.light-hours.v1") private var lightHours = 40
    @AppStorage("arkfile.toolkit.custom-watts.v1") private var customDeviceWatts = 0
    @AppStorage("arkfile.toolkit.custom-hours.v1") private var customDeviceHours = 0
    @AppStorage("arkfile.toolkit.ac-inverter.v1") private var usesACInverter = false

    @AppStorage("arkfile.toolkit.generator-rate-hundredths.v1") private var generatorRate = 0
    @AppStorage("arkfile.toolkit.generator-hours.v1") private var generatorHoursPerDay = 6
    @AppStorage("arkfile.toolkit.generator-days.v1") private var generatorDays = 7

    @AppStorage("arkfile.toolkit.vehicle-tank.v1") private var vehicleTankGallons = 15.0
    @AppStorage("arkfile.toolkit.vehicle-fuel.v1") private var vehicleFuelPercent = 50
    @AppStorage("arkfile.toolkit.vehicle-mpg.v1") private var vehicleMPG = 25
    @AppStorage("arkfile.toolkit.evacuation-miles.v1") private var evacuationMiles = 180
    @AppStorage("arkfile.toolkit.route-speed.v1") private var routeSpeed = 0
    @AppStorage("arkfile.toolkit.foot-miles.v1") private var footDistanceMiles = 12
    @AppStorage("arkfile.toolkit.walk-speed.v1") private var walkSpeed = 0.0
    @AppStorage("arkfile.toolkit.walk-hours.v1") private var walkHoursPerDay = 4

    @AppStorage("arkfile.toolkit.checked-items.v1") private var completedChecklistIDsRaw = ""

    private var supplies: ToolkitSupplies {
        ToolkitSupplies(people: people, pets: pets, days: days, waterReserve: waterClimate, food: foodActivity)
    }

    private var battery: ToolkitBattery? {
        ToolkitBattery(
            phoneCharges: phoneCharges, radioHours: radioHours, lightHours: lightHours,
            customWatts: customDeviceWatts, customHours: customDeviceHours, inverter: usesACInverter
        )
    }

    private func resetSafetyInputs() {
        checkIn = ArkCheckInDraft()
        treatment = ToolkitTreatment()
        outage = .unknown
        freezerState = .unknown
    }

    var body: some View {
        List {
            switch focused {
            case nil:
                Section {
                    Text("Works offline. Check saved settings before use. Follow official instructions and never delay an evacuation.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.arkTextPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }.arkRows()
                ArkToolDirectory(standalone: true)
            case .plan:
                planView
            case .water:
                waterView
            case .power:
                powerView
            case .evacuation:
                evacuationView
            case .lists:
                checklistView
            case .references:
                referenceView
            case .food:
                Section {
                    ArkFoodLookupLink()
                } footer: {
                    Text("Check each food separately. Never taste to test. If unsure, discard.")
                }.arkRows()
                outageSection
                Section { ArkDiagramPanel(diagram: .refrigeration) }.arkRows()
                ArkSourcesSection(sources: [.food, .foodChart, .foodFDA])
            case .inventory:
                ArkInventorySections(editor: $editor)
            case .bag:
                ArkBagSections(people: $people, children: $children, pets: $pets)
            case .family:
                ArkFamilySections(editor: $editor)
            case .message:
                ArkCheckInSections(draft: $checkIn)
            }
        }
        .accessibilityIdentifier("arkfile_preparedness_root")
        .arkFieldList()
        .arkHorizonTitle(focused?.label.title ?? "Tools")
        .tint(Color.arkInteractiveForeground)
        .overlay {
            if phaseNeedsPrivacy {
                Color.arkAppBackground.ignoresSafeArea()
            }
        }
        .sheet(item: $editor) { entry in
            switch entry {
            case .plan(let plan): ArkFamilyEditor(plan: plan)
            case .supply(let supply, let existing): ArkSupplyEditor(entry: supply, existing: existing)
            }
        }
        .onChange(of: waterPage) { _, _ in treatment = ToolkitTreatment() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { resetSafetyInputs() }
        }
        .onDisappear { resetSafetyInputs() }
    }

    private var phaseNeedsPrivacy: Bool {
        scenePhase != .active && (focused == .family || focused == .message || focused == .inventory)
    }

    private var planView: some View {
        Group {
            householdInputs
            ArkSupplyBudget(supplies: supplies, editor: $editor)
            Section {
                waterResult
                ToolkitResultRow(
                    title: "Food for people",
                    value: supplies.calories.formatted(),
                    unit: "kcal",
                    note: "The FDA uses 2,000 kcal per day as a label reference. Plan for individual needs and diets. Add pet food separately."
                )
                ToolkitResultRow(
                    title: "Example food weight",
                    value: "\(compactNumber(supplies.pounds(atKcalPerOunce: 100)))–\(compactNumber(supplies.pounds(atKcalPerOunce: 50)))",
                    unit: "lb",
                    note: "Examples at 100 and 50 kcal per ounce, excluding packaging. Check actual labels and water needed for preparation."
                )
                batteryResult
            } header: { Text("Estimates and assumptions").arkFieldHeading() }.arkRows()
            Section {
                ArkToolLink(tool: .food)
                ArkToolLink(tool: .bag)
            }.arkRows()
            ArkSourcesSection(sources: [.water, .minimum, .supplies])
        }
    }

    private var outageSection: some View {
        Section {
            ToolkitInfoLine(
                systemImage: "thermometer.medium",
                text: "Keep doors closed. Estimates assume a fridge starting at 40°F or colder and a freezer at 0°F or colder. Check food temperatures. Time alone cannot establish safety.",
                tint: .orange
            )
            Picker("Time without power", selection: $outage) {
                ForEach(ToolkitOutage.allCases, id: \.self) { duration in
                    Text(duration.rawValue).tag(duration)
                }
            }
            Picker("Freezer at start", selection: $freezerState) {
                ForEach(ToolkitFreezer.allCases, id: \.self) { fill in
                    Text(fill.rawValue).tag(fill)
                }
            }
            ToolkitResultRow(
                title: "Refrigerator",
                value: outage.fridgeAction.title,
                unit: "",
                note: outage.fridgeAction.note
            )
            ToolkitResultRow(
                title: "Freezer",
                value: freezerState.action(for: outage),
                unit: "",
                note: "After the outage, most foods with ice crystals or still at 40°F or colder can be refrozen or cooked. Discard ice cream and frozen yogurt if thawing has started."
            )
            ToolkitInfoLine(
                systemImage: "xmark.octagon",
                text: "Discard perishables held above 40°F for 2 hours or more, even if cold again. In heat above 90°F, discard after 1 hour. Discard food touched by floodwater or with uncertain safety. Never taste to check.",
                tint: .red
            )
        } header: {
            Text("Food during an outage").arkFieldHeading()
        } footer: {
            Text("Update the time manually. Always check current conditions.")
        }.arkRows()
    }

    private var householdInputs: some View {
        Section {
            ArkHouseholdCounts(people: $people, children: $children, pets: $pets)
            Stepper(value: $days, in: 1...60) {
                Label("\(days) day\(days == 1 ? "" : "s")", systemImage: "calendar")
            }
            Picker("Extra water", selection: $waterClimate) {
                ForEach(WaterClimate.allCases, id: \.self) { climate in
                    Text(climate.title).tag(climate)
                }
            }
            if focused == .plan {
                Picker("Daily kcal per person", selection: $foodActivity) {
                    ForEach(FoodActivity.allCases, id: \.self) { activity in
                        Text(activity.dailyCalories.formatted()).tag(activity)
                    }
                }
            }
        } header: { Text("Household").arkFieldHeading() }.arkRows()
    }

    private var waterResult: some View {
        ToolkitResultRow(
            title: "Water target for \(supplies.waterDays) days",
            value: compactNumber(supplies.waterGallons),
            unit: "gal",
            note: "Plan for at least 1 gallon per person daily for at least 3 days. This estimate adds 1 gallon per pet daily. Aim for 2 weeks if possible. Adjust for pet size, heat, pregnancy and illness."
        )
    }

    private var waterView: some View {
        Group {
            ArkChoiceSection(selection: $waterPage)
            switch waterPage {
            case .storage:
                waterStorage
                ArkSourcesSection(sources: [.minimum, .water])
            case .treatment:
                ArkTreatmentSections(treatment: $treatment)
                ArkSourcesSection(sources: [.safeWater, .advisory, .disinfection])
            case .rain:
                rainCapture
                ArkSourcesSection(sources: [.rain])
            }
        }
    }

    private var waterStorage: some View {
        Group {
            householdInputs
            ArkSupplyBudget(supplies: supplies, editor: $editor, food: false)
            Section {
                waterResult
                ToolkitInfoLine(
                    systemImage: "drop",
                    text: "\(supplies.containers) one-gallon containers. Water alone weighs about \(wholeNumber(supplies.waterGallons * 8.34)) lb. Use unopened bottled water or sanitized, tightly covered food-grade containers.",
                    tint: .blue
                )
            } header: { Text("Stored water").arkFieldHeading() }.arkRows()
            Section { ArkDiagramPanel(diagram: .water) }.arkRows()
        }
    }

    private var rainCapture: some View {
        Section {
            Stepper(value: $roofAreaSquareFeet, in: 100...5_000, step: 50) {
                Label("\(roofAreaSquareFeet) sq ft roof footprint", systemImage: "house")
            }
            Stepper(value: $rainfallInches, in: 0.25...12, step: 0.25) {
                Label("\(compactNumber(rainfallInches, maxFractionDigits: 2)) in rain", systemImage: "cloud.rain")
            }
            Stepper(value: $rainCollectionEfficiency, in: 50...95, step: 5) {
                Label("\(rainCollectionEfficiency)% collection efficiency", systemImage: "gauge.with.dots.needle.50percent")
            }
            ToolkitResultRow(
                title: "Estimated runoff",
                value: wholeNumber(ToolkitSupplies.rainGallons(
                    squareFeet: roofAreaSquareFeet, inches: rainfallInches, efficiencyPercent: rainCollectionEfficiency
                )),
                unit: "gal",
                note: "Use horizontal roof area draining to the tank. Actual storage depends on available space, first flush and losses."
            )
            ToolkitInfoLine(
                systemImage: "xmark.octagon",
                text: "For non-drinking uses such as ornamental plants only. Roof runoff may contain germs and chemicals. Keep it separate from drinking water. Check local rules.",
                tint: .red
            )
        } header: { Text("Rain capture").arkFieldHeading() }.arkRows()
    }

    private var powerView: some View {
        Group {
            ArkChoiceSection(selection: $powerPage)
            switch powerPage {
            case .battery:
                batterySection
                Section { ArkToolLink(tool: .food) }.arkRows()
            case .generator:
                generatorSection
                ArkSourcesSection(sources: ArkFieldDiagram.generator.sources)
            }
        }
    }

    private var batterySection: some View {
        Group {
            Section {
                ToolkitInfoLine(
                    systemImage: "stethoscope",
                    text: "For powered medical equipment, arrange tested backup power with your clinician and supplier. Follow the device manual. This estimate cannot establish safe runtime.",
                    tint: .orange
                )
                Text("Enter totals for the whole outage. Examples assume 15 Wh per phone charge, a 5 W radio and a 10 W light. Set examples to zero to use your own load.")
                Stepper(value: $phoneCharges, in: 0...80) {
                    Label("\(phoneCharges) phone charge\(phoneCharges == 1 ? "" : "s")", systemImage: "iphone")
                }
                Stepper(value: $radioHours, in: 0...240) {
                    Label("\(radioHours) radio hours", systemImage: "radio")
                }
                Stepper(value: $lightHours, in: 0...240) {
                    Label("\(lightHours) LED light hours", systemImage: "lightbulb")
                }
                Stepper(value: $customDeviceWatts, in: 0...1_500, step: 5) {
                    Label("\(customDeviceWatts)W custom load", systemImage: "bolt")
                }
                Stepper(value: $customDeviceHours, in: 0...240) {
                    Label("\(customDeviceHours) custom load hours", systemImage: "timer")
                }
                Toggle("Use AC inverter", isOn: $usesACInverter)
            } header: { Text("Battery loads").arkFieldHeading() }.arkRows()

            if let battery { ArkEnergyBudget(battery: battery, editor: $editor) }
            Section {
                if let battery {
                    ToolkitResultRow(
                        title: "Load before losses",
                        value: battery.loadWh.formatted(),
                        unit: "Wh",
                        note: "Watts multiplied by hours, plus phone charges."
                    )
                }
                batteryResult
                Text("Confirm usable capacity, voltage, plugs, running and startup watts with the manufacturer. Cold, aging and inverter standby draw can shorten runtime.")
            } header: { Text("Battery energy").arkFieldHeading() }.arkRows()
        }
    }

    @ViewBuilder
    private var batteryResult: some View {
        if let battery {
            ToolkitResultRow(
                title: "Estimated battery energy",
                value: battery.targetWh.formatted(),
                unit: "Wh",
                note: "Assumes \(battery.efficiencyPercent)% efficiency and 25% extra energy. About \(compactNumber(Double(battery.targetWh) / 12)) usable Ah at 12 V. Check actual equipment. Excludes medical planning."
            )
        } else {
            ToolkitInfoLine(
                systemImage: "bolt",
                text: "In Power, enter both watts and hours for the custom load or set both to zero.",
                tint: .orange
            )
        }
    }

    private var generatorSection: some View {
        Section {
            ToolkitInfoLine(
                systemImage: "exclamationmark.octagon",
                text: ToolkitPower.generatorWarning,
                tint: .red
            )
            ToolkitInfoLine(
                systemImage: "house",
                text: "Use battery-backed carbon monoxide alarms on every level and outside sleeping areas. If an alarm sounds or you feel ill, get everyone outdoors immediately. Call 911 in the U.S. or your local emergency number from fresh air.",
                tint: .red
            )
            Text("Keep the generator dry. Never plug it into a wall outlet. Turn it off and let it cool before refueling. Follow the manual and local fuel limits. Store fuel outside the home in approved containers, away from ignition.")
            ArkDiagramPanel(diagram: .generator)
            Text("Find US gallons per hour for your model at the expected load. Divide gallons consumed by run hours at that load. Round up to the next step if needed.")
            Stepper(value: $generatorRate, in: 0...500, step: 5) {
                Label(
                    generatorRate == 0 ? "Set fuel rate" : "\(compactNumber(Double(generatorRate) / 100, maxFractionDigits: 2)) gal/hour",
                    systemImage: "fuelpump"
                )
            }
            Stepper(value: $generatorHoursPerDay, in: 0...24) {
                Label("\(generatorHoursPerDay) hours per day", systemImage: "timer")
            }
            Stepper(value: $generatorDays, in: 1...30) {
                Label("\(generatorDays) days", systemImage: "calendar")
            }
            if let fuel = ToolkitPower.generatorGallons(
                rateHundredths: generatorRate, hoursPerDay: generatorHoursPerDay, days: generatorDays
            ) {
                ToolkitResultRow(
                    title: "Estimated gasoline use",
                    value: compactNumber(fuel),
                    unit: "gal",
                    note: "Includes 10% extra for planning. Actual consumption varies with load. Always follow local storage limits."
                )
            }
        } header: { Text("Portable gasoline generator").arkFieldHeading() }.arkRows()
    }

    private var evacuationView: some View {
        Group {
            Section {
                ToolkitInfoLine(
                    systemImage: "exclamationmark.triangle",
                    text: "Follow official routes and leave when directed. Never walk or drive through floodwater. Avoid downed lines. These saved examples cannot confirm a safe route or arrival time.",
                    tint: .red
                )
            }.arkRows()
            ArkChoiceSection(selection: $tripPage)
            if tripPage == .vehicle { vehicleSection } else { walkingSection }
            Section {
                ArkToolLink(tool: .family)
                ArkToolLink(tool: .bag)
            }.arkRows()
        }
    }

    private var vehicleSection: some View {
        Section {
            Text("Set actual fuel and conservative average speed and MPG for the route. Include traffic. Idling burns fuel without adding distance. Allow extra for detours.")
            Stepper(value: $vehicleTankGallons, in: 5...45, step: 0.5) {
                Label("\(compactNumber(vehicleTankGallons)) gal tank", systemImage: "fuelpump")
            }
            Stepper(value: $vehicleFuelPercent, in: 0...100, step: 5) {
                Label("\(vehicleFuelPercent)% fuel", systemImage: "gauge.with.dots.needle.67percent")
            }
            Stepper(value: $vehicleMPG, in: 1...60) {
                Label("\(vehicleMPG) estimated MPG", systemImage: "car")
            }
            Stepper(value: $evacuationMiles, in: 5...1_000, step: 5) {
                Label("\(evacuationMiles) mile route", systemImage: "map")
            }
            Stepper(value: $routeSpeed, in: 0...75, step: 5) {
                Label(routeSpeed == 0 ? "Set average speed" : "\(routeSpeed) mph average", systemImage: "speedometer")
            }
            if let trip = ToolkitTrip(
                tankGallons: vehicleTankGallons, fuelPercent: vehicleFuelPercent, mpg: vehicleMPG,
                miles: evacuationMiles, averageMPH: routeSpeed
            ) {
                ToolkitResultRow(
                    title: "Estimated range to empty",
                    value: trip.rangeMiles.formatted(),
                    unit: "mi",
                    note: trip.minutes.map {
                        "No reserve. This route takes about \(travelTime(minutes: $0)) at the speed entered, before extra delays."
                    } ?? "No reserve. Set an average speed to estimate travel time. Idling reduces range."
                )
                ToolkitResultRow(
                    title: trip.needsFuel ? "Estimated fuel shortfall" : "Estimated fuel left after trip",
                    value: compactNumber(trip.fuelDifference),
                    unit: "gal",
                    note: "Assumes constant MPG. Fuel gauges are approximate. Do not rely on stations being open."
                )
            } else {
                Text("Enter a valid fuel economy to estimate range.")
            }
        } header: { Text("Vehicle range").arkFieldHeading() }.arkRows()
    }

    private var walkingSection: some View {
        Section {
            Text("Use the slowest person’s sustainable pace on similar terrain with the same pack. Allow time for weather, daylight, rest and injuries.")
            Stepper(value: $footDistanceMiles, in: 1...100) {
                Label("\(footDistanceMiles) mile route", systemImage: "figure.walk")
            }
            Stepper(value: $walkSpeed, in: 0...4, step: 0.25) {
                Label(
                    walkSpeed == 0 ? "Set group pace" : "\(compactNumber(walkSpeed, maxFractionDigits: 2)) mph pace",
                    systemImage: "speedometer"
                )
            }
            Stepper(value: $walkHoursPerDay, in: 1...12) {
                Label("\(walkHoursPerDay) walking hours per day", systemImage: "clock")
            }
            if let walk = ToolkitWalk(miles: footDistanceMiles, mph: walkSpeed, hoursPerDay: walkHoursPerDay) {
                ToolkitResultRow(
                    title: "Walking time without breaks",
                    value: travelTime(minutes: walk.minutes),
                    unit: "",
                    note: "Allow \(walk.days) walking day\(walk.days == 1 ? "" : "s") at this pace. Plan safe stops, shelter, drinking water and food for everyone."
                )
            }
            Text("Avoid unsafe conditions. Seek local evacuation assistance if anyone cannot make the trip.")
        } header: { Text("On foot").arkFieldHeading() }.arkRows()
    }

    private var checklistView: some View {
        Group {
            Section {
                Text("Recheck saved items for this event. Follow local orders immediately. Never wait to finish a list.")
                ToolkitInfoLine(
                    systemImage: "exclamationmark.octagon",
                    text: "Suspect a gas leak? Leave on foot immediately. Avoid switches, flames, phones and engines near the leak. From safety, call 911 in the U.S. or your local emergency number.",
                    tint: .red
                )
            }.arkRows()
            ArkChoiceSection(selection: $checklistPage)
            switch checklistPage {
            case .first:
                ToolkitChecklistSection(
                    title: "First Hour",
                    systemImage: "exclamationmark.triangle",
                    items: [
                        .init(id: "first-scene", text: "Move away from fire, smoke, leaks, floodwater, fallen lines and unstable structures. For immediate danger or serious injuries, call 911 in the U.S. or your local emergency number."),
                        .init(id: "first-official", text: "Follow official alerts and evacuation orders."),
                        .init(id: "first-water", text: "If safe and time allows, store known-safe water in sanitized food-grade containers."),
                        .init(id: "first-fridge", text: "Keep refrigerator and freezer doors closed."),
                        .init(id: "first-contact", text: "Text out-of-area contacts and conserve phone battery.")
                    ],
                    savedIDs: $completedChecklistIDsRaw
                )
            case .three:
                ToolkitChecklistSection(
                    title: "72 Hours",
                    systemImage: "backpack",
                    items: [
                        .init(id: "72-water", text: "Water for every person and pet."),
                        .init(id: "72-food", text: "Shelf-stable food, infant and pet supplies as needed, and a manual can opener."),
                        .init(id: "72-light", text: "Headlamps, flashlights, lanterns, and spare batteries."),
                        .init(id: "72-radio", text: "Radio, battery bank, cables, and written contacts."),
                        .init(id: "72-medical", text: "First aid, prescriptions, glasses, hearing aids, and medical sheets."),
                        .init(id: "72-cash", text: "Cash, IDs, insurance, and critical documents in a waterproof pouch.")
                    ],
                    savedIDs: $completedChecklistIDsRaw
                )
            case .two:
                ToolkitChecklistSection(
                    title: "Two Weeks At Home",
                    systemImage: "house",
                    items: [
                        .init(id: "home-sanitation", text: "Toilet plan, trash bags, gloves, soap, sanitizer, and cleaning supplies."),
                        .init(id: "home-heat", text: "Safe heating and cooling plan with working carbon monoxide alarms. Never heat a home with a gas stove or oven."),
                        .init(id: "home-cook", text: "No-cook meals. Use grills and camp stoves outdoors only, away from openings."),
                        .init(id: "home-tools", text: "Fire extinguisher, duct tape, tarps and repair tools. Follow utility instructions."),
                        .init(id: "home-neighbor", text: "Neighbor check-in plan for older adults, disabled people, and medical-device users.")
                    ],
                    savedIDs: $completedChecklistIDsRaw
                )
            case .leaving:
                ToolkitChecklistSection(
                    title: "Evacuation",
                    systemImage: "figure.walk",
                    items: [
                        .init(id: "evac-route", text: "Two planned routes, paper map and destination contact. Follow current official detours."),
                        .init(id: "evac-fuel", text: "Keep the tank full when evacuation is possible. Check tires and charging cables in advance."),
                        .init(id: "evac-bag", text: "Go-bag for each person with water, food, medications, clothing, and rain/cold layer."),
                        .init(id: "evac-pets", text: "Pet carriers, leash, food, water, medication, vaccination records, and cleanup bags."),
                        .init(id: "evac-home", text: "Secure home only if there is time and it is safe.")
                    ],
                    savedIDs: $completedChecklistIDsRaw
                )
            }
            Section {
                ArkToolLink(tool: .bag)
                ArkToolLink(tool: .inventory)
            }.arkRows()
            Section {
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    Label("Reset All Checklists", systemImage: "arrow.counterclockwise")
                }
                .disabled(completedChecklistIDsRaw.isEmpty)
                .confirmationDialog("Clear all four checklists? Go-bags and saved supplies will stay as they are.",
                                    isPresented: $confirmReset, titleVisibility: .visible) {
                    Button("Clear four checklists", role: .destructive) { completedChecklistIDsRaw = "" }
                }
            } footer: {
                Text("Checkmarks are saved on this device. Reset after restocking supplies or reviewing your plan.")
            }.arkRows()
        }
    }

    private var referenceView: some View {
        Group {
            Section { ArkSourceIndexLink() }.arkRows()
            ToolkitReferenceCard(
                title: "Emergency Guidance",
                systemImage: "exclamationmark.triangle",
                lines: [
                    "Follow local alerts and evacuation orders. For immediate danger in the US, call 911 from safety.",
                    "Use Water for drinking-water restrictions and treatment steps. Boiling and bleach cannot remove toxic chemicals.",
                    "Use Fridge & freezer for outage checks. Never taste questionable food.",
                    ToolkitPower.generatorWarning
                ]
            )
            ToolkitReferenceCard(
                title: "Planning Assumptions",
                systemImage: "function",
                lines: [
                    "Water uses the CDC minimum for people and Los Angeles County’s estimate for pets. Extra percentages are optional. Roof runoff never counts toward drinking water.",
                    "Food scenarios use example calories and weights. Check individual needs and labels.",
                    "Power uses example loads and conversion losses. Use the manual for generator consumption. Arrange medical backup with your care team.",
                    "Travel uses the speeds and fuel economy you enter. Conditions can change rapidly."
                ]
            )
            ToolkitReferenceCard(
                title: "Guidance updated \(ArkFileSafetyReview.dateLabel)",
                systemImage: "doc.text.magnifyingglass",
                lines: [
                    "CDC emergency water, flood preparation, rainwater and food safety. EPA Emergency Disinfection of Drinking Water.",
                    "FoodSafety.gov outage charts and FDA nutrition labels and medical devices.",
                    "CPSC generator safety, Ready.gov preparedness, PHMSA gas leaks and National Park Service hiking safety."
                ]
            )
        }
    }
}

// Preserve saved choices as planning scenarios without implying that a particular
// temperature, illness or activity dictates a specific intake.
enum WaterClimate: String, CaseIterable {
    case normal, hot, veryHot

    var title: String {
        switch self {
        case .normal: "None"
        case .hot: "50% extra"
        case .veryHot: "100% extra"
        }
    }

    var multiplier: Double {
        switch self {
        case .normal: 1
        case .hot: 1.5
        case .veryHot: 2
        }
    }
}

enum FoodActivity: String, CaseIterable {
    case resting, light, cleanup, heavy

    var dailyCalories: Int {
        switch self {
        case .resting: 1_800
        case .light: 2_000
        case .cleanup: 2_500
        case .heavy: 3_000
        }
    }
}

struct ToolkitSupplies {
    let people: Int
    let pets: Int
    let days: Int
    let waterReserve: WaterClimate
    let food: FoodActivity

    var waterDays: Int { max(3, days) }
    var waterGallons: Double { Double((people + pets) * waterDays) * waterReserve.multiplier }
    var containers: Int { Int(ceil(waterGallons)) }
    var calories: Int { people * days * food.dailyCalories }

    func pounds(atKcalPerOunce density: Int) -> Double {
        Double(calories) / Double(16 * density)
    }

    static func rainGallons(squareFeet: Int, inches: Double, efficiencyPercent: Int) -> Double {
        // A square foot is 144 square inches. One US gallon is 231 cubic inches.
        Double(squareFeet) * 144 * inches / 231 * Double(efficiencyPercent) / 100
    }
}

struct ArkTreatmentSections: View {
    @Binding var treatment: ToolkitTreatment

    var body: some View {
        drinkingWaterSection
        treatmentSection
    }

    private var drinkingWaterSection: some View {
        Section {
            ToolkitInfoLine(
                systemImage: "xmark.octagon",
                text: "Use safe bottled water first. Obey do-not-drink and do-not-use orders. Avoid floodwater, dark water, floating debris and unusual odors. If unsure, find another source.",
                tint: .red
            )
            ToolkitInfoLine(
                systemImage: "exclamationmark.triangle",
                text: "Boiling and bleach cannot make water safe from fuel, toxic chemicals, heavy metals, salt or radioactive material. If suspected, use another source and contact public health.",
                tint: .red
            )
            ToolkitInfoLine(
                systemImage: "flame",
                text: "For germs, settle cloudy water and filter through a clean cloth. Bring clear water to a rolling boil for 1 minute, or 3 minutes above 6,500 feet. Cool and store in a sanitized, tightly covered container.",
                tint: .blue
            )
        } header: { Text("Drinking water").arkFieldHeading() }.arkRows()
    }

    private var treatmentSection: some View {
        Section {
            ToolkitInfoLine(
                systemImage: "exclamationmark.triangle",
                text: "For germs only, if boiling is impossible and local guidance allows. Bleach may miss parasites such as Giardia and Cryptosporidium. Follow any drinking-water directions on the label instead of this table.",
                tint: .orange
            )
            ToolkitInfoLine(
                systemImage: "drop",
                text: "Check the sodium hypochlorite percentage. Use fresh, plain, unscented liquid bleach labeled for disinfection, stored at room temperature under a year. Exclude splashless, color-safe and cleaner-added products. Never mix cleaners.",
                tint: .red
            )
            Picker("Water volume", selection: $treatment.batch) {
                ForEach(ToolkitTreatment.Batch.allCases, id: \.self) { batch in
                    Text(batch.rawValue).tag(batch)
                }
            }
            Picker("Label strength", selection: $treatment.strength) {
                ForEach(ToolkitTreatment.Strength.allCases, id: \.self) { strength in
                    Text(strength.rawValue).tag(strength)
                }
            }
            Picker("After filtering", selection: $treatment.condition) {
                ForEach(ToolkitTreatment.Condition.allCases, id: \.self) { condition in
                    Text(condition.rawValue).tag(condition)
                }
            }
            if treatment.isComplete {
                Toggle("I checked the water source, label and exact volume", isOn: $treatment.confirmed)
            }
            if let dose = treatment.dose {
                ToolkitResultRow(
                    title: "\(treatment.batch.rawValue) • \(treatment.strength.rawValue) • \(treatment.condition.rawValue)",
                    value: dose,
                    unit: "",
                    note: treatment.measurementNote
                )
            } else {
                Text("Use the exact listed volume and strength. If unsure, do not guess. Use another safe source.")
            }
            ToolkitInfoLine(
                systemImage: "timer",
                text: "Stir well. Wait 30 minutes. If there is no slight chlorine smell, repeat the same dose once, stir and wait 15 more minutes. If still absent or unsure, use another source. Smell cannot prove safety.",
                tint: .orange
            )
            Text("Store in a sanitized container with a tight lid. Use a timer and track each dose. This screen resets when you leave.")
        } header: {
            Text("Emergency bleach treatment").arkFieldHeading()
        } footer: {
            Text("US EPA emergency disinfection table. Do not combine with other dosing instructions.")
        }.arkRows()
    }
}

struct ToolkitTreatment: Equatable {
    enum Batch: String, CaseIterable {
        case unknown = "Select US gallons"
        case one = "1 US gallon"
        case two = "2 US gallons"
        case four = "4 US gallons"
        case eight = "8 US gallons"
    }

    enum Strength: String, CaseIterable {
        case unknown = "Other or unknown"
        case six = "6%"
        case eightPointTwoFive = "8.25%"
    }

    enum Condition: String, CaseIterable {
        case unknown = "Unsure"
        case clear = "Clear, not very cold"
        case doubleDose = "Cloudy, colored or very cold"
    }

    var batch: Batch = .unknown { didSet { confirmed = false } }
    var strength: Strength = .unknown { didSet { confirmed = false } }
    var condition: Condition = .unknown { didSet { confirmed = false } }
    var confirmed = false

    var isComplete: Bool { batch != .unknown && strength != .unknown && condition != .unknown }

    // Use just one measure per EPA table row. There is no fixed drops-to-teaspoon
    // conversion here. Keep the full matrix visible for source and test review.
    var dose: String? {
        guard confirmed, isComplete else { return nil }
        let doubled = condition == .doubleDose
        switch (batch, strength) {
        case (.unknown, _), (_, .unknown): return nil
        case (.one, .six): return doubled ? "16 drops" : "8 drops"
        case (.one, .eightPointTwoFive): return doubled ? "12 drops" : "6 drops"
        case (.two, .six): return doubled ? "32 drops" : "16 drops"
        case (.two, .eightPointTwoFive): return doubled ? "24 drops" : "12 drops"
        case (.four, .six): return doubled ? "2/3 teaspoon" : "1/3 teaspoon"
        case (.four, .eightPointTwoFive): return doubled ? "1/2 teaspoon" : "1/4 teaspoon"
        case (.eight, .six): return doubled ? "1 and 1/3 teaspoons" : "2/3 teaspoon"
        case (.eight, .eightPointTwoFive): return doubled ? "1 teaspoon" : "1/2 teaspoon"
        }
    }

    var measurementNote: String {
        let measure = batch == .one || batch == .two
            ? "Use a clean dropper."
            : "Use an exact measuring teaspoon. If you cannot measure the dose, do not guess."
        let adjustment = condition == .doubleDose ? " Already doubled. Do not double again." : ""
        return "\(measure)\(adjustment) Stir well and wait 30 minutes."
    }
}

// Match the actual decision boundaries without presenting a stale running clock.
enum ToolkitOutage: String, CaseIterable {
    case unknown = "Unknown"
    case short = "Under 4 hours"
    case four = "4 hours"
    case overFour = "Over 4, under 24 hours"
    case oneDay = "24 to under 48 hours"
    case twoDays = "48 hours or longer"

    enum FridgeAction {
        case verify, keepClosed, moveToIce, discard

        var title: String {
            switch self {
            case .verify: "Check temperature history"
            case .keepClosed: "Keep doors closed"
            case .moveToIce: "Move to ice now"
            case .discard: "Discard uncooled perishables"
            }
        }

        var note: String {
            switch self {
            case .verify:
                "Discard perishables if you cannot confirm they stayed at 40°F or colder."
            case .keepClosed:
                "A closed fridge may stay cold up to 4 hours. Prepare an iced cooler. Check temperatures when power returns."
            case .moveToIce:
                "Keep cold perishables at 40°F or colder in an iced cooler. Discard after 4 hours without power or another cold source."
            case .discard:
                "Discard meat, fish, milk, eggs, leftovers and other perishables unless a cold source kept them at 40°F or colder."
            }
        }
    }

    var fridgeAction: FridgeAction {
        switch self {
        case .unknown: .verify
        case .short: .keepClosed
        case .four: .moveToIce
        case .overFour, .oneDay, .twoDays: .discard
        }
    }
}

enum ToolkitFreezer: String, CaseIterable {
    case unknown = "Other or unknown"
    case half = "Half full"
    case full = "Full"

    func action(for outage: ToolkitOutage) -> String {
        switch (self, outage) {
        case (.unknown, _), (_, .unknown): "No time estimate"
        case (.half, .oneDay), (_, .twoDays): "At or past the estimate"
        case (.half, _): "About 24 hours if closed"
        case (.full, _): "About 48 hours if closed"
        }
    }
}

struct ToolkitBattery {
    let loadWh: Int
    let efficiencyPercent: Int

    init?(phoneCharges: Int, radioHours: Int, lightHours: Int, customWatts: Int, customHours: Int, inverter: Bool) {
        guard (customWatts == 0) == (customHours == 0) else { return nil }
        loadWh = phoneCharges * 15 + radioHours * 5 + lightHours * 10 + customWatts * customHours
        efficiencyPercent = inverter ? 85 : 90
    }

    var targetWh: Int {
        // Round up once, after applying both the loss assumption and 25% margin.
        (loadWh * 125 + efficiencyPercent - 1) / efficiencyPercent
    }
}

enum ToolkitPower {
    static let generatorWarning = "Carbon monoxide kills. Run generators outdoors only, more than 20 feet from buildings, doors, windows and vents. Point exhaust away from all buildings. Never use a porch or garage, even with doors open."

    static func generatorGallons(rateHundredths: Int, hoursPerDay: Int, days: Int) -> Double? {
        guard rateHundredths > 0 else { return nil }
        // Hundredths of a gallon/hour × hours × 1.10, rounded up to a tenth.
        let tenths = (rateHundredths * hoursPerDay * days * 11 + 99) / 100
        return Double(tenths) / 10
    }
}

struct ToolkitTrip {
    let rangeMiles: Int
    let minutes: Int?
    let needsFuel: Bool
    let fuelDifference: Double

    init?(tankGallons: Double, fuelPercent: Int, mpg: Int, miles: Int, averageMPH: Int) {
        guard mpg > 0 else { return nil }
        // The half-gallon tank steps and whole fuel percentages are exact in
        // thousandths of a gallon. Never round a shortfall down to zero.
        let fuelThousandths = Int((tankGallons * 10).rounded()) * fuelPercent
        let rangeThousandths = fuelThousandths * mpg
        rangeMiles = rangeThousandths / 1_000
        minutes = averageMPH > 0 ? (miles * 60 + averageMPH - 1) / averageMPH : nil
        let delta = rangeThousandths - miles * 1_000
        needsFuel = delta < 0
        let divisor = mpg * 100
        let tenths = needsFuel ? (-delta + divisor - 1) / divisor : delta / divisor
        fuelDifference = Double(tenths) / 10
    }
}

struct ToolkitWalk {
    let minutes: Int
    let days: Int

    init?(miles: Int, mph: Double, hoursPerDay: Int) {
        guard miles > 0, mph > 0, hoursPerDay > 0 else { return nil }
        minutes = Int(ceil(Double(miles * 60) / mph))
        let dailyMinutes = hoursPerDay * 60
        days = (minutes + dailyMinutes - 1) / dailyMinutes
    }
}

private func travelTime(minutes: Int) -> String {
    if minutes < 60 { return "\(minutes) min" }
    if minutes.isMultiple(of: 60) { return "\(minutes / 60) hr" }
    return "\(minutes / 60) hr \(minutes % 60) min"
}

private struct ToolkitCheckItem: Identifiable, Hashable {
    let id: String
    let text: String
}

private struct ToolkitResultRow: View {
    let title: String
    let value: String
    let unit: String
    let note: String

    private var formattedValue: String {
        unit.isEmpty ? value : "\(value) \(unit)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)
            Text(formattedValue)
                .font(unit.isEmpty ? .title2 : .largeTitle)
                .fontWeight(.bold)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            Text(note)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(formattedValue). \(note)")
    }
}

private struct ToolkitInfoLine: View {
    let systemImage: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: systemImage)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(tint)
                .frame(width: 18)
                .padding(.top, 2)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ToolkitChecklistSection: View {
    let title: String
    let systemImage: String
    let items: [ToolkitCheckItem]
    @Binding var savedIDs: String

    var body: some View {
        // Freeze one snapshot for both the header and the lazy row builders.
        let completedIDs = Set(savedIDs.split(separator: "\n").map(String.init))
        Section {
            ForEach(items) { item in
                let checked = completedIDs.contains(item.id)
                Button {
                    var updated = Set(savedIDs.split(separator: "\n").map(String.init))
                    if !updated.insert(item.id).inserted { updated.remove(item.id) }
                    savedIDs = updated.sorted().joined(separator: "\n")
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(checked ? Color.arkInteractiveForeground : Color.arkTextMuted)
                            .padding(.top, 2)
                        Text(item.text)
                            .foregroundStyle(Color.arkTextPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("arkfile_checklist_\(item.id)")
                .accessibilityLabel(item.text)
                .accessibilityValue(checked ? "Checked" : "Unchecked")
            }
        } header: {
            let count = items.filter { completedIDs.contains($0.id) }.count
            Label("\(title) · \(count)/\(items.count)", systemImage: systemImage).arkFieldHeading()
        }.arkRows()
    }

}

private struct ToolkitReferenceCard: View {
    let title: String
    let systemImage: String
    let lines: [String]

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label(title, systemImage: systemImage)
                    .font(.headline)
                ForEach(lines, id: \.self) { line in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 5))
                            .foregroundStyle(.secondary)
                            .padding(.top, 3)
                        Text(line)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.vertical, 4)
        }.arkRows()
    }
}

private func compactNumber(_ value: Double, maxFractionDigits: Int = 1) -> String {
    value.formatted(.number.precision(.fractionLength(0...maxFractionDigits)))
}

private func wholeNumber(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0)))
}

#endif
