// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

/// Diagrams are schematics. Keep instructions as selectable, scalable text
/// outside the canvas so no decision depends on color or tiny labels.
enum ArkFieldDiagram: String, CaseIterable, Identifiable {
    case generator, refrigeration, water, tornado, flood, supplies
    case kit, drill, notch, nest, shelter, bearing, flow
    var id: String { rawValue }

    static func forPage(_ id: String) -> Self? {
        switch id {
        case "situation-generator", "power-generator", "situation-outage": .generator
        case "situation-food", "food-safety": .refrigeration
        case "situation-tap", "water-store", "water-storage": .water
        case "situation-tornado": .tornado
        case "situation-flash", "situation-road-flood": .flood
        case "situation-pack", "planning-kits": .supplies
        default: nil
        }
    }

    var title: String {
        switch self {
        case .kit: "Shape the four parts"
        case .drill: "One turn around the spindle"
        case .notch: "Top view • give dust a path"
        case .nest: "From coal to flame"
        case .shelter: "Low shelter • end view"
        case .bearing: "Plan view • map bearing"
        case .flow: "Keep raw water separate"
        case .generator: "Generator placement"
        case .refrigeration: "With the doors closed"
        case .water: "One day of stored water"
        case .tornado: "Tornado shelter at home"
        case .flood: "Flash flooding"
        case .supplies: "Shared go-bag essentials"
        }
    }

    var caption: String {
        switch self {
        case .kit: "The narrow point fits the hand block. The broad bottom rubs the flat board. The cord spans a gently curved stick."
        case .drill: "Pin the board. Hold the block down, keeping the spindle upright. Move the bow level, back and forth. The cord makes one turn around the shaft."
        case .notch: "After burn-in, cut a V through the board from the edge to the seat center. Remove about one-eighth of the circle. Slide a thin dry chip underneath to catch the hot dust."
        case .nest: "Touch the coal to the fine center of a loose tinder nest. Feed the flame with tiny dry twigs before adding thicker sticks. Keep air gaps."
        case .shelter: "Drape a cover over a low ridge line. Secure both edges outside the bed so rain sheds away. Leave air space and insulate between you and the ground."
        case .bearing: "Line up the baseplate edge from A to B with the travel arrow toward B. Dial north points to true map north. This is the map step, before using the needle."
        case .flow: "Strain sediment, then treat for germs. Use a separate clean covered container. Never let untreated water drip into it. This cannot remove chemical contamination."
        case .generator:
            "Outside only. Keep more than 20 feet from buildings, doors, windows and vents. Point exhaust away from people and buildings. Never use a garage, porch, shed or carport."
        case .refrigeration:
            "Starting at 40°F or colder, a closed fridge may stay cold up to 4 hours. A closed freezer starting at 0°F or colder may hold temperature about 24 hours half full, 48 hours full. Estimates only. Check each food."
        case .water:
            "One US gallon equals four US quarts. Store at least one gallon per person per day for 3 days. Estimate an extra gallon per pet per day. Adjust for heat, pet size and individual needs."
        case .tornado:
            "In a sturdy building, use a storm shelter or a small windowless interior room on the lowest safe level. Protect your head and neck. Avoid a basement at risk of flooding."
        case .flood:
            "Move to higher ground by a dry route. Never enter floodwater on foot or in a vehicle. Stay away from low crossings and basements."
        case .supplies:
            "Pack water, a flashlight and a battery or hand-crank radio. Include spare batteries. Use the full checklist for food, medicines and personal needs. Leave when ordered, even if the bag is unfinished."
        }
    }

    var sources: [ArkFieldSource] {
        switch self {
        case .kit: [.bow, .drill]
        case .drill: [.bow, .scoutFire]
        case .notch: [.drill, .notch]
        case .nest: [.bow, .campfire]
        case .shelter: [.shelter, .scoutFire]
        case .bearing: [.compass]
        case .flow: [.safeWater, .parkWater]
        case .generator: [.generator, .carbon]
        case .refrigeration: [.foodChart, .food]
        case .water: [.minimum, .water]
        case .tornado: [.tornado, .storms]
        case .flood: [.highWater, .roadFlood]
        case .supplies: [.kit, .supplies]
        }
    }
}

