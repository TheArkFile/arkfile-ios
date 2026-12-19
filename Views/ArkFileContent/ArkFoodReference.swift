// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import SwiftUI

/// A reference, not an eat/discard verdict. Never infer temperature history
/// from the outage picker. Foods vary even within a single family (e.g. cheese).
struct ArkFoodRow: Identifiable {
    enum Rule {
        case perishable, lessSensitive, openedCondiment, formula
        case thawingDessert, frozenPerishable, frozenBread, frozenVegetable, frozenPantry, frozenFruit, frozenBreastMilk

        var frozen: Bool {
            switch self {
            case .perishable, .lessSensitive, .openedCondiment, .formula: false
            default: true
            }
        }

        var guidance: String {
            switch self {
            case .perishable:
                "Discard after 4 hours without power unless another cold source kept it at 40°F or colder. Discard after 2 hours above 40°F, or 1 hour in heat above 90°F. If unsure, discard."
            case .lessSensitive:
                "This specific form generally tolerates a fridge outage. Check package directions. Discard if contaminated, spoiled or uncertain."
            case .openedCondiment:
                "For these opened commercial condiments only. Discard if above 50°F for more than 8 hours or if you’re unsure. This exception does not apply to salads made with mayonnaise."
            case .formula:
                "Discard refrigerated prepared or opened formula after 4 hours without power or if the fridge went above 40°F. Follow preparation and feeding limits even if power returns sooner. Discard leftovers after a feed. If unsure, discard."
            case .frozenBreastMilk:
                "Ice crystals still present? The milk can be refrozen. If fully thawed but still cold, refrigerate and use within 24 hours of complete thawing. Never refreeze fully thawed milk. If warm or uncertain, discard."
            case .frozenFruit:
                "Plain fruit or fruit juice only. It can generally be refrozen, though quality may change. Discard if moldy, slimy, yeasty smelling, contaminated or uncertain."
            case .thawingDessert:
                "Discard once thawing begins, even with ice crystals. Do not refreeze."
            case .frozenPerishable:
                "Refreeze only if it still has ice crystals and is cold, or you know it stayed at 40°F or colder. Discard after 2 hours above 40°F or 1 hour in heat above 90°F. If unsure, discard."
            case .frozenBread:
                "Plain bread without perishable fillings can usually be refrozen after thawing. Check the label and discard if contaminated or uncertain."
            case .frozenPantry:
                "This form can generally be refrozen after thawing if uncontaminated. Quality may change. Check the label. If unsure, discard."
            case .frozenVegetable:
                "For plain packaged frozen vegetables only. Discard after 6 hours above 40°F or if unsure. Refreeze if still icy and cold or continuously at 40°F or colder."
            }
        }
    }

    let name: String
    let aliases: String
    let rule: Rule
    var id: String { (rule.frozen ? "frozen-" : "cold-") + name }

    init(_ name: String, _ aliases: String, _ rule: Rule) {
        self.name = name
        self.aliases = aliases
        self.rule = rule
    }

