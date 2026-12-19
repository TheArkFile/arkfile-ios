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
import SwiftUI

enum ArkFileSafetyReview {
    static let dateLabel = "December 18, 2026"
}

struct ArkFileSurvivalGuideBlockView: View {
    let block: ArkFileSurvivalGuideBlock
    let accent: Color
    var highlightQuery: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title = block.title {
                Label(title, systemImage: block.style.systemImage)
                    .font(.system(.title2, design: .serif, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(block.style.titleColor(accent: accent))
            }
            if let body = block.body {
                Text(highlighted(body))
                    .font(.body)
                    .foregroundStyle(Color.arkTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !block.lines.isEmpty {
                VStack(alignment: .leading, spacing: 13) {
                    ForEach(Array(block.lines.enumerated()), id: \.offset) { index, line in
                        if index > 0 && (block.id == "medical-choking" || block.id == "medical-child-cpr") {
                            Divider()
                        }
                        HStack(alignment: .top, spacing: 10) {
                            if block.style == .steps {
                                Text("\(index + 1)")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(Color.arkAppSurface)
                                    .padding(4)
                                    .frame(minWidth: 24, minHeight: 24)
                                    .background(accent, in: Capsule())
                            } else {
                                Image(systemName: block.style.bulletImage)
                                    .font(.caption)
                                    .foregroundStyle(block.style.titleColor(accent: accent))
                                    .frame(minWidth: 18)
                                    .padding(.top, 3)
                            }
                            Text(highlighted(line))
                                .font(.body)
                                .fontWeight(index == 0 && block.id.hasPrefix("medical-") ? .semibold : .regular)
                                .lineSpacing(2)
                                .foregroundStyle(Color.arkTextPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(block.style.backgroundColor(accent: accent))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(block.style.borderColor(accent: accent), lineWidth: 1)
        }
    }

    /// Marks every occurrence of the active search query so users under stress can
    /// spot the exact matching phrase instead of rereading a whole section.
    private func highlighted(_ string: String) -> AttributedString {
        var attributed = AttributedString(string)
        if block.id == "medical-choking" || block.id == "medical-child-cpr" {
            for label in ["Infant under 1 year.", "Child age 1 to puberty.", "Adult or child age 1 or older.", "In late pregnancy"] {
                if let range = attributed.range(of: label) {
                    attributed[range].inlinePresentationIntent = .stronglyEmphasized
                }
            }
        }
        let query = highlightQuery
        guard !query.isEmpty else {
            return attributed
        }
        var searchStart = attributed.startIndex
        while searchStart < attributed.endIndex,
              let range = attributed[searchStart...].range(
                of: query,
                options: [.caseInsensitive, .diacriticInsensitive]
              ) {
            attributed[range].backgroundColor = Color.arkLockedForeground.opacity(0.35)
            attributed[range].inlinePresentationIntent = .stronglyEmphasized
            searchStart = range.upperBound
        }
        return attributed
    }
}

struct ArkFileSurvivalGuideSection: Identifiable {
    let id: String
    let title: String
    let shortTitle: String
    let lede: String
    let systemImage: String
    let accent: Color
    let blocks: [ArkFileSurvivalGuideBlock]

    func showing(_ matches: [ArkFileSurvivalGuideBlock]) -> Self {
        Self(id: id, title: title, shortTitle: shortTitle, lede: lede,
             systemImage: systemImage, accent: accent, blocks: matches)
    }
}

struct ArkFileSurvivalGuideBlock: Identifiable {
    enum Style: Equatable {
        case plain
        case info
        case warning
        case danger
        case steps
        case checklist

        var systemImage: String {
            switch self {
            case .plain:
                "text.alignleft"
            case .info:
                "info.circle"
            case .warning:
                "exclamationmark.triangle"
            case .danger:
                "exclamationmark.octagon"
            case .steps:
                "list.number"
            case .checklist:
                "checklist"
            }
        }

        var bulletImage: String {
            switch self {
            case .danger, .warning:
                "exclamationmark.triangle.fill"
            case .info:
                "info.circle.fill"
            case .steps:
                "circle"
            case .plain, .checklist:
                "checkmark.circle.fill"
            }
        }

        func titleColor(accent: Color) -> Color {
            switch self {
            case .danger:
                Color.arkEmergency
            case .warning:
                Color.arkLockedForeground
            case .info:
                Color.arkInteractiveForeground
            case .plain, .steps, .checklist:
                accent
            }
        }

        func backgroundColor(accent: Color) -> Color {
            switch self {
            case .danger:
                Color.red.opacity(0.08)
            case .warning:
                Color.arkLockedForeground.opacity(0.10)
            case .info:
                Color.arkInteractiveForeground.opacity(0.08)
            case .steps:
                accent.opacity(0.08)
            case .plain, .checklist:
                Color.arkAppSurfaceSecondary
            }
        }

        func borderColor(accent: Color) -> Color {
            switch self {
            case .danger:
                Color.red.opacity(0.35)
            case .warning:
                Color.arkLockedForeground.opacity(0.35)
            case .info:
                Color.arkInteractiveForeground.opacity(0.30)
            case .steps:
                accent.opacity(0.30)
            case .plain, .checklist:
                Color.arkAppBorder
            }
        }
    }

    let id: String
    let title: String?
    let body: String?
    let lines: [String]
    let style: Style

    var searchableText: [String] {
        [title, body].compactMap { $0 } + lines
    }

    static func plain(_ id: String, _ title: String, body: String? = nil, lines: [String] = []) -> Self {
        Self(id: id, title: title, body: body, lines: lines, style: .plain)
    }

    static func info(_ id: String, _ title: String, body: String? = nil, lines: [String] = []) -> Self {
        Self(id: id, title: title, body: body, lines: lines, style: .info)
    }

    static func warning(_ id: String, _ title: String, body: String? = nil, lines: [String] = []) -> Self {
        Self(id: id, title: title, body: body, lines: lines, style: .warning)
    }

    static func danger(_ id: String, _ title: String, body: String? = nil, lines: [String] = []) -> Self {
        Self(id: id, title: title, body: body, lines: lines, style: .danger)
    }

    static func steps(_ id: String, _ title: String, lines: [String]) -> Self {
        Self(id: id, title: title, body: nil, lines: lines, style: .steps)
    }

    static func checklist(_ id: String, _ title: String, lines: [String]) -> Self {
        Self(id: id, title: title, body: nil, lines: lines, style: .checklist)
    }
}

/// Keep the section as the stable identity. A direct hit can also give the
/// caller an anchor inside that section, just like the Home emergency links.
struct ArkFileGuideSearchMatch: Identifiable, Equatable {
    let id: String
    let blockID: String?
    let title: String
    let systemImage: String
}

enum ArkFileSurvivalGuideSearch {
    private static let terms: [String: [String]] = [
        "medical-cpr": ["cpr", "cardiac arrest", "not breathing", "aed", "chest compressions"],
        "medical-child-cpr": ["child cpr", "infant cpr", "baby cpr", "pediatric cpr", "cpr for babies", "cpr infant", "cpr baby", "cpr child"],
        "medical-choking": ["choke", "choking", "heimlich", "baby choking", "infant choking", "child choking"],
        "medical-bleeding": ["bleeding", "tourniquet", "blood loss", "hemorrhage"],
        "medical-stroke": ["stroke", "fast", "mini stroke"],
        "medical-heart-attack": ["heart attack", "chest pain", "chest pressure"],
        "medical-anaphylaxis": ["allergy", "allergic reaction", "epipen", "anaphylaxis", "epinephrine"],
        "medical-burns": ["burn", "burns", "scald", "chemical burn", "electrical burn"],
        "medical-heat-stroke": ["heatstroke", "heat stroke", "heat exhaustion"],
        "medical-overdose": ["narcan", "overdose", "naloxone"],
        "medical-seizure": ["seizure", "seizures"],
        "medical-poisoning": ["poison control", "poison", "poisoning"],
        "care-infant-feeding": ["formula", "baby formula", "infant formula"],
        "care-pregnancy": ["pregnant", "childbirth", "labor", "labour", "pregnancy", "birth", "postpartum", "emergency childbirth"],
        "shelter-carbon-monoxide": ["co alarm", "carbon monoxide", "carbon monoxide poisoning"],
        "power-generator": ["generator", "generator safety"],
        "fire-home": ["house fire", "home fire"],
        "water-treatment": ["boil water", "boiling water", "purification", "water treatment"],
        "water-boil-advisory": ["boil water advisory"],
        "food-safety": ["food safety", "fridge", "freezer", "refrigerator"],
        "hazards-actions": ["tsunami", "tornado", "flood", "lightning", "earthquake", "hurricane"]
    ]

    /// Show the complete card, including warnings. A heading or common
    /// emergency term outranks a passing mention in another topic.
    static func sections(for query: String) -> [ArkFileSurvivalGuideSection] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !term.isEmpty else { return ArkFileSurvivalGuideContent.sections }
        var direct = [ArkFileSurvivalGuideSection]()
        var other = [ArkFileSurvivalGuideSection]()
        for section in ArkFileSurvivalGuideContent.sections {
            if section.shortTitle.lowercased() == term || section.title.lowercased() == term {
                direct.append(section)
                continue
            }
            var exact = [ArkFileSurvivalGuideBlock]()
            var headings = [ArkFileSurvivalGuideBlock]()
            var mentions = [ArkFileSurvivalGuideBlock]()
            for block in section.blocks {
                if terms[block.id]?.contains(term) == true || block.title?.lowercased() == term {
                    exact.append(block)
                } else if block.title?.localizedStandardContains(term) == true {
                    headings.append(block)
                } else if block.searchableText.contains(where: { $0.localizedStandardContains(term) }) {
                    mentions.append(block)
                }
            }
            if !exact.isEmpty || !headings.isEmpty {
                let hit = section.showing(exact + headings + mentions)
                if exact.isEmpty { direct.append(hit) } else { direct.insert(hit, at: 0) }
            } else if !mentions.isEmpty {
                other.append(section.showing(mentions))
            } else if [section.title, section.shortTitle, section.lede].contains(where: { $0.localizedStandardContains(term) }) {
                other.append(section)
            }
        }
        return direct + other
    }

    static func matches(for query: String, limit: Int = 3) -> [ArkFileGuideSearchMatch] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, limit > 0 else { return [] }
        return sections(for: trimmed).prefix(limit).map { section in
            let term = trimmed.lowercased()
            let target = section.blocks.first.flatMap { block in
                terms[block.id]?.contains(term) == true || block.title?.localizedStandardContains(term) == true
                    ? block : nil
            }
            return ArkFileGuideSearchMatch(
                id: section.id, blockID: target?.id, title: target?.title ?? section.title, systemImage: section.systemImage
            )
        }
    }
}

enum ArkFileSurvivalGuideContent {
    static let sections: [ArkFileSurvivalGuideSection] = [
        .init(
            id: "intro",
            title: "Start Here: Emergency Survival 101",
            shortTitle: "Start",
            lede: "Get to safety, call for help and check for immediate threats to life.",
            systemImage: "list.clipboard",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .danger(
                    "intro-official",
                    "Danger right now",
                    lines: [
                        "Get clear of fire, traffic, rising water, electricity or fumes before helping. Don’t enter an unsafe scene.",
                        "For a life-threatening emergency, call 911 in the U.S. or your local emergency number. Give your exact location, callback number and what happened. Use speakerphone and follow the dispatcher.",
                        "Check for unresponsiveness, abnormal breathing and severe bleeding. Send someone for an AED and first aid kit. Start urgent care immediately.",
                        "No signal? Have someone signal from safety or carry a written location and needs. Continue lifesaving care. Follow current local orders for the specific hazard. A saved forecast or an older manual can be out of date."
                    ]
                ),
                .plain(
                    "intro-threes",
                    "What comes first?",
                    lines: [
                        "There’s no safe countdown for air, warmth, water or food. Treat immediate threats first.",
                        "Prevent another injury. Get out of heat, cold or smoke. Check anyone who depends on electricity, medicine or help to move.",
                        "Once safe, arrange clean water, sanitation, food and a way to hear updates."
                    ]
                ),
                .steps(
                    "intro-first-ten",
                    "Once immediate threats are under control",
                    lines: [
                        "Account for everyone, including children, visitors and pets. Report anyone missing and where they were last seen.",
                        "Check whether officials say to evacuate or shelter. Avoid damaged buildings, floodwater and fallen wires.",
                        "Send one short update with your location and plan to your out-of-area contact. Set the next check-in time.",
                        "Check remaining medication, device battery time, safe water and shelter. Ask for help before something runs out."
                    ]
                ),
                .checklist(
                    "intro-timeframes",
                    "Plan in stages",
                    lines: [
                        "Pack what you can carry if you must leave quickly. Include medication, water, food, a light, a radio, chargers and ID.",
                        "At home, start with three days of supplies. Work toward two weeks if practical. Plan for power, sanitation, heat and cooling.",
                        "Arrange backup support and ways to refill prescriptions and resupply. Leave when ordered, even if your kit is incomplete."
                    ]
                )
            ]
        ),
        .init(
            id: "water",
            title: "Water storage and treatment",
            shortTitle: "Water",
            lede: "Check the advisory before treating water. Clear water can still be unsafe.",
            systemImage: "drop",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .danger(
                    "water-chemicals",
                    "Check the water advisory first",
                    lines: [
                        "Do not use means avoid all contact. Use safe bottled water for every purpose until officials clear the supply.",
                        "Do not drink means use bottled water for drinking, cooking, ice, brushing teeth and pets. Follow local rules for washing.",
                        "Boiling and bleach cannot fix fuel, toxic chemicals, salt or radioactive contamination. Avoid floodwater and suspicious sources even if they look clear.",
                        "A boil-water advisory concerns germs. Use bottled water or follow “Boil water to kill germs.”"
                    ]
                ),
                .checklist(
                    "water-store",
                    "How much water to put aside",
                    lines: [
                        "Start with at least 1 U.S. gallon (3.8 L) per person per day for drinking and basic hygiene. This is a storage target, not a drinking goal.",
                        "That’s 3 gallons per person for three days. Aim for 14 gallons per person for two weeks if possible.",
                        "For pets, start with an estimate of one gallon per pet per day. Adjust for size and conditions. Large animals may need much more.",
                        "Add extra for heat, strenuous work, illness, pregnancy, breastfeeding and medical care."
                    ]
                ),
                .steps(
                    "water-storage",
                    "Store water safely",
                    lines: [
                        "Choose unopened commercial bottled water when possible. Check the expiration date.",
                        "For home storage, use a clean, sanitized food-grade container with a tight lid. Never reuse a container that held toxic chemicals.",
                        "Fill with safe drinking water. Label it with the date. Store somewhere cool and dark, away from fuel and cleaners.",
                        "Replace home-filled water every 6 months. Pour it out or use a clean spout to avoid dipping hands or cups into the supply."
                    ]
                ),
                .plain(
                    "water-hidden",
                    "Backup water at home",
                    lines: [
                        "Use ice made with safe water before the advisory, or liquid from undamaged canned fruit or vegetables.",
                        "Treat water in household plumbing as suspect if contamination could have entered the system. Hot water tanks can scald or shock you. Ask the utility before draining one.",
                        "Roof runoff and rain barrels can collect germs and chemicals. Keep them separate from drinking water. Use for nonfood plants or other low-contact tasks.",
                        "Never drink pool, radiator, waterbed or floodwater. If supplies are short, ask local emergency management about distribution sites."
                    ]
                ),
                .steps(
                    "water-treatment",
                    "Boil water to kill germs",
                    lines: [
                        "If fuel, chemicals or radioactive material may be present, or officials say do not drink or do not use, switch to a safe source. Boiling will not help.",
                        "If cloudy, let sediment settle and pour off the clearer water, or strain through a clean cloth or coffee filter.",
                        "Bring clear water to a full rolling boil for 1 minute. Above 6,500 feet (about 2,000 m), boil for 3 minutes.",
                        "Cool naturally, then store in a clean, sanitized container with a tight lid. Don’t add untreated ice.",
                        "If boiling is impossible, use a labeled drinking water treatment. Check the product limits first. Bleach works poorly against some parasites. Many portable filters miss viruses. Follow local guidance."
                    ]
                ),
                .checklist(
                    "water-boil-advisory",
                    "During a boil-water advisory",
                    lines: [
                        "Use bottled or correctly boiled water for drinking, ice, cooking, brushing teeth, rinsing food and pets. Ready-to-feed infant formula is safest during water emergencies.",
                        "Skip fridge dispensers and ice makers, even if filtered. Discard ice and uncooked foods made with suspect water.",
                        "Follow local washing instructions. Avoid swallowing bath water. Sponge-bathe young children with safe water.",
                        "Use disposable dishes or a dishwasher with a sanitizing cycle if your local advisory allows. Keep cleaning chemicals out of drinking water.",
                        "Wait for the official all-clear. Follow utility instructions to flush pipes, appliances and ice makers and replace affected filters."
                    ]
                ),
                .danger(
                    "water-dehydration",
                    "Dehydration and danger signs",
                    lines: [
                        "Confusion, fainting, no urine, rapid breathing or a racing heart can be serious. Get emergency help immediately. Call 911 in the U.S. or your local emergency number.",
                        "If confused, very drowsy or unable to swallow, give nothing by mouth. If heat stroke is possible, start rapid cooling while help is on the way.",
                        "Thirst, dark urine, dry mouth or dizziness can be early signs. Rest somewhere cool. If fully alert and able to swallow, take small, frequent sips of safe water.",
                        "Seek help early for infants, fewer wet diapers, persistent vomiting or symptoms that don’t improve."
                    ]
                )
            ]
        ),
        .init(
            id: "shelter",
            title: "Shelter, Warmth, and Cooling",
            shortTitle: "Shelter",
            lede: "Choose shelter based on the danger. Plan a backup if heat or cooling fails.",
            systemImage: "house",
            accent: Color.arkLockedForeground,
            blocks: [
                .checklist(
                    "shelter-hazards",
                    "Choose shelter for the hazard",
                    lines: [
                        "Tornado or destructive wind — go to a sturdy building or storm shelter. Choose a basement or small windowless room on the lowest safe level. Cover your head and neck. Avoid mobile homes and overpasses.",
                        "Flood or storm surge — move early to high ground. Avoid basements and flooded routes. If trapped, go to the highest safe level with a way out, never a closed attic.",
                        "Wildfire — evacuate promptly as directed. For smoke alone, stay in cleaner air with windows shut and air set to recirculate if you can stay cool.",
                        "Earthquake indoors — drop, cover your head and neck under sturdy furniture if available, and hold on until shaking stops. Stay away from windows.",
                        "Chemical release — follow official directions to leave or seal a room. Do not assume a basement is safe."
                    ]
                ),
                .steps(
                    "shelter-warm-room",
                    "Stay warm during a winter outage",
                    lines: [
                        "Never use a stove, oven, charcoal grill or generator to heat a home. Carbon monoxide can kill. If an alarm sounds, get outside and call emergency services.",
                        "Choose a small dry room. Close unused rooms and reduce drafts without blocking vents, flues or escape routes.",
                        "Change out of damp clothes. Add dry layers and insulation underneath as well as on top. Keep infants on a firm, flat sleep surface free of loose bedding.",
                        "Use only indoor-rated heaters as directed. Keep space heaters 3 feet from anything that burns. Plug electric heaters directly into a wall and switch off before sleeping or leaving.",
                        "Arrange warmer shelter early. Confusion, slurred speech or extreme drowsiness can mean hypothermia. Seek emergency care. Handle gently, replace wet clothing and warm the trunk gradually with dry layers."
                    ]
                ),
                .danger(
                    "shelter-carbon-monoxide",
                    "Carbon monoxide (CO) alarm or symptoms",
                    lines: [
                        "Get everyone outside into fresh air immediately. Call 911 in the U.S. or your local emergency number from outside. Stay out until responders clear the building.",
                        "CO has no smell or color. Headache, dizziness, nausea, weakness, chest pain or confusion are warning signs, especially if several people feel sick.",
                        "Never run a portable generator indoors or in a garage, even with doors open. Keep it outdoors more than 20 feet from buildings and openings with exhaust pointing away.",
                        "Keep grills, camp stoves and outdoor heaters outside. Install working battery-backed CO alarms on every level and near sleeping areas."
                    ]
                ),
                .checklist(
                    "shelter-cooling",
                    "Stay cool without power",
                    lines: [
                        "Confusion, collapse or seizures in the heat may mean heat stroke. Call emergency services and cool immediately with cool water and wet cloths. Give nothing by mouth.",
                        "Move early to air conditioning or a cooling center. Check on older neighbors, infants and people who need help getting there.",
                        "Block direct sun. Open windows only if the air outside is cooler and clean. Do not rely on a fan alone in extreme heat.",
                        "Use a cool shower or damp skin and rest. If fully alert, drink water regularly. Follow medical fluid limits."
                    ]
                ),
                .plain(
                    "shelter-field",
                    "Shelter outdoors",
                    lines: [
                        "Pick a dry spot sheltered from wind. Avoid flood channels, exposed ridges, unstable trees and overhead dead branches.",
                        "Insulate yourself from the ground, change into dry layers and use a waterproof cover. Keep your face clear and maintain airflow.",
                        "Never burn fuel in a tent or enclosed shelter. For lightning, get into a substantial building or enclosed hardtop vehicle. A tent is unsafe."
                    ]
                )
            ]
        ),
        .init(
            id: "fire",
            title: "Fire safety at home and outdoors",
            shortTitle: "Fire",
            lede: "Get clear of a building fire first. Outdoors, prevent a campfire from becoming a wildfire.",
            systemImage: "flame",
            accent: Color.arkLockedForeground,
            blocks: [
                .danger(
                    "fire-home",
                    "If a building is on fire",
                    lines: [
                        "Get out now. Use a safe exit and stairs. Stay low under smoke and close doors behind you if safe. Don’t stop for belongings.",
                        "If a door or handle feels hot or smoke is coming in, keep the door closed. Use another way out.",
                        "If trapped, shut the door between you and the fire. Call 911 in the U.S. or your local emergency number. Give your exact room and signal at a window.",
                        "Meet outside and call from safety. Tell responders who may be inside. Never go back in."
                    ]
                ),
                .danger(
                    "fire-do-not",
                    "When to skip a campfire",
                    lines: [
                        "Check local closures and fire restrictions before lighting anything. Skip a fire in wind, drought or dry vegetation, or if you lack water to put it out.",
                        "Never light a fire in a tent, vehicle, garage or enclosed shelter. Carbon monoxide can kill.",
                        "Do not use gasoline, aerosols, plastics, treated wood or trash as fuel."
                    ]
                ),
                .plain(
                    "fire-triangle",
                    "Why a fire can restart",
                    body: "A fire needs heat, fuel and oxygen. Hot coals under soil or ashes can flare up when air reaches them. Soak and stir a wood campfire until it is completely cold."
                ),
                .steps(
                    "fire-one-match",
                    "Small campfires where permitted",
                    lines: [
                        "Use an established fire ring in a clear area away from tents, gear, brush and overhead branches. Have water and a shovel ready.",
                        "Use a little dry tinder and loose kindling. Add small pieces of firewood only when the kindling catches.",
                        "Keep it small and attended. Keep children and pets back. Put the fire out before sleeping, leaving or if wind picks up.",
                        "If fire spreads, get clear and call emergency services. Report the location and stay out of its path."
                    ]
                ),
                .checklist(
                    "fire-fuel",
                    "Before lighting",
                    lines: [
                        "Confirm local rules permit burning. A fire ring alone is not permission.",
                        "Use only permitted local fuel. Keep spare wood and flammables well away.",
                        "Set aside enough water to fully soak the fire and coals."
                    ]
                ),
                .steps(
                    "fire-extinguish",
                    "Put a campfire completely out",
                    lines: [
                        "Pour water slowly over the wood, coals and edges of the fire ring. Stand back from steam.",
                        "Stir the wet ashes with a shovel and expose hidden embers.",
                        "Add more water and stir again. Check for remaining heat without touching hot coals.",
                        "Stay until everything is cold. Never bury hot coals. This method is for a wood campfire, never a grease or electrical fire."
                    ]
                )
            ]
        ),
        .init(
            id: "medical",
            title: "Medical and First Aid",
            shortTitle: "Medical",
            lede: "Check for danger first. Call 911 in the U.S. or your local emergency number. Use speakerphone so you can help while you listen.",
            systemImage: "cross.case",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .warning(
                    "medical-training",
                    "Training Matters",
                    body: "Practice first aid, CPR, using a defibrillator (AED) and bleeding control in a hands-on class. In an emergency, call for help and follow the dispatcher. You can start chest compressions without training."
                ),
                .danger(
                    "medical-call",
                    "Unresponsive or struggling to breathe",
                    lines: [
                        "Check scene safety. Shout, tap and look for normal breathing for no more than 10 seconds. Call 911 in the U.S. or your local emergency number on speaker. Send someone for an AED and help.",
                        "Unresponsive and not breathing normally, even if gasping? Start CPR immediately. If breathing normally but unresponsive, turn onto the side unless spine injury is suspected. Keep checking breathing.",
                        "Severe choking? Start age-appropriate choking care below. Suspected anaphylaxis? Use their prescribed epinephrine immediately. Keep someone with them. These signs also require emergency action.",
                        "Chest pressure, sudden weakness on one side, trouble speaking or sudden loss of balance or vision.",
                        "Blood spurting or pooling, a major injury, severe burns or suspected carbon monoxide poisoning.",
                        "Confusion or collapse after heat or cold exposure, a first seizure or a seizure lasting over 5 minutes."
                    ]
                ),
                .steps(
                    "medical-cpr",
                    "Hands-Only CPR (Adults and Teens)",
                    lines: [
                        "If safe, check for a response and normal breathing. No response and no normal breathing, or only gasping? Call 911 in the U.S. or your local emergency number on speaker. Send someone for an AED.",
                        "Start compressions now, even without training. On a firm surface, lay them on their back. Put the heel of one hand in the center of the chest and the other hand on top.",
                        "Arms straight, press 100 to 120 times per minute, 2 to 2.4 inches (5 to 6 cm) deep. Let the chest rise fully between pushes.",
                        "If trained, add 2 breaths every 30 pushes, especially after drowning or overdose. For a child or infant use the age-specific instructions.",
                        "Use the AED immediately when available. Follow its prompts. Stand clear for analysis and shocks, then resume CPR as directed.",
                        "Continue until signs of life return, help takes over, you cannot continue or it becomes unsafe."
                    ]
                ),
                .steps(
                    "medical-child-cpr",
                    "CPR for Children and Infants",
                    lines: [
                        "For infants and children before puberty, excluding newborns at delivery. No response and no normal breathing? Gasping is abnormal. Call 911 in the U.S. or your local emergency number on speaker. Send someone for an AED.",
                        "Start now. With them on their back on a firm surface, press the center of the chest one-third of its depth, 100 to 120 times a minute. Let it rise fully between pushes.",
                        "Infant under 1 year. Press with the heel of one hand just below the nipple line, about 1½ inches (4 cm) deep.",
                        "Child age 1 to puberty. Press with one or both hands, about 2 inches (5 cm) deep.",
                        "If you are the only rescuer, repeat 30 pushes and 2 breaths. If unable to give breaths, keep pressing.",
                        "Lift the chin. For babies, keep the head neutral and cover mouth and nose with your mouth. For children, tilt slightly back, pinch the nose and cover the mouth. Give each breath over 1 second until the chest rises.",
                        "Use the AED promptly, with pediatric pads or mode for young children if available. Follow prompts. Resume CPR until signs of life return, help takes over, you cannot continue or it becomes unsafe."
                    ]
                ),
                .steps(
                    "medical-stroke",
                    "Stroke: Think FAST",
                    lines: [
                        "Call 911 in the U.S. or your local emergency number for even one sudden sign, even if it goes away. Ask for an ambulance.",
                        "Face, arms, speech. Is the smile uneven? Does one arm drift down when both are raised? Is speech slurred or hard to understand?",
                        "Also watch for sudden loss of balance or vision, one-sided numbness or weakness, confusion or an intense unexplained headache.",
                        "Time matters. Note when symptoms began or when they were last known to be well. Stay with them and watch their breathing.",
                        "Avoid food, drink and medicine, including aspirin, unless emergency professionals direct you. If unresponsive and not breathing normally, start CPR."
                    ]
                ),
                .steps(
                    "medical-heart-attack",
                    "Heart Attack",
                    lines: [
                        "Suspect a heart attack? Call 911 in the U.S. or your local emergency number immediately, even if symptoms come and go. Ask for an ambulance. Do not drive yourself.",
                        "Chest pain, pressure or discomfort is the most common symptom in both women and men.",
                        "Shortness of breath, arm, jaw or back pain, cold sweat, nausea, lightheadedness or unusual fatigue can occur with or without chest pain.",
                        "Stop activity. Rest in a comfortable position. Follow the dispatcher's advice about aspirin. Stay with the person and have someone bring an AED.",
                        "If unresponsive and not breathing normally (including gasping), start CPR at once and use the AED as directed."
                    ]
                ),
                .steps(
                    "medical-scene",
                    "Life Threats First",
                    lines: [
                        "Stay clear of traffic, fire, electrical lines, fumes, floodwater and other hazards.",
                        "Shout and tap gently. Check breathing and look for life-threatening bleeding for no more than 10 seconds. For any life threat, call 911 in the U.S. or your local emergency number on speaker.",
                        "No response and no normal breathing? Gasping is abnormal. Start CPR immediately. Send someone for an AED and follow its prompts.",
                        "Apply firm pressure at once to stop severe bleeding. Have a second helper control bleeding while you give CPR if needed.",
                        "Stay with them and keep checking breathing. Avoid moving someone with a possible spine injury unless needed for safety, CPR or other lifesaving care."
                    ]
                ),
                .steps(
                    "medical-bleeding",
                    "Bleeding Control",
                    lines: [
                        "Blood spurting, flowing continuously or pooling? Press directly on the wound or around any embedded object now and call 911 in the U.S. or your local emergency number on speaker. Ask someone nearby to help.",
                        "Find where the blood is coming from. Use gloves if available. Lay gauze or a clean folded shirt directly over the source. Press firmly with the heel of your hand against a firm surface. Leave embedded objects in place and press on either side.",
                        "Hold steady pressure until bleeding stops, a tourniquet controls it or someone takes over. Don’t lift to check. Have a helper take over without a gap in pressure if you tire.",
                        "For life-threatening arm or leg bleeding, use a commercial tourniquet promptly if trained. Follow its instructions and tighten until bleeding stops. Note the time. Never loosen or remove it yourself.",
                        "Only pack wounds if trained, for suitable sites such as the groin or shoulder, or a limb without a tourniquet. Keep firm pressure on the packing.",
                        "Blood soaking through during pressure? Keep the first pad in place and maintain pressure. If needed use one extra pad on top. Replace only that upper pad. Don’t build a stack.",
                        "After control with pressure alone, secure the pad with a bandage if available. Compare warmth, color and feeling in fingers or toes before and after securing. If bleeding restarts remove the outer bandage, leave the original pad and press again. Never loosen a tourniquet.",
                        "Pale, cool skin, rapid breathing, dizziness or confusion can mean shock. Keep them still, warm and under observation. No food or drink. Check breathing. Start CPR if unresponsive and not breathing normally.",
                        "Urgent evacuation is still needed. Keep pressure going as needed. Have someone signal your position or seek safe transport. Pass on what happened, changes in alertness and the time of any tourniquet."
                    ]
                ),
                .checklist(
                    "medical-burns",
                    "Burns",
                    lines: [
                        "Call 911 in the U.S. or your local emergency number for chemical, electrical, deep or large burns, breathing trouble, burns to the face, hands, feet, joints or groin, or burns in very young or older people.",
                        "Electrical injury — stay back until the power is safely disconnected. Keep clear of fallen lines. Once safe, check for a response and normal breathing. If unresponsive and not breathing normally, start CPR and use an AED as soon as possible.",
                        "Only after lifesaving care, cool an electrical burn with clean, cool running water for at least 15 minutes. Even a small mark can hide internal injury.",
                        "For chemicals, protect yourself. Remove contaminated clothing safely. Brush dry powder off with gloves or a cloth before flushing with clean water for at least 15 minutes. For eyes, keep rinsing until help arrives.",
                        "For a heat burn, stop the burning safely. Remove nearby jewelry and loose clothing. Leave stuck fabric in place. Aim for 20 minutes of clean, cool running water on the burn. Keep the rest of the person warm.",
                        "Cover a heat burn loosely with a clean nonstick dressing. Avoid ice, butter and creams. Leave blisters intact."
                    ]
                ),
                .checklist(
                    "medical-choking",
                    "Choking",
                    lines: [
                        "Weak or absent cough, or unable to speak, cry or breathe? Call 911 in the U.S. or your local emergency number on speaker. Act now. If coughing strongly and breathing, encourage coughing and watch instead.",
                        "Infant under 1 year. Never use abdominal thrusts. Hold the infant face down on your forearm. Support the jaw with the head lower than the chest. Give 5 firm blows between shoulder blades with the heel of your hand.",
                        "If still choking, turn the infant face up, head still lower. Give 5 quick chest thrusts with the heel of one hand on the breastbone just below the nipple line.",
                        "Adult or child age 1 or older. Lean them forward. Give 5 firm blows between shoulder blades with the heel of your hand. If still choking, stand or kneel behind them. Place your fist just above their navel, thumb side in. Grasp it with your other hand and thrust inward and upward 5 times.",
                        "In late pregnancy or if you cannot reach around the abdomen, substitute chest thrusts. Pull straight back at the center of the breastbone.",
                        "Repeat the appropriate sets of 5 until clear or unresponsive. If unresponsive, start CPR with chest compressions on a firm surface. Before breaths remove only visible objects. Never sweep blindly. After choking clears monitor breathing and seek assessment."
                    ]
                ),
                .steps(
                    "medical-anaphylaxis",
                    "Severe Allergic Reaction",
                    lines: [
                        "Suspect anaphylaxis with sudden trouble breathing, a tight throat, tongue swelling or faintness after a possible allergy trigger. It can happen without hives.",
                        "Use their prescribed epinephrine immediately as directed and call 911 in the U.S. or your local emergency number, even if they improve. Without epinephrine, seek immediate evacuation, position as below and watch breathing continuously.",
                        "For an auto-injector such as EpiPen, follow the device instructions for the outer thigh. Antihistamines cannot replace epinephrine.",
                        "Have them lie flat. If breathing is hard, help them sit with legs extended. Turn them on their side if vomiting. Prevent standing or walking.",
                        "If symptoms persist or return, follow their action plan and product instructions for repeat treatment. Stay with them. Start CPR if unresponsive and not breathing normally."
                    ]
                ),
                .steps(
                    "medical-seizure",
                    "Seizures",
                    lines: [
                        "Time the seizure. Call 911 in the U.S. or your local emergency number for a first seizure, one lasting over 5 minutes, another soon after, injury, choking, breathing trouble or trouble waking.",
                        "Also call for a seizure in water, during pregnancy, in a baby under 6 months or with diabetes and loss of consciousness.",
                        "Clear nearby hazards. Cushion the head, gently turn them onto their side if possible and stay with them. Never restrain them or put anything in their mouth.",
                        "Once shaking stops, check breathing. If unresponsive and not breathing normally, start CPR. Wait until fully alert before offering food or water."
                    ]
                ),
                .steps(
                    "medical-overdose",
                    "Suspected Opioid Overdose",
                    lines: [
                        "Cannot wake them? Hearing gurgling sounds or noticing slow or stopped breathing? Call 911 in the U.S. or your local emergency number on speaker. Send someone for naloxone and an AED.",
                        "If unresponsive and not breathing normally, start CPR with breaths immediately. If you cannot give breaths, give continuous chest compressions. Use the AED as directed.",
                        "Give naloxone (Narcan) as directed if available. Follow the label for any repeat dose. Never delay CPR or the emergency call while getting or waiting for naloxone.",
                        "If breathing normally but still drowsy, roll them onto their side. Stay and watch their breathing until help takes over. Symptoms can return."
                    ]
                ),
                .steps(
                    "medical-drowning",
                    "Drowning",
                    lines: [
                        "Alert a lifeguard and call 911 in the U.S. or your local emergency number. Reach from safety with a pole or throw something that floats. Leave water rescue to trained rescuers.",
                        "Once out of the water, if unresponsive and not breathing normally, start CPR immediately. Breaths are especially important after drowning.",
                        "If trained, give 2 rescue breaths first. As a lone rescuer, repeat 30 chest compressions and 2 breaths. If you cannot give breaths, give continuous compressions.",
                        "Start CPR before using an AED. Once clear of water, dry the chest for the pads, follow prompts and resume CPR promptly.",
                        "Keep watching their breathing. Anyone who needed rescue breaths or CPR needs hospital evaluation even if they seem well."
                    ]
                ),
                .steps(
                    "medical-splint",
                    "Splinting a Suspected Break",
                    lines: [
                        "Get medical care for a suspected fracture. Call 911 in the U.S. or your local emergency number for an open wound, deformity, cold or numb limb, major trauma or if moving them is unsafe.",
                        "Control bleeding around any exposed bone and cover wounds. Support the limb where it lies with rolled clothing on either side. Keep the limb still as found. Never straighten it or push bone back in.",
                        "If trained and splinting is needed, pad the support. Include the joints above and below the break. Tie away from the injury.",
                        "Check fingers or toes for warmth, color and feeling before splinting and often afterward. Loosen splint ties if they restrict circulation."
                    ]
                ),
                .steps(
                    "medical-hypothermia",
                    "Rewarming Hypothermia",
                    lines: [
                        "After cold or wet exposure, confusion, clumsy hands, slurred speech, drowsiness or shivering that stops can mean hypothermia. Call 911 in the U.S. or your local emergency number immediately.",
                        "Handle gently. Shelter from wind, remove wet clothes and wrap in dry layers, covering the head and neck but keeping the face clear.",
                        "Warm the trunk gradually under dry blankets. Avoid rubbing, direct high heat or a hot bath.",
                        "Offer warm nonalcoholic drinks only if fully alert and able to swallow. If unresponsive and not breathing normally, start CPR and keep warming."
                    ]
                ),
                .steps(
                    "medical-heat-stroke",
                    "Cooling Heat Stroke",
                    lines: [
                        "Confusion, slurred speech, seizure or collapse in heat? Call 911 in the U.S. or your local emergency number immediately. Sweating does not rule out heat stroke.",
                        "Start cooling now. Move to shade or a cooler area, remove excess clothing and stay with them.",
                        "Immerse in cold water only if you can keep the head safely above water and monitor breathing. Otherwise soak the skin with cool water and fan continuously.",
                        "Give nothing to drink for suspected heat stroke. If unresponsive and not breathing normally, start CPR on a firm surface out of water.",
                        "For heat exhaustion with normal alertness, rest in a cool place, use wet cloths and sip water if able to swallow. Get urgent help for vomiting, worsening symptoms or failure to improve."
                    ]
                ),
                .danger(
                    "medical-poisoning",
                    "Poisoning",
                    lines: [
                        "For collapse, seizure, trouble breathing or inability to wake, call 911 in the U.S. or your local emergency number now. If unresponsive and not breathing normally, start CPR when safe.",
                        "For fumes, move to fresh air immediately without entering danger. For suspected carbon monoxide, get outside, call emergency services and stay out until cleared.",
                        "For skin exposure, protect yourself, remove contaminated clothing and brush off dry powder safely. Rinse exposed skin or eyes immediately with running water for 15 to 20 minutes. Remove contact lenses if possible.",
                        "Call U.S. Poison Control at 1-800-222-1222 or your local poison center right away. Have the container nearby. Do not wait for symptoms or induce vomiting. Ask for substance-specific advice before trying remedies."
                    ]
                ),
                .checklist(
                    "medical-continuity",
                    "Medication Continuity",
                    lines: [
                        "Write a paper log with medicine, strength, remaining doses and time last taken. Keep labels and packaging with you. Check the exact product’s storage and missed-dose instructions.",
                        "Carry a paper list of medicines, doses, schedules, allergies, pharmacy and prescriber contacts. Keep copies of labels dry.",
                        "Plan how to store each medicine during an outage. Insulin storage limits vary. Record the product's temperature limits and time outside refrigeration. Never use frozen insulin.",
                        "If storage limits were exceeded or a medicine was exposed to floodwater, contact a pharmacist or clinician promptly for advice and replacement. Ask before changing or stopping treatment."
                    ]
                ),
                .checklist(
                    "medical-kit",
                    "First Aid Kit Core",
                    lines: [
                        "Pack nonlatex gloves, gauze, absorbent dressings, bandages, tape, an emergency blanket and a breathing barrier.",
                        "Include tweezers, a thermometer, a flashlight, emergency contacts, a first aid guide and personal medicines recommended by your clinician.",
                        "Add a commercial tourniquet and bleeding-control gauze if trained. Check dates regularly and replace used or expired items."
                    ]
                )
            ]
        ),
        .init(
            id: "sanitation",
            title: "Sanitation, Hygiene, and Waste",
            shortTitle: "Sanitation",
            lede: "Keep clean supplies separate from waste. Follow local sewer and disposal instructions.",
            systemImage: "sparkles",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .checklist(
                    "sanitation-priorities",
                    "Keep germs away from hands, food and water",
                    lines: [
                        "Scrub hands with soap and clean water for 20 seconds. Wash after using the toilet, changing diapers, touching animals or cleaning up, and before food or wound care.",
                        "If soap and water are unavailable, use sanitizer with at least 60% alcohol. Wash as soon as possible, especially for visible dirt or chemical exposure.",
                        "Separate food, drinking water and bedding from waste. Use covered containers and keep insects and animals out.",
                        "Clean off dirt first, then disinfect as the product label directs."
                    ]
                ),
                .steps(
                    "sanitation-toilet",
                    "If toilets cannot flush",
                    lines: [
                        "If sewage backs up or the sewer may be damaged, stop flushing. Follow local sanitation instructions.",
                        "Use a portable toilet or a sturdy bucket with a secure lid. Line the bucket with a heavy-duty bag and cover waste with dry absorbent material after each use.",
                        "Before the bag gets heavy, tie it closed and place it in a second bag. Store securely in a lidded container away from food, water, children and animals.",
                        "Wash hands each time. Follow local waste collection rules. Never dump waste into drains or waterways."
                    ]
                ),
                .danger(
                    "sanitation-bleach",
                    "Bleach for cleaning surfaces",
                    lines: [
                        "Never mix bleach with ammonia, vinegar, toilet cleaner or any other cleaner. If fumes form, leave for fresh air and call for help.",
                        "Ventilate the area and use the protection, dilution and wet contact time on the label. Clean surfaces before disinfecting.",
                        "Label solutions and keep them away from children, pets and food. Never use surface-cleaning mixtures or containers for drinking water."
                    ]
                ),
                .danger(
                    "sanitation-flood",
                    "Floodwater and sewage",
                    lines: [
                        "Stay out of floodwater. Electricity, moving water, sewage, sharp debris and chemicals may be hidden. Keep children and pets away.",
                        "After contact, wash skin with soap and safe water. Clean wounds and cover with clean waterproof dressings.",
                        "Seek care promptly for punctures, contaminated wounds, spreading redness, swelling or fever. Ask whether you need a tetanus shot."
                    ]
                )
            ]
        ),
        .init(
            id: "food",
            title: "Food storage, cooking and outages",
            shortTitle: "Food",
            lede: "Start with meals you can use without refrigeration, cooking or extra water.",
            systemImage: "takeoutbag.and.cup.and.straw",
            accent: Color.arkLockedForeground,
            blocks: [
                .checklist(
                    "food-store",
                    "Meals you can use without power",
                    lines: [
                        "Start with three days of familiar, ready-to-eat food. Build toward two weeks at home if possible.",
                        "Choose shelf-stable foods such as canned beans, fish, fruit, nut or seed butter and crackers that meet household needs. Pack a manual can opener.",
                        "Dry beans, rice and pasta need safe water, fuel and cooking time. Budget for those separately.",
                        "Include allergy-safe options, prescribed diets, infant feeding supplies and food for pets."
                    ]
                ),
                .checklist(
                    "food-rotation",
                    "Storage and rotation",
                    lines: [
                        "Store food in a cool, dry, pest-resistant place. Rotate older stock first. Follow infant formula use-by dates.",
                        "Discard bulging, leaking, badly rusted or deeply dented cans without tasting. Never open a swollen container to check it.",
                        "Discard food, formula and non-waterproof packaging that touched floodwater. Only salvage undamaged sealed commercial cans or retort pouches under official cleaning instructions."
                    ]
                ),
                .danger(
                    "food-cooking",
                    "Cooking without power",
                    lines: [
                        "Start with foods that need no cooking. Keep grills and portable camp stoves outdoors away from buildings, openings and vents. Never use them inside a home, tent, garage or vehicle.",
                        "Keep raw meat separate from ready-to-eat food. Use safe water and a food thermometer. If you cannot cook safely, choose a shelf-stable alternative."
                    ]
                ),
                .warning(
                    "food-safety",
                    "Food during a power outage",
                    lines: [
                        "Keep doors shut. A refrigerator may stay cold for up to 4 hours. A full freezer may hold temperature for about 48 hours, a half-full one about 24. These are estimates.",
                        "Move refrigerated perishables to ice or a cooler at 40°F (4°C) or colder before they warm up. After 4 hours without power, discard refrigerated perishables unless kept safely cold.",
                        "Discard perishable food held above 40°F for 2 hours or more, or left out for 1 hour in heat above 90°F (32°C). Don’t taste food to check it.",
                        "Most frozen food with ice crystals or still at 40°F or below can be refrozen. Discard thawed ice cream. When in doubt, throw it out."
                    ]
                ),
                .warning(
                    "food-wild",
                    "When food runs low",
                    lines: [
                        "Set aside food for allergies, special diets and infants first. Count ready-to-eat portions separately from food needing water or heat. Use the oldest safe packages first. Seek a resupply route while you still have reserves.",
                        "Do not rely on a picture or app to decide if a wild plant or mushroom is edible. Cooking may not remove toxins.",
                        "Check fishing and harvest advisories after floods or spills. Don’t improvise canning, drying or smoking as a substitute for refrigeration."
                    ]
                )
            ]
        ),
        .init(
            id: "power",
            title: "Power, Light, and Communication",
            shortTitle: "Power",
            lede: "Plan for medical equipment and temperature control before the battery runs out.",
            systemImage: "bolt",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .checklist(
                    "power-priority",
                    "If essential equipment loses power",
                    lines: [
                        "Switch to the prescribed backup plan for life-support or medical devices. If someone is at risk, call emergency services immediately.",
                        "Check battery time and contact the device supplier or care team. Arrange transport to a powered location before backup runs out.",
                        "Ask a pharmacist about temperature-sensitive medicines. Keep medicines from freezing or touching ice unless specifically directed.",
                        "Keep smoke and carbon monoxide alarms working. Reserve power for communication, safe light and critical heating or cooling."
                    ]
                ),
                .checklist(
                    "power-lighting",
                    "Light during outages",
                    lines: [
                        "Use flashlights, headlamps or battery lanterns. Keep spare batteries with them.",
                        "Put lights by beds, exits and stairs and in the car and go-bag.",
                        "Avoid candles and open flames, especially around medical oxygen. If you suspect a gas leak, leave without operating switches or phones."
                    ]
                ),
                .danger(
                    "power-generator",
                    "Portable generator safety",
                    lines: [
                        "Run outdoors only, more than 20 feet from buildings, doors, windows and vents. Direct exhaust away from people and buildings. Never use a garage, carport, porch or shed.",
                        "Use working battery-backed carbon monoxide alarms on every level and near sleeping areas. If an alarm sounds or anyone feels dizzy, weak or sick, get outside and call emergency services.",
                        "Keep equipment dry. Use correctly rated outdoor cords. Never connect a generator to a wall outlet. Home wiring needs an electrician-installed transfer system.",
                        "Shut down and let it cool before refueling. Store fuel in approved containers outside living areas, away from ignition sources."
                    ]
                ),
                .steps(
                    "power-triage",
                    "Make limited power last",
                    lines: [
                        "Protect essential medical equipment first. Leave for a powered location before backup runs out. Call for emergency help if failure puts anyone at risk.",
                        "Write down running watts, startup watts and hours needed. Check the supply’s output rating and usable battery capacity separately.",
                        "Stagger nonessential loads only. Reserve a charged battery for emergency contact.",
                        "Use portable generators outdoors only, more than 20 feet from buildings and openings, exhaust pointing away. Never backfeed through a wall outlet."
                    ]
                )
            ]
        ),
        .init(
            id: "communications",
            title: "Alerts, Communication, and Information",
            shortTitle: "Comms",
            lede: "Use more than one source of current local instructions and keep a paper contact list.",
            systemImage: "radio",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .checklist(
                    "comms-alerts",
                    "Get current alerts",
                    lines: [
                        "Enable Wireless Emergency Alerts on a compatible phone. Register for local warnings and check your evacuation zone.",
                        "Keep a battery-powered NOAA Weather Radio tuned to a local station. Keep AM/FM radio and spare batteries as backups.",
                        "Saved weather shows what was known when it was saved. No alert on screen does not mean conditions are safe.",
                        "Check the issue time, affected area and official instructions. Confirm an all-clear before returning."
                    ]
                ),
                .checklist(
                    "comms-plan",
                    "If calls won’t go through",
                    lines: [
                        "For immediate danger, call the local emergency number first. In the U.S., text 911 only if you cannot call and local service supports it. If it fails, try another way to reach help.",
                        "For family updates, text one out-of-area contact. Include your location, who is safe, what you need and when you’ll check in again.",
                        "Pick meeting spots near home and outside the neighborhood. Give caregivers, schools and family paper copies of key numbers and the plan."
                    ]
                ),
                .plain(
                    "comms-noaa",
                    "NOAA Weather Radio in the U.S.",
                    lines: [
                        "Use a weather-band receiver. Ordinary AM/FM radios generally cannot tune these channels.",
                        "Scan 162.400, 162.425, 162.450, 162.475, 162.500, 162.525 and 162.550 MHz. Choose a clear local station covering your area.",
                        "Program your county’s SAME alert code on compatible receivers. Test reception where you’ll use it. Keep fresh batteries and a backup alert source."
                    ]
                ),
                .checklist(
                    "comms-rumors",
                    "Verify before sharing",
                    lines: [
                        "Check the issuing agency, exact location, issue time, expiration and any newer instructions. An old warning may still circulate.",
                        "Use current local authorities for evacuation routes, water safety, shelter locations and all-clear notices.",
                        "Share verified updates with the time and source. Separate what you saw from what you heard. Avoid forwarding unverified screenshots."
                    ]
                )
            ]
        ),
        .init(
            id: "navigation",
            title: "Navigation and Signaling",
            shortTitle: "Nav",
            lede: "Share your route before leaving. Plan how to get help without phone coverage.",
            systemImage: "location.north",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .steps(
                    "nav-stop",
                    "Lost or separated",
                    lines: [
                        "Stop before you get farther off route. Move only as needed to get clear of immediate danger.",
                        "Check your map and last known location. If lost, stay put where rescuers can find you. Avoid shortcuts, stream beds and steep slopes.",
                        "Call emergency services if you need rescue. Give coordinates with their format, trail name, landmarks, number of people, injuries and clothing colors.",
                        "Insulate yourself from the ground. Hang bright fabric nearby. Whistle three times, pause and listen. Conserve battery. Tell rescuers if danger forces you to move."
                    ]
                ),
                .checklist(
                    "nav-carry",
                    "Before you head out",
                    lines: [
                        "Leave a route, vehicle location, return time and instructions for when to call for help with a trusted person.",
                        "Pack a paper map, compass, pencil, whistle, headlamp, spare batteries, bright cloth and power bank. Carry water, layers and emergency shelter.",
                        "Download the right map detail and try it offline. A map alone cannot tell you a route is passable or call for rescue."
                    ]
                ),
                .plain(
                    "nav-direction",
                    "Check your position",
                    lines: [
                        "Match several landmarks to the map. Confirm the scale and whether your coordinates use decimal degrees or another format.",
                        "Use a compass you have practiced with. Account for local magnetic declination. Move away from large metal objects that may distort the reading.",
                        "Sun, shadows and stars can mislead. If unsure, stay in a safe place and signal instead of guessing a direction."
                    ]
                ),
                .checklist(
                    "nav-signals",
                    "Signal for help",
                    lines: [
                        "Spread a bright jacket against contrasting ground in a safe opening. Call or activate a rescue beacon if available. A phone map pin alone does not send your location.",
                        "Use short groups of three whistle blasts or light flashes. Pause and listen for a reply. A distress signal may go unrecognized.",
                        "To signal SOS, use three short, three long and three short flashes.",
                        "Avoid lighting signal fires. Keep a signal visible by weighting the edges of the fabric with stones."
                    ]
                )
            ]
        ),
        .init(
            id: "hazards",
            title: "Regional Hazard Profiles",
            shortTitle: "Hazards",
            lede: "Know your local top hazards, alert systems, evacuation zones, and shelter locations. One generic kit is not enough.",
            systemImage: "exclamationmark.triangle",
            accent: Color.arkLockedForeground,
            blocks: [
                .plain(
                    "hazards-watch-warning",
                    "U.S. weather alerts",
                    lines: [
                        "Watch — hazardous conditions are possible. Prepare to act and monitor official updates.",
                        "Warning — a dangerous event is happening, imminent or expected. Follow the protective action for your location and the time given.",
                        "Advisory — conditions could cause harm or serious inconvenience. Read the precautions and adjust plans.",
                        "Check the area and effective times. A saved alert may have been changed or canceled. A missing alert is no assurance of safety."
                    ]
                ),
                .checklist(
                    "hazards-actions",
                    "Protective actions by hazard",
                    lines: [
                        "Flood or storm surge — move to high ground early. Never walk or drive through floodwater. Avoid basements.",
                        "Tsunami — after strong or long coastal shaking, a sudden sea change or a loud ocean roar, head inland or uphill as soon as it is safe to move. Don’t wait for an alert or return after the first wave.",
                        "Tornado — get into a storm shelter or sturdy building. Use a small interior room on the lowest safe floor, away from windows. Protect your head and neck.",
                        "Hurricane — know your evacuation zone. Leave as directed before routes flood. Stay inside away from windows if told to shelter.",
                        "Lightning — at thunder, enter a substantial building or enclosed hardtop vehicle. Wait at least 30 minutes after the last thunder before returning outside.",
                        "Earthquake indoors — drop, cover and hold on. Expect aftershocks. Outside, stay clear of buildings and wires.",
                        "Wildfire — leave before routes close. For smoke, seek clean indoor air with cooling. Never let preparations delay evacuation.",
                        "Winter storm — avoid travel. Keep vents clear and use safe heat. Never run a generator indoors or in a garage.",
                        "Extreme heat — move to air conditioning and check on vulnerable people. Confusion or collapse requires emergency help and rapid cooling."
                    ]
                ),
                .warning(
                    "hazards-radiation",
                    "Radiation emergency",
                    lines: [
                        "Get inside the nearest safe building, preferably brick or concrete. Move to a basement or the center away from windows and exterior walls.",
                        "If exposed outside, carefully remove outer clothing without shaking it. Seal it in a bag away from others. Wash gently with soap and water and put on clean clothes.",
                        "Stay inside and monitor official updates. Be prepared to shelter for at least 24 hours unless directed otherwise or the building is unsafe. Take potassium iodide only on public health or medical advice."
                    ]
                ),
                .checklist(
                    "hazards-homework",
                    "Plan for hazards at home and work",
                    lines: [
                        "Find local warning channels, evacuation zones and accessible shelters. Identify a safe place at work, school and home for each likely hazard.",
                        "Walk through two safe exits. Keep printed routes and emergency numbers with your kit.",
                        "Learn utility procedures from your providers. If you suspect a gas leak, leave without touching switches and call from safety. Have a professional restore service."
                    ]
                )
            ]
        ),
        .init(
            id: "vehicle",
            title: "Vehicle Preparedness",
            shortTitle: "Vehicle",
            lede: "A vehicle can be transport, shelter, charging source, and supply cache. It can also become a trap in flood, fire, tornado, or winter conditions.",
            systemImage: "car",
            accent: Color.arkLockedForeground,
            blocks: [
                .checklist(
                    "vehicle-kit",
                    "Pack for a roadside delay",
                    lines: [
                        "Keep a light, reflective warning gear, first aid, charger, power bank, paper maps, drinking water, snacks and blankets.",
                        "Carry a pressure gauge, spare tire or repair kit and the tools you know how to use. Call for help if traffic makes a repair unsafe.",
                        "Add warm layers, gloves, an ice scraper, a shovel and traction material in winter. Check supplies after extremes of heat or cold."
                    ]
                ),
                .checklist(
                    "vehicle-load",
                    "If you must leave now",
                    lines: [
                        "Leave promptly when ordered. Bring people, service animals and pets. Help anyone who needs accessible transport.",
                        "Take critical medication, medical and mobility equipment, communication aids and backup power if within reach.",
                        "Take go-bags, water, food, phone, chargers, cash, keys, maps and IDs if safe. Never delay departure for property."
                    ]
                ),
                .warning(
                    "vehicle-hazards",
                    "Vehicle hazards",
                    lines: [
                        "Flood — turn around at water or barricades. If trapped in fast-moving water, stay in the vehicle. If water rises inside, get onto the roof and signal for help. Call emergency services.",
                        "Tornado — seek a sturdy building before the storm arrives. Avoid overpasses. If caught in the car with no safer shelter, buckle in, get below window level and shield your head.",
                        "Wildfire — leave early along open official routes. Don’t drive into smoke, fire or a closed road.",
                        "Stranded in snow — stay with the vehicle unless unsafe. Signal for help. Before running the engine, clear snow from the exhaust and crack a window. Keep the exhaust clear, run briefly for heat and stay awake. Never run it in an enclosed space.",
                        "Heat — never leave children, pets or anyone needing assistance in a parked car, even briefly."
                    ]
                )
            ]
        ),
        .init(
            id: "special-care",
            title: "Special Populations Care",
            shortTitle: "Care",
            lede: "Plan with each person. Work out what they need to eat, communicate, move and continue care if services stop.",
            systemImage: "person.2",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .checklist(
                    "care-sheet",
                    "Care Sheet for Each Person",
                    lines: [
                        "Keep a dated paper copy in a waterproof pouch. Share it with trusted helpers.",
                        "List emergency contacts, care providers, pharmacy, insurance, health conditions and allergies.",
                        "Record each medicine, dose and schedule, plus the prescriber's instructions for missed doses.",
                        "Include equipment, power and refrigeration needs. Write down backup arrangements for dialysis, oxygen and other essential care.",
                        "Agree on accessible transport, a meeting place, communication support and a plan for service animals and pets."
                    ]
                ),
                .checklist(
                    "care-module",
                    "Medical supplies for evacuation",
                    lines: [
                        "Pack for a quick departure. Plan for at least a week of supplies where possible. Ask your pharmacist about refills.",
                        "Include medicines, a printed care sheet, copies of labels and equipment instructions.",
                        "Pack chargers, spare batteries, hearing aids, glasses, mobility supplies and communication cards as needed.",
                        "Bring appropriate food, water, feeding supplies, infant formula if used, and supplies for service animals and pets.",
                        "Practice the plan with your support network. Check batteries and replace expired supplies."
                    ]
                ),
                .danger(
                    "care-pregnancy",
                    "Pregnancy, childbirth and the year after birth",
                    lines: [
                        "Call 911 in the U.S. or your local emergency number for heavy bleeding, fainting, seizure, chest pain, trouble breathing or if birth seems imminent with a strong urge to push. Use speakerphone and follow the dispatcher.",
                        "If you can’t connect, send someone for emergency help. Check the newborn’s breathing immediately. If breathing is absent or abnormal, get emergency help for the baby at once. Tell the dispatcher or rescuer. Do not wait for a cry.",
                        "For a newborn breathing normally, dry gently and keep warm with a clean, dry towel. Keep the face uncovered and watch breathing. Never shake or hold a baby upside down. Both parent and baby need urgent assessment after an unexpected delivery.",
                        "During pregnancy, seek care immediately for bleeding, leaking fluid or a baby moving less than usual. Contact your maternity team now, even at night.",
                        "During pregnancy and for a year afterward, get medical help immediately for a severe or persistent headache, vision changes, fever of 100.4°F (38°C) or more, severe belly pain, one-sided leg swelling or thoughts of harming yourself or the baby.",
                        "Tell responders if you are pregnant or gave birth in the past year. If you cannot reach your care team, seek emergency care."
                    ]
                ),
                .checklist(
                    "care-infant-feeding",
                    "Infant Feeding in Emergencies",
                    lines: [
                        "Continue breastfeeding if possible. For formula-fed babies, use ready-to-feed formula when possible. Never add water to ready-to-feed formula.",
                        "Wash hands. Use clean, sanitized feeding items. Ask a health worker for help if safe water or clean feeding supplies are unavailable.",
                        "Powdered formula is not sterile. Use safe water. If chemicals may be in tap water, boiling cannot fix it. Use safe bottled water or ready-to-feed formula.",
                        "If using powder for a baby under 2 months, born prematurely or with weakened immunity, boil safe water, including bottled water, and wait about 5 minutes. Mix while the water is still very hot.",
                        "For every powdered feed, measure water first and then add powder exactly as the label directs. Never dilute or make homemade formula. Cool hot formula before feeding. A few drops on your wrist should feel warm or cool, never hot.",
                        "At room temperature, finish within 2 hours of mixing and within 1 hour of starting the feed, whichever comes first. Discard leftovers after feeding."
                    ]
                ),
                .checklist(
                    "care-power",
                    "Powered Medical Equipment Plan",
                    lines: [
                        "If a power loss threatens life-sustaining care, call 911 in the U.S. or your local emergency number immediately. Do not wait for batteries to run out.",
                        "Ask the supplier which backups are safe. Record the device model, power needs, battery life, backup steps and supplier phone number.",
                        "Keep batteries charged. Practice switching to backup power with caregivers. Store paper instructions with the device.",
                        "Choose a powered destination and arrange accessible transport early. Tell your utility and fire department about your equipment. Plan for an extended outage."
                    ]
                )
            ]
        ),
        .init(
            id: "security",
            title: "Security and Situational Awareness",
            shortTitle: "Security",
            lede: "Keep exits clear, look out for neighbors and avoid confrontation.",
            systemImage: "shield",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .checklist(
                    "security-awareness",
                    "Recognize immediate danger",
                    lines: [
                        "Notice exits and safe places, especially in unfamiliar buildings or crowds. Stay with children and anyone who needs assistance.",
                        "Respond to observable hazards or threats. Avoid approaching a confrontation to investigate.",
                        "If threatened, create distance, find safety and contact emergency services when safe."
                    ]
                ),
                .checklist(
                    "security-home",
                    "Keep exits usable",
                    lines: [
                        "Check locks, outside lighting and the view from the door. Keep escape routes clear, including windows used as exits.",
                        "Make sure everyone can unlock doors and exit without searching for a key. Practice in the dark with a flashlight.",
                        "Keep electrical cords away from walkways and out of closing doors or windows. Never block an exit to secure supplies."
                    ]
                ),
                .plain(
                    "security-community",
                    "Check on neighbors",
                    lines: [
                        "Ask who wants a check-in and what help they need. Agree on a time and a backup contact.",
                        "Share verified local updates, transport options and useful skills. Protect private medical and location details.",
                        "If a neighbor may be in immediate danger, call emergency services. Don’t enter an unsafe building."
                    ]
                ),
                .plain(
                    "security-deescalate",
                    "Reduce conflict",
                    lines: [
                        "Keep your voice calm and leave room to move away. Avoid arguments about scarce supplies.",
                        "Use distance and barriers. Leave if threatened. Do not confront or pursue anyone.",
                        "Call for help from safety. Describe what happened and where. Record damage only when safe."
                    ]
                )
            ]
        ),
        .init(
            id: "psychology",
            title: "Mindset and Survival Psychology",
            shortTitle: "Mindset",
            lede: "Stress can make it hard to focus. Get safe first, then work through one task at a time.",
            systemImage: "brain.head.profile",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .steps(
                    "mindset-stop",
                    "Choose the next safe action",
                    lines: [
                        "Get out of immediate danger and call for help first. Do not pause in a hazardous place.",
                        "Once safe, identify the most urgent need. Check who is with you and what resources are available.",
                        "Pick one manageable action and agree on when to reassess."
                    ]
                ),
                .plain(
                    "mindset-box",
                    "Settle after a scare",
                    lines: [
                        "Sit somewhere safe. Feel your feet on the ground and name a few things you can see and hear.",
                        "Breathe gently at a comfortable pace. Avoid forced deep breaths or breath-holding. Stop if dizzy.",
                        "Don’t assume shortness of breath, chest pressure, confusion or fainting is anxiety. Seek emergency help."
                    ]
                ),
                .plain(
                    "mindset-traps",
                    "When plans change",
                    lines: [
                        "If conditions worsen, reassess the route and destination. Don’t push past a closure or warning because you are close.",
                        "Ask for help before exhaustion affects decisions. Take turns resting and caring for others.",
                        "Stay connected with someone you trust. Seek professional support if distress persists or disrupts daily life. For immediate danger call emergency services."
                    ]
                ),
                .checklist(
                    "mindset-team",
                    "Keep the group together",
                    lines: [
                        "Choose a coordinator and a backup. Give each person one clear task and check that they understood it.",
                        "Write down who is present, urgent needs, remaining supplies and the next update time. Include pets and medical equipment.",
                        "Schedule breaks and check-ins. Avoid sending anyone into dangerous conditions."
                    ]
                )
            ]
        ),
        .init(
            id: "planning",
            title: "Planning and Practice",
            shortTitle: "Plan",
            lede: "Supplies only help when people know where they are, how to use them, and when to leave.",
            systemImage: "square.and.pencil",
            accent: Color.arkLockedForeground,
            blocks: [
                .checklist(
                    "planning-household",
                    "Family emergency plan",
                    lines: [
                        "Choose an out-of-area contact. Write down family, school, caregiver, pharmacy, utility and vet numbers. Give everyone a paper copy.",
                        "Pick a meeting spot just outside the home and another outside the neighborhood. Practice reaching them.",
                        "Assign roles for children, pets, medication, mobility equipment, chargers and go-bags. Arrange backup transport.",
                        "Identify two ways out and an accessible destination. Confirm where pets are accepted. Keep maps offline and on paper."
                    ]
                ),
                .checklist(
                    "planning-kits",
                    "Build a kit you can use",
                    lines: [
                        "Go-bag — pack essentials you can carry. Start with water, ready-to-eat food, medication, ID, radio, light, chargers and first aid.",
                        "Home — start with at least three days of supplies and build toward two weeks. Plan for food, water, sanitation, safe temperatures and backup power.",
                        "Vehicle — pack for breakdowns, weather and delays. Secure loose items.",
                        "Bedside — keep shoes, glasses, a light, whistle and needed mobility aids within reach."
                    ]
                ),
                .warning(
                    "planning-triggers",
                    "When to leave",
                    lines: [
                        "Follow evacuation orders promptly. If fire, smoke or a gas leak threatens the building, leave immediately and call from safety.",
                        "Act before routes flood or close. Never cross a flooded road or enter smoke to reach your planned destination.",
                        "Arrange a move before indoor temperatures are dangerous or medical power or medication runs out.",
                        "Some hazards require sheltering in place. Follow the instruction for your specific location. If trapped or unable to evacuate, call for help and give your exact location."
                    ]
                ),
                .checklist(
                    "planning-maintenance",
                    "Keep the plan current",
                    lines: [
                        "Monthly — test smoke and carbon monoxide alarms and check lights, radio, chargers and supplies. Follow device replacement instructions.",
                        "Every 6 months — replace home-filled water, update contacts and medicine lists, practice exits and swap seasonal clothing.",
                        "Before hazard season — check insurance, vehicle, extinguishers, backup power and evacuation routes. Service equipment as directed.",
                        "After each use or change in household needs — restock, update the plan and tell everyone."
                    ]
                )
            ]
        ),
        .init(
            id: "recovery",
            title: "Post-Disaster Recovery",
            shortTitle: "Recovery",
            lede: "After immediate danger, hazards change: unstable structures, gas leaks, floodwater, mold, paperwork, scams, and exhaustion.",
            systemImage: "arrow.triangle.2.circlepath",
            accent: Color.arkLockedForeground,
            blocks: [
                .danger(
                    "recovery-return",
                    "Before returning home",
                    lines: [
                        "Wait for official clearance. Avoid downed lines, floodwater, unstable buildings, damaged trees and gas leaks.",
                        "If you smell gas or hear hissing, leave immediately without using switches, phones or flames inside. Call emergency services and the utility from safety.",
                        "Never step into standing water near electrical equipment. Leave damaged utilities to qualified professionals."
                    ]
                ),
                .steps(
                    "recovery-first-hour",
                    "First inspection",
                    lines: [
                        "Check the exterior from a safe distance. Stay out if the structure may be unstable or there is standing water near electricity. Get a professional assessment.",
                        "If safe to enter, use a flashlight. If anyone develops a headache, dizziness, nausea or breathing trouble, get outside and call emergency services.",
                        "Keep children and pets away from cleanup. Wear sturdy boots, gloves and eye protection. For mold, use a well-fitting N95 or better. It won’t protect against gas or carbon monoxide.",
                        "People with asthma, lung disease or weakened immunity should avoid mold cleanup. Get expert help for hazardous debris."
                    ]
                ),
                .steps(
                    "recovery-document",
                    "Document damage safely",
                    lines: [
                        "Photograph damage from a safe place before cleanup. Never enter an unsafe area for a picture.",
                        "List losses and save receipts for temporary housing, food, repairs, supplies and cleanup.",
                        "Notify your insurer. Ask what evidence to keep before discarding damaged property. Follow public health instructions for unsafe food and waste.",
                        "Record claim numbers, dates, names and commitments together."
                    ]
                ),
                .warning(
                    "recovery-scams",
                    "Avoid recovery scams",
                    lines: [
                        "Verify unexpected callers through an independently obtained agency number. Don’t give them financial details or verification codes.",
                        "FEMA does not charge you to apply for assistance. Be wary of offers to speed up a claim for a fee.",
                        "Check licenses, insurance and references. Get written estimates. Avoid blank contracts, pressure and demands for full payment up front."
                    ]
                )
            ]
        ),
        .init(
            id: "sources",
            title: "Sources and Further Reading",
            shortTitle: "Sources",
            lede: "This offline summary cannot cover every situation. Local responders and current official instructions take priority.",
            systemImage: "books.vertical",
            accent: Color.arkInteractiveForeground,
            blocks: [
                .plain(
                    "sources-agencies",
                    "Sources by topic",
                    lines: [
                        "First aid — 2025 American Heart Association CPR guidance, American Red Cross first aid and U.S. Poison Control.",
                        "Water — CDC emergency water storage, treatment and advisories. The bleach calculator uses the U.S. EPA emergency drinking water table for the specified products.",
                        "Food — CDC and FoodSafety.gov power outage guidance. Check individual foods if time or temperature is uncertain.",
                        "Weather — National Weather Service hazard guidance and NOAA Weather Radio. Use current local alerts for live decisions.",
                        "Home and outdoors — CDC disaster safety, U.S. Fire Administration, Consumer Product Safety Commission and National Park Service.",
                        "Planning — American Red Cross household emergency plans and local emergency management."
                    ]
                ),
                .plain(
                    "sources-printed",
                    "Keep current information on paper",
                    lines: [
                        "Print your household plan, local evacuation and shelter instructions, medication list, medical device instructions and local emergency numbers.",
                        "Use current first aid and CPR references that match your training. Older manuals may contain outdated techniques or advice intended for specialists.",
                        "Write the update date on each copy. Replace it when instructions change."
                    ]
                ),
                .checklist(
                    "sources-training",
                    "Practice before an emergency",
                    lines: [
                        "Take hands-on first aid, CPR and AED training for adults, children and infants. Practice choking response and bleeding control with an instructor.",
                        "Ask local emergency management about Community Emergency Response Team (CERT) training.",
                        "Practice with your own radio, maps, backup power and evacuation kit under safe conditions."
                    ]
                )
            ]
        )
    ]
}
#endif