struct ArkDiagramPanel: View {
    let diagram: ArkFieldDiagram

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(diagram.title).font(.headline)
            Canvas { context, size in
                context.scaleBy(x: size.width / 320, y: size.height / 128)
                let art = FieldArtwork(context: context)
                switch diagram {
                case .kit: art.kit()
                case .drill: art.drill()
                case .notch: art.notch()
                case .nest: art.nest()
                case .shelter: art.shelter()
                case .bearing: art.bearing()
                case .flow: art.flow()
                case .generator: art.generator()
                case .refrigeration: art.refrigeration()
                case .water: art.water()
                case .tornado: art.tornado()
                case .flood: art.flood()
                case .supplies: art.supplies()
                }
            }
            .aspectRatio(2.5, contentMode: .fit)
            .frame(maxWidth: 480)
            .background(Color.arkHorizon)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            Text(diagram.caption).font(.body).fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .foregroundStyle(Color.arkTextPrimary)
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("arkfile_diagram_\(diagram.rawValue)")
    }
}

private struct FieldArtwork {
    var context: GraphicsContext
    let ink = Color.arkHorizon
    let paper = Color.arkFoam
    let amber = Color.arkSunset
    let clay = Color(red: 0.83, green: 0.36, blue: 0.16)
    let pine = Color(red: 0.21, green: 0.43, blue: 0.38)
    let mint = Color(red: 0.53, green: 0.76, blue: 0.62)
    let blue = Color(red: 0.60, green: 0.85, blue: 0.90)