    static let all: [Self] = [
        .init("Milk, cream and yogurt", "dairy whole skim evaporated buttermilk sour cream soy milk eggnog", .perishable),
        .init("Opened or prepared infant formula", "baby milk ready to feed", .formula),
        .init("Eggs, including hard-boiled", "egg dishes shell hard cooked", .perishable),
        .init("Meat, poultry and seafood", "beef chicken pork steak hamburger turkey fish shrimp raw cooked", .perishable),
        .init("Lunch meat and sausage", "deli ham hot dog bacon", .perishable),
        .init("Opened canned fish or meat", "tuna ham chicken salmon", .perishable),
        .init("Leftovers, soups and stews", "meals casseroles broth gravy", .perishable),
        .init("Cooked rice, pasta or potatoes", "noodles baked spaghetti leftovers", .perishable),
        .init("Pizza with toppings", "leftovers pepperoni", .perishable),
        .init("Soft cheese", "brie cream cheese cottage ricotta mozzarella queso monterey jack blue camembert", .perishable),
        .init("Shredded or low-fat cheese", "cheddar colby parmesan mozzarella swiss low fat", .perishable),
        .init("Hard cheese, full-fat unshredded block only", "cheddar swiss parmesan colby provolone", .lessSensitive),
        .init("Grated Parmesan or Romano in a can or jar", "cheese shaker jarred", .lessSensitive),
        .init("Processed cheese", "processed slices", .lessSensitive),
        .init("Butter and margarine", "dairy", .lessSensitive),
        .init("Cut fruit and vegetables", "produce melon sliced salad greens bagged lettuce", .perishable),
        .init("Whole uncut fruit and vegetables", "produce apple orange melon carrot tomato", .lessSensitive),
        .init("Opened canned fruit", "peaches pears pineapple", .lessSensitive),
        .init("Sliced or shredded coconut", "coconut", .perishable),
        .init("Fresh mushrooms, herbs and spices", "basil parsley", .lessSensitive),
        .init("Opened fruit juice", "apple orange", .lessSensitive),
        .init("Opened vegetable juice", "carrot tomato", .perishable),
        .init("Dried fruit", "raisins dates", .lessSensitive),
        .init("Packaged salad greens", "bagged salad lettuce spinach prewashed pre washed", .perishable),
        .init("Cooked vegetables and tofu", "beans broccoli", .perishable),
        .init("Chicken, egg, tuna or potato salad", "pasta salad", .perishable),
        .init("Opened commercial mayonnaise, tartar sauce or horseradish", "mayo", .openedCondiment),
        .init("Peanut butter", "pb", .lessSensitive),
        .init("Refrigerated commercial garlic in oil", "garlic", .perishable),
        .init("Opened creamy dressings", "ranch salad", .perishable),
        .init("Opened vinegar-based dressing", "salad vinaigrette", .lessSensitive),
        .init("Fish or oyster sauce", "sauce", .perishable),
        .init("Opened pasta sauce", "spaghetti tomato", .perishable),
        .init("Ketchup, mustard or pickles", "relish catsup", .lessSensitive),
        .init("Jelly and relish", "jelly pickle relish", .lessSensitive),
        .init("Soy, barbecue or hoisin sauce", "bbq soy sauce", .lessSensitive),
        .init("Plain bread and tortillas", "rolls bagels", .lessSensitive),
        .init("Fresh pasta and refrigerated dough", "cookie dough biscuits", .perishable),
        .init("Cream-filled pastries", "custard pastry", .perishable),
        .init("Plain waffles or pancakes", "breakfast", .lessSensitive),
        .init("Custard pies or quiche", "pie egg milk", .perishable),
        .init("Plain fruit pie", "apple pie", .lessSensitive),
        .init("Cheesecake and custard desserts", "cream filled pastry pudding", .perishable),
        .init("Ice cream or frozen yogurt", "dessert dairy", .thawingDessert),
        .init("Meat, poultry or seafood", "beef chicken pork turkey steak hamburger fish shrimp", .frozenPerishable),
        .init("Dairy milk", "cow", .frozenPerishable),
        .init("Frozen breast milk", "expressed breastmilk human milk", .frozenBreastMilk),
        .init("Plain fruit or fruit juice", "berries strawberries blueberries apple orange", .frozenFruit),
        .init("Frozen meals or pizza", "dinner pies entree", .frozenPerishable),
        .init("Soup and stew", "broth", .frozenPerishable),
        .init("Soft or shredded cheese", "mozzarella cheddar", .frozenPerishable),
        .init("Hard cheese, unshredded block", "cheddar swiss parmesan", .frozenPantry),
        .init("Eggs out of the shell", "egg products", .frozenPerishable),
        .init("Cheesecake or custard pies", "dairy dessert", .frozenPerishable),
        .init("Plain frozen vegetables", "corn peas broccoli carrots", .frozenVegetable),
        .init("Rice or pasta casserole", "leftovers", .frozenPerishable),
        .init("Plain waffles, pancakes or bagels", "breakfast", .frozenPantry),
        .init("Nuts, flour or cornmeal", "baking", .frozenPantry),
        .init("Bread dough or pie crust", "baking", .frozenPantry),
        .init("Plain bread or rolls", "bread loaf", .frozenBread)
    ]