    private func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, _ radius: CGFloat = 0) {
        context.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius),
                     with: .color(color))
    }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
        context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    private func shape(_ color: Color, _ points: (CGFloat, CGFloat)...) {
        let path = Path { path in
            path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            path.closeSubpath()
        }
        context.fill(path, with: .color(color))
    }

    private func stroke(_ color: Color, _ width: CGFloat, _ points: (CGFloat, CGFloat)...) {
        let path = Path { $0.addLines(points.map { CGPoint(x: $0.0, y: $0.1) }) }
        context.stroke(path, with: .color(color),
                       style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ color: Color, _ size: CGFloat = 15) {
        context.draw(Text(verbatim: text).font(.system(size: size, weight: .bold, design: .rounded))
                        .foregroundColor(color), at: CGPoint(x: x, y: y))
    }

    func kit() {
        label("Block", 47, 20, paper)
        box(17, 40, 60, 26, amber, 9)
        circle(47, 68, 9, ink)
        shape(mint, (108, 23), (116, 39), (116, 89), (100, 89), (100, 39))
        label("Spindle", 101, 108, mint)
        stroke(amber, 6, (152, 49), (187, 24), (247, 18), (290, 49))
        stroke(paper, 2, (152, 49), (290, 49))
        label("Bow", 220, 63, paper)
        box(150, 79, 148, 15, amber, 3)
        circle(180, 78, 6, ink)
        label("Board", 224, 110, paper)
    }

    func drill() {
        box(50, 101, 220, 14, amber, 3)
        box(136, 7, 48, 21, mint, 8)
        shape(amber, (160, 20), (168, 33), (168, 103), (152, 103), (152, 33))
        stroke(paper, 3, (42, 70), (165, 68), (169, 64), (169, 61), (151, 66), (151, 75), (155, 77), (278, 70))
        stroke(amber, 5, (42, 70), (95, 46), (142, 41))
        stroke(amber, 5, (178, 41), (221, 46), (278, 70))
        stroke(blue, 2, (72, 86), (129, 86))
        stroke(blue, 2, (82, 80), (72, 86), (82, 92))
        stroke(blue, 2, (119, 80), (129, 86), (119, 92))
        label("Press", 232, 16, paper)
        stroke(paper, 2, (201, 16), (188, 16))
        label("One wrap", 231, 88, paper)
        stroke(paper, 2, (171, 76), (183, 88), (193, 88))
        stroke(mint, 3, (50, 81), (59, 100))
        stroke(mint, 3, (48, 95), (59, 100), (61, 89))
        label("Pin", 26, 85, mint)
    }

    func notch() {
        box(38, 70, 92, 50, mint, 5)
        box(12, 10, 186, 85, amber, 5)
        circle(84, 48, 24, clay)
        circle(84, 48, 19, ink)
        shape(mint, (84, 48), (64, 96), (104, 96))
        stroke(ink, 2, (64, 95), (84, 48), (104, 95))
        for (x,y) in [(82,83),(77,91),(87,89),(86,97),(78,99)] {
            circle(CGFloat(x), CGFloat(y), 3, clay)
        }
        stroke(ink, 2, (107, 38), (128, 26), (197, 26))
        label("Socket", 242, 26, paper)
        stroke(ink, 2, (97, 76), (135, 62), (197, 62))
        label("V cut", 235, 62, paper)
        stroke(mint, 2, (121, 109), (204, 109))
        label("Catch chip", 254, 108, mint)
    }

    func nest() {
        for i in 0..<7 {
            let x = CGFloat(i * 6)
            stroke(amber, 3, (13 + x, 44), (35 + x, 80), (56 + x, 51))
            stroke(clay, 2, (12 + x, 61), (53 + x, 75))
        }
        circle(53, 57, 9, clay)
        circle(53, 57, 5, paper)
        for x: CGFloat in [104, 212] {
            stroke(blue, 2, (x-6, 53), (x+6, 61), (x-6, 69))
        }
        for i in 0..<5 {
            let x = CGFloat(i * 9)
            stroke(mint, 3, (128 + x, 77), (151 + x, 35))
            stroke(amber, 2, (133 + x, 34), (151 + x, 79))
        }
        stroke(clay, 10, (238, 78), (274, 28))
        stroke(amber, 9, (263, 81), (286, 41))
        stroke(mint, 8, (261, 36), (300, 80))
        label("Tinder", 53, 104, paper)
        label("Twigs", 160, 104, paper)
        label("Sticks", 267, 104, paper)
    }

    func shelter() {
        box(0, 101, 320, 27, pine)
        shape(pine, (33, 99), (160, 12), (287, 99))
        shape(ink, (49, 99), (160, 22), (271, 99))
        stroke(mint, 5, (29, 99), (160, 10), (291, 99))
        circle(160, 11, 6, paper)
        box(78, 85, 164, 15, amber, 5)
        for x: CGFloat in [45, 60, 257, 272] {
            stroke(blue, 2, (x, 14), (x-6, 33))
        }
        stroke(blue, 3, (89, 46), (30, 86), (33, 73))
        stroke(blue, 3, (30, 86), (43, 86))
        stroke(blue, 3, (231, 46), (290, 86), (287, 73))
        stroke(blue, 3, (290, 86), (277, 86))
        label("Air gap", 160, 65, paper)
        label("Dry insulation", 160, 92, ink, 13)
    }

    func bearing() {
        box(20, 8, 180, 112, pine, 5)
        for x: CGFloat in [42, 84, 126, 168] {
            stroke(mint, 1, (x, 12), (x, 116))
        }
        shape(paper, (36, 85), (151, 13), (176, 53), (61, 125))
        circle(99, 73, 23, ink)
        stroke(amber, 2, (99, 86), (99, 62), (93, 68))
        stroke(amber, 2, (99, 62), (105, 68))
        stroke(ink, 3, (126, 59), (149, 45), (140, 44))
        stroke(ink, 3, (149, 45), (146, 54))
        circle(42, 81, 5, clay)
        circle(139, 20, 5, clay)
        label("A", 34, 66, paper)
        label("B", 148, 31, ink)
        label("Map N", 255, 61, mint)
        stroke(mint, 3, (255, 44), (255, 16), (247, 25))
        stroke(mint, 3, (255, 16), (263, 25))
        label("A to B", 255, 101, paper)
    }

    func flow() {
        for x: CGFloat in [42, 160, 278] {
            box(x-28, 42, 56, 40, paper, 6)
            box(x-23, 48, 46, 29, x == 42 ? clay : blue, 4)
        }
        for x: CGFloat in [101, 219] {
            stroke(mint, 3, (x-14, 62), (x+14, 62), (x+7, 55))
            stroke(mint, 3, (x+14, 62), (x+7, 69))
        }
        box(247, 34, 62, 7, mint, 2)
        for x: CGFloat in [145, 160, 175] {
            stroke(amber, 2, (x, 34), (x-4, 26), (x, 17))
            circle(x, 61, 4, paper)
        }
        label("Raw", 42, 105, paper)
        label("Treat", 160, 105, paper)
        label("Cover", 278, 105, paper)
    }

    func generator() {
        circle(43, 45, 30, amber)
        box(0, 85, 320, 43, pine)
        box(0, 90, 320, 3, mint)
        box(17, 55, 56, 35, paper)
        shape(paper, (17, 56), (45, 32), (73, 56))
        stroke(ink, 10, (11, 58), (45, 29), (79, 58))
        stroke(clay, 5, (11, 58), (45, 29), (79, 58))
        box(27, 61, 14, 29, ink, 1)
        box(52, 61, 14, 14, ink, 1)
        stroke(amber, 2, (59, 64), (59, 72))
        stroke(amber, 2, (55, 68), (63, 68))
        box(209, 55, 54, 35, paper, 6)
        box(212, 58, 48, 29, ink, 4)
        box(215, 61, 42, 7, clay, 2)
        box(227, 51, 14, 4, amber, 1)
        circle(226, 78, 7, mint)
        circle(226, 78, 3, ink)
        for x in [239, 244, 249] { box(CGFloat(x), 72, 2, 11, paper, 1) }
        label("Outside only", 142, 28, paper)
        label("Exhaust", 269, 39, amber, 14)
        stroke(amber, 4, (267, 71), (306, 71))
        stroke(amber, 4, (296, 61), (306, 71), (296, 81))
        stroke(paper, 2, (73, 99), (73, 114))
        stroke(paper, 2, (209, 99), (209, 114))
        stroke(paper, 2, (74, 107), (95, 107))
        stroke(paper, 2, (187, 107), (209, 107))
        label("Over 20 ft", 141, 107, paper, 16)
    }

    func refrigeration() {
        label("Freezer", 213, 11, paper, 14)
        for (x, name, time) in [(CGFloat(54), "Fridge", "Up to 4 h"),
                                (CGFloat(160), "Half full", "≈ 24 h"), (CGFloat(266), "Full", "≈ 48 h")] {
            if x == 54 {
                box(x - 19, 13, 38, 59, paper, 5)
                box(x - 19, 33, 38, 3, ink)
                box(x - 13, 22, 3, 8, ink, 1)
                box(x - 13, 39, 3, 14, ink, 1)
                box(x - 14, 72, 28, 3, mint, 1)
            } else {
                box(x - 35, 30, 70, 43, paper, 4)
                box(x - 31, 33, 62, 36, ink, 3)
                box(x - 37, 22, 74, 6, mint, 2)
                for row in 0..<(x == 160 ? 1 : 2) {
                    for col in 0..<3 {
                        box(x - 28 + CGFloat(19 * col), 53 - CGFloat(17 * row), 17, 14, blue, 2)
                    }
                }
            }
            label(name, x, 88, paper, 14)
            label(time, x, 109, amber, 17)
        }
        for x: CGFloat in [107, 213] { box(x, 18, 1, 92, pine) }
    }

    func water() {
        box(12, 89, 296, 2, pine)
        shape(paper, (27, 49), (40, 31), (40, 19), (61, 19), (61, 31), (90, 45), (90, 82),
              (86, 89), (30, 89), (27, 82))
        box(38, 14, 25, 9, amber, 3)
        box(32, 53, 53, 31, blue, 4)
        stroke(ink, 4, (61, 38), (79, 47))
        label("1 US gal", 59, 107, paper)
        box(105, 49, 23, 5, amber, 2)
        box(105, 60, 23, 5, amber, 2)
        for x: CGFloat in [156, 196, 236, 276] { bottle(x, 89) }
        label("4 × 1 US qt", 216, 107, paper)
    }

    private func bottle(_ x: CGFloat, _ y: CGFloat) {
        box(x - 7, y - 56, 14, 14, paper, 2)
        box(x - 8, y - 60, 16, 7, amber, 2)
        box(x - 13, y - 47, 26, 47, paper, 7)
        box(x - 10, y - 35, 20, 31, blue, 4)
        box(x - 10, y - 17, 20, 2, paper)
    }

    func tornado() {
        // Example floor plan, with an opening to the central room.
        box(15, 13, 150, 102, paper, 4)
        box(20, 18, 140, 92, pine)
        for x: CGFloat in [28, 119] {
            box(x, 10, 26, 10, ink)
            box(x, 13, 26, 3, blue)
            box(x, 108, 26, 10, ink)
            box(x, 111, 26, 3, blue)
        }
        stroke(paper, 3, (18, 61), (38, 61))
        stroke(paper, 3, (141, 61), (162, 61))
        stroke(paper, 3, (90, 17), (90, 42))
        box(65, 41, 50, 46, paper)
        box(68, 44, 44, 40, amber)
        box(85, 84, 12, 4, pine)
        stroke(ink, 4, (80, 64), (87, 71), (101, 55))
        label("Interior room", 241, 38, amber, 16)
        label("No windows", 241, 63, paper, 15)
        label("Lowest safe level", 241, 87, paper, 14)
    }

    func flood() {
        circle(264, 44, 26, amber)
        shape(pine, (62, 115), (130, 83), (197, 75), (247, 51), (320, 51), (320, 128), (62, 128))
        stroke(mint, 4, (64, 115), (130, 83), (197, 75), (247, 51), (320, 51))
        shape(blue, (0, 98), (107, 98), (88, 116), (69, 128), (0, 128))
        for x: CGFloat in [4, 27, 50, 73] {
            stroke(blue, 4, (x, 98), (x + 11, 92), (x + 22, 98))
            stroke(pine, 2, (x, 110), (x + 11, 106), (x + 20, 110))
        }
        stroke(paper, 5, (121, 70), (191, 61), (231, 41))
        stroke(paper, 5, (213, 36), (231, 41), (225, 58))
        label("Higher ground", 91, 28, paper, 17)
        label("Dry route", 212, 100, paper, 15)
    }

    func supplies() {
        // Illustrative group only. The full checklist follows the warning.
        circle(151, 64, 52, pine)
        box(132, 13, 31, 16, paper, 7)
        box(138, 18, 19, 12, ink, 3)
        box(98, 53, 99, 50, clay, 10)
        box(106, 23, 83, 86, ink, 23)
        box(109, 26, 77, 80, amber, 20)
        box(114, 33, 67, 36, clay, 13)
        stroke(paper, 3, (125, 45), (170, 45))
        box(118, 66, 59, 35, ink, 10)
        box(121, 69, 53, 29, mint, 7)
        stroke(ink, 3, (129, 79), (166, 79))
        bottle(40, 109)
        box(66, 68, 16, 41, mint, 4)
        box(62, 58, 24, 20, amber, 4)
        box(60, 54, 28, 6, paper, 2)
        box(71, 82, 6, 10, ink, 3)
        stroke(paper, 3, (221, 68), (243, 23))
        box(211, 60, 81, 49, paper, 8)
        box(216, 65, 71, 11, pine, 3)
        box(270, 66, 3, 9, amber)
        for x: CGFloat in [221, 227, 233, 239, 245, 251] { box(x, 83, 3, 17, ink, 1) }
        circle(272, 91, 11, ink)
        circle(272, 91, 7, amber)
    }
}
#endif