    static func matches(_ query: String, frozen: Bool) -> [Self] {
        let words = ArkFileSituationIndex.words(query).split(separator: " ")
        let rows = all.filter { $0.rule.frozen == frozen }
        func matches(prefix: Bool) -> [Self] {
            rows.filter { item in
                let tokens = ArkFileSituationIndex.words(item.name + " " + item.aliases).split(separator: " ")
                return words.allSatisfy { word in tokens.contains { prefix ? $0.hasPrefix(word) : word == $0 } }
            }
        }
        // Keep butter distinct from buttermilk and cheese from cheesecake.
        let exact = matches(prefix: false)
        return exact.isEmpty ? matches(prefix: true) : exact
    }
}

struct ArkFoodLookupLink: View {
    var body: some View {
        ArkFieldLink(page: .food) {
            Label("Look up a food", systemImage: "magnifyingglass").frame(minHeight: 44)
        }
        .accessibilityIdentifier("arkfile_food_lookup")
    }
}

struct ArkFoodReference: View {
    @State private var query = ""
    @State private var frozen = false
    @FocusState private var searching: Bool
    @Environment(\.scenePhase) private var phase

    var body: some View {
        List {
            Section {
                Label("Discard food exposed to floodwater. Never taste to check. When in doubt, throw it out.",
                      systemImage: "exclamationmark.triangle")
                    .font(.subheadline.bold()).foregroundStyle(Color.arkEmergency)
                Picker("Appliance", selection: $frozen) {
                    Text("Fridge").tag(false)
                    Text("Freezer").tag(true)
                }.pickerStyle(.segmented)
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.arkTextMuted)
                    TextField("Search foods", text: $query,
                              prompt: Text("Try milk, chicken or cheese").foregroundStyle(Color.arkTextMuted))
                        .focused($searching)
                        .submitLabel(.search)
                        .onSubmit { searching = false }
                        .frame(minHeight: 44)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityIdentifier("arkfile_food_search")
                    if !query.isEmpty {
                        Button { query = ""; searching = true } label: {
                            Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.borderless).accessibilityLabel("Clear food search")
                    }
                }
            } footer: {
                Text("Choose the exact food and preparation. Time without power alone cannot establish safety.")
            }.arkRows()
            Section {
                let rows = ArkFoodRow.matches(query, frozen: frozen)
                if rows.isEmpty {
                    if !ArkFoodRow.matches(query, frozen: !frozen).isEmpty {
                        Button(frozen ? "Show fridge matches" : "Show freezer matches") { frozen.toggle() }
                    }
                    Text("No entry for this appliance. Check the preparation and try a simpler food name. If safety is uncertain, discard the food.")
                }
                ForEach(rows) { row in
                    if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        DisclosureGroup {
                            Text(row.rule.guidance).fixedSize(horizontal: false, vertical: true)
                        } label: {
                            Text(row.name).fontWeight(.medium).frame(minHeight: 44)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(row.name).font(.headline)
                            Text(row.rule.guidance).font(.body)
                        }.fixedSize(horizontal: false, vertical: true)
                    }
                }
            } header: {
                Text(frozen ? "Frozen food" : "Refrigerated food").arkFieldHeading()
            }.arkRows()
            ArkSourcesSection(sources: [.foodChart, .food, .foodFDA, .infants])
        }
        .scrollDismissesKeyboard(.immediately)
        .arkFieldList().arkHorizonTitle("Food lookup")
        .onChange(of: phase) { _, next in
            if next == .background { searching = false; query = ""; frozen = false }
        }
    }
}
#endif
