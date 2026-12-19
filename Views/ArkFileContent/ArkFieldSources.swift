// This file is part of ArkFile and is licensed under GPL-3.0-or-later.

#if os(iOS)
import Foundation

/// References are printed as text. Nothing is fetched when the Guide is opened.
enum ArkFieldSource: String, CaseIterable, Identifiable {
    case outage, generator, food, foodChart, water, advisory, fire, gas, pipes, flood, downedLines, returnHome
    case well, sewer, burst, power, safeWater, devices, medicine, heat
    case hurricane, lightning, tornado, quake, smoke, highWater, storms, snow
    case winter, road, hike, ticks, missing, pets, evacuate, family
    case kit, access, infants, dental, poison, battery, firstAid, radio
    case mold, damage, scams, carbon, houseFire, beach, bear, camp
    case radiation, chemical, supplies, communications, hotCar, strike, ki, inside
    case hygiene, text, alerts, minimum, tsunami, foodFDA, cuts, tire
    case roadFlood, reunite, charge, cold, formula, tooth, ache, vaccine
    case nwr, disinfection, rain
    case vehicleFire, smother, solar, burnCare
    case bow
    case drill
    case scoutFire
    case notch
    case campfire
    case shelter
    case knots
    case bend
    case compass
    case parkWater
    case bloom
    case campsite
    case campCook
    case roll
    case burns
    case pressure
    case shock
    case backup
    case waste
    case warmth
    case decon
    case cleanRoom
    case wild
    case cup
    static let waterTools: [Self] = [.minimum, .water, .safeWater, .advisory, .disinfection, .rain]
    var id: String { rawValue }
    static let checked = "December 18, 2026"

    var citation: (publisher: String, title: String, address: String) {
        switch self {
        case .vehicleFire: ("U.S. Fire Administration", "Vehicle Fire Safety", "www.usfa.fema.gov/prevention/vehicle-fires/")
        case .smother: ("FDNY", "Clothing fires", "www.nyc.gov/assets/fdny/downloads/pdf/fire-safety-education/09_fire_safety_for_seniors_english.pdf")
        case .solar: ("CDC", "Disinfecting Water During Travel", "wwwnc.cdc.gov/travel/page/water-disinfection/")
        case .burnCare: ("NHS", "Burns and scalds", "www.bristolft.nhs.uk/health-information-and-advice/burns-and-scalds")
        case .bow: ("University of Colorado Museum", "Fire Starting", "www.colorado.edu/cumuseum/programs/schools-and-groups/colorado-archaeology-classroom/fire-starting")
        case .drill: ("Royal Canadian Air Cadets", "Fire by friction • M490.05", "521aurorarcacs.ca/wp-content/uploads/Instructional_Guides/Level_4/PO490/EO_M490.05.pdf")
        case .scoutFire: ("Scouting America", "Wilderness Survival • pp. 25–34", "filestore.scouting.org/filestore/Merit_Badge_ReqandRes/Pamphlets/Wilderness%20Survival.pdf")
        case .notch: ("Scouts Bushcraft", "Bow drill • hearth notch", "scoutsbushcraft.org.uk/scout-bow-drill/")
        case .campfire: ("Smokey Bear", "How to Build a Campfire", "smokeybear.com/how-to-build-a-campfire")
        case .shelter: ("Scouting Magazine", "Build an emergency shelter", "scoutingmagazine.org/2013/08/how-to-build-an-emergency-shelter-if-youre-lost-in-the-woods/")
        case .knots: ("Scout Adventures", "Simple knots guide", "prod-cms.scouts.org.uk/media/2709/scout-adventures-simple-knots-guide.pdf")
        case .bend: ("The Scouts", "A knotty challenge", "prod-cms.scouts.org.uk/media/2732/a-knotty-challenge-what-knot.pdf")
        case .compass: ("REI", "How to Use a Compass", "www.rei.com/learn/expert-advice/navigation-basics.html")
        case .parkWater: ("National Park Service", "Water treatment in the backcountry", "www.nps.gov/articles/2wayspurifywater.htm")
        case .bloom: ("CDC", "Preventing harmful algal bloom exposure", "www.cdc.gov/harmful-algal-blooms/prevention/index.html")
        case .campsite: ("National Park Service", "Finding and Setting Up a Campsite", "www.nps.gov/subjects/camping/finding-and-setting-up-a-campsite.htm")
        case .campCook: ("National Park Service", "Cooking in Camp", "www.nps.gov/subjects/camping/cooking-in-camp.htm")
        case .roll: ("U.S. Fire Administration", "Stop, Drop and Roll", "www.usfa.fema.gov/gallery/pictographs/pictograph49.html")
        case .burns: ("American Red Cross", "Burns", "www.redcross.org/take-a-class/resources/learn-first-aid/burns")
        case .pressure: ("American Red Cross", "Life-threatening external bleeding", "www.redcross.org/take-a-class/resources/learn-first-aid/bleeding-life-threatening-external")
        case .shock: ("American Red Cross", "Shock", "www.redcross.org/take-a-class/resources/learn-first-aid/shock")
        case .backup: ("CDC", "Finding clean water in emergencies", "www.cdc.gov/water-emergency/about/how-to-find-clean-water-in-an-emergency.html")
        case .waste: ("Seattle Public Utilities", "Emergency sanitation", "www.seattle.gov/documents/Departments/Emergency/Preparedness/SPU%20Emergency%20Sanitation%20Trifold.pdf")
        case .warmth: ("CDC", "Safety during and after a winter storm", "www.cdc.gov/winter-weather/safety/stay-safe-during-after-a-winter-storm-safety.html")
        case .decon: ("CDC", "Removing radioactive contamination", "www.cdc.gov/radiation-emergencies/prevention/self-decontaminate.html")
        case .cleanRoom: ("EPA", "Create a clean room", "www.epa.gov/emergencies-iaq/create-clean-room-protect-indoor-air-quality-during-wildfire")
        case .wild: ("CAL FIRE", "Go evacuation guide", "www.readyforwildfire.org/prepare-for-wildfire/go-evacuation-guide")
        case .cup: ("CDC", "Cup feeding infants", "www.cdc.gov/infant-feeding-emergencies-toolkit/php/cup-feeding.html")
        case .outage: ("American Red Cross", "Power Outage Safety", "www.redcross.org/get-help/how-to-prepare-for-emergencies/types-of-emergencies/power-outage.html")
        case .generator: ("CDC", "Carbon Monoxide Poisoning Basics", "www.cdc.gov/carbon-monoxide/about/")
        case .food: ("CDC", "Keep Food Safe After a Disaster or Emergency", "www.cdc.gov/food-safety/foods/keep-food-safe-after-emergency.html")
        case .foodChart: ("FoodSafety.gov", "Food Safety During Power Outage", "www.foodsafety.gov/food-safety-charts/food-safety-during-power-outage")
        case .water: ("CDC", "How to Create an Emergency Water Supply", "www.cdc.gov/water-emergency/about/how-to-create-and-store-an-emergency-water-supply.html")
        case .advisory: ("CDC", "Drinking Water Advisories", "www.cdc.gov/water-emergency/about/drinking-water-advisories-an-overview.html")
        case .fire: ("U.S. Fire Administration", "Home Fire Escape Plans", "www.usfa.fema.gov/prevention/home-fires/prepare-for-fire/home-fire-escape-plans/")
        case .gas: ("PHMSA", "Pipeline Leak Recognition and What to Do", "www.phmsa.dot.gov/safety-awareness/pipeline/pipeline-leak-recognition-and-what-do")
        case .pipes: ("American Red Cross", "Preventing and Thawing Frozen Pipes", "www.redcross.org/get-help/how-to-prepare-for-emergencies/types-of-emergencies/winter-storm/frozen-pipes.html")
        case .flood: ("CDC", "Protect Yourself From Electrical Hazards", "www.cdc.gov/natural-disasters/response/what-to-do-protect-yourself-from-electrical-hazards.html")
        case .downedLines: ("FirstEnergy", "Downed Power Lines", "www.firstenergycorp.com/help/safety/downed-power-lines.html")
        case .returnHome: ("CDC", "Returning Home After a Natural Disaster", "www.cdc.gov/natural-disasters/safety/returning-home-after-natural-disaster.html")
        case .well: ("CDC", "How to Disinfect Wells After an Emergency", "www.cdc.gov/water-emergency/about/how-to-disinfect-wells-after-an-emergency.html")
        case .sewer: ("CDC", "Septic and Onsite Wastewater Systems", "www.cdc.gov/floods/safety/guidelines-for-septic-and-onsite-wastewater-systems.html")
        case .burst: ("Gwinnett County Water Resources", "Protect Your Pipes From the Winter Cold", "www.gwinnettcounty.gov/-/news-events/stories/story-details/protect-your-pipes-from-the-winter-cold")
        case .power: ("CDC", "Protect Yourself During a Power Outage", "www.cdc.gov/natural-disasters/response/what-to-do-protect-yourself-during-a-power-outage.html")
        case .safeWater: ("CDC", "How to Make Water Safe in an Emergency", "www.cdc.gov/water-emergency/about/")
        case .devices: ("FDA", "Medical Devices and Natural Disasters", "www.fda.gov/medical-devices/emergency-situations-medical-devices/fda-offers-tips-about-medical-devices-and-natural-disasters")
        case .medicine: ("FDA", "Safe Drug Use After a Natural Disaster", "www.fda.gov/drugs/emergency-preparedness-drugs/safe-drug-use-after-natural-disaster")
        case .heat: ("American Red Cross", "Heat Stroke", "www.redcross.org/take-a-class/resources/learn-first-aid/heat-stroke")
        case .hurricane: ("National Weather Service", "When a Tropical Storm or Hurricane Threatens", "www.weather.gov/safety/hurricane-action")
        case .lightning: ("National Weather Service", "Lightning Tips", "www.weather.gov/safety/lightning-tips")
        case .tornado: ("CDC", "During a Tornado", "www.cdc.gov/tornadoes/safety/stay-safe-during-a-tornado-safety.html")
        case .quake: ("CDC", "During an Earthquake", "www.cdc.gov/earthquakes/safety/stay-safe-during-an-earthquake.html")
        case .smoke: ("CDC", "Wildfires and Wildfire Smoke", "www.cdc.gov/wildfires/safety/how-to-safely-stay-safe-during-a-wildfire.html")
        case .highWater: ("National Weather Service", "Basic Flood Safety Rules", "www.weather.gov/pub/pnsfloodsafety")
        case .storms: ("FEMA", "Hazard Information Sheets", "www.ready.gov/sites/default/files/2025-02/fema_full-suite-hazard-info-sheets.pdf")
        case .snow: ("National Weather Service", "Caught in a Winter Storm", "www.weather.gov/safety/winter-during")
        case .winter: ("NHTSA", "Winter Driving Tips", "www.nhtsa.gov/winter-driving-tips")
        case .road: ("AAA Northeast", "What to Do When Your Vehicle Breaks Down", "northeast.aaa.com/content/dam/aaa-ne-web/pdf/automotive/VehicleBreakDown.pdf")
        case .hike: ("National Park Service", "Outdoor Emergency Plan", "www.nps.gov/articles/gtgemergencyplan.htm")
        case .ticks: ("CDC", "What to Do After a Tick Bite", "www.cdc.gov/ticks/after-a-tick-bite/")
        case .missing: ("National Center for Missing & Exploited Children", "Is Your Child Missing?", "www.missingkids.org/missingchild")
        case .pets: ("American Red Cross", "Pet Disaster Preparedness", "www.redcross.org/get-help/how-to-prepare-for-emergencies/pet-disaster-preparedness.html")
        case .evacuate: ("American Red Cross", "Hurricane Safety and Evacuation", "www.redcross.org/get-help/how-to-prepare-for-emergencies/types-of-emergencies/hurricane.html")
        case .family: ("FEMA", "Preparing for Disaster", "www.fema.gov/pdf/library/pfd_all.pdf")
        case .kit: ("Ready.gov", "Emergency Supply List", "www.ready.gov/sites/default/files/2022-04/ready_checklist.pdf")
        case .access: ("American Red Cross", "Inclusive Preparedness Resources", "www.redcross.org/get-help/how-to-prepare-for-emergencies/inclusive-preparedness-resources.html")
        case .infants: ("CDC", "Infant Feeding in Emergencies", "www.cdc.gov/infant-feeding-emergencies-toolkit/php/special-considerations.html")
        case .dental: ("American Dental Association", "Dental Emergencies", "www.mouthhealthy.org/all-topics-a-z/dental-emergencies")
        case .poison: ("Poison Control", "First Aid for Poisonings", "www.poison.org/first-aid-for-poisonings")
        case .battery: ("Poison Control", "Swallowed a Button Battery?", "www.poison.org/battery")
        case .firstAid: ("American Red Cross", "First Aid Steps", "www.redcross.org/take-a-class/first-aid/performing-first-aid/first-aid-steps")
        case .radio: ("National Weather Service", "NOAA Weather Radio FAQ", "www.weather.gov/dtx/nwr_faq")
        case .mold: ("CDC", "Mold Clean Up Guidelines", "www.cdc.gov/mold-health/about/clean-up.html")
        case .damage: ("FEMA", "How to Document Damages After Severe Weather", "www.fema.gov/print/pdf/node/694490")
        case .scams: ("FTC", "Avoid Scams After Weather Emergencies", "consumer.ftc.gov/articles/how-avoid-scams-after-weather-emergencies-and-natural-disasters")
        case .carbon: ("U.S. Consumer Product Safety Commission", "Portable Generator and CO Safety Tips", "www.cpsc.gov/s3fs-public/468-WhattoKnowGenerators_2022.pdf")
        case .houseFire: ("American Red Cross", "What to Do if a Fire Starts", "www.redcross.org/get-help/how-to-prepare-for-emergencies/types-of-emergencies/fire/if-a-fire-starts.html")
        case .beach: ("American Red Cross", "Beach and Ocean Safety", "www.redcross.org/get-help/how-to-prepare-for-emergencies/types-of-emergencies/water-safety/beach-safety.html")
        case .bear: ("National Park Service", "Staying Safe Around Bears", "www.nps.gov/articles/bearattacks.htm")
        case .camp: ("National Weather Service", "Flood Safety for Camping and Hiking", "www.weather.gov/media/rnk/outdoors/Flood_Safety_Camping_Hiking.pdf")
        case .radiation: ("CDC", "About Radiation Emergencies", "www.cdc.gov/radiation-emergencies/about/")
        case .chemical: ("CDC", "Shelter in Place for a Chemical Emergency", "www.cdc.gov/chemical-emergencies/response/shelter-in-place.html")
        case .supplies: ("American Red Cross", "Survival Kit Supplies", "www.redcross.org/get-help/how-to-prepare-for-emergencies/survival-kit-supplies.html")
        case .communications: ("Ready.gov", "Family Communication Plan", "www.ready.gov/sites/default/files/2019-06/family_communications_plan_kids.pdf")
        case .hotCar: ("NHTSA", "Prevent Hot Car Deaths", "www.nhtsa.gov/child-safety/you-can-help-prevent-hot-car-deaths")
        case .strike: ("CDC", "Frequently Asked Questions About Lightning", "www.cdc.gov/lightning/faq/")
        case .ki: ("CDC", "Potassium Iodide", "www.cdc.gov/radiation-emergencies/treatment/potassium-iodide.html")
        case .inside: ("CDC", "Radiation Emergencies — Get Inside", "www.cdc.gov/radiation-emergencies/response/get-inside.html")
        case .hygiene: ("CDC", "Personal Hygiene During an Emergency", "www.cdc.gov/water-emergency/safety/guidelines-for-personal-hygiene-during-an-emergency.html")
        case .text: ("Indiana Department of Homeland Security", "Emergency Communication Plans", "www.in.gov/dhs/get-prepared/emergencies/emergency-communication-plan")
        case .alerts: ("American Red Cross", "Be Informed", "www.redcross.org/get-help/how-to-prepare-for-emergencies/be-informed.html")
        case .minimum: ("Los Angeles County", "Emergency Water Preparedness Guide", "waterforla.lacounty.gov/wp-content/uploads/2026/09/LAC-ART-Emergency-Preparedness-Water-Guide-FINAL_ADA.pdf")
        case .tsunami: ("CDC", "After an Earthquake", "www.cdc.gov/earthquakes/safety/stay-safe-after-an-earthquake.html")
        case .foodFDA: ("FDA", "Food and Water Safety During Power Outages and Floods", "www.fda.gov/food/buy-store-serve-safe-food/food-and-water-safety-during-power-outages-and-floods")
        case .cuts: ("MedlinePlus", "Cuts and Puncture Wounds", "medlineplus.gov/ency/article/000043.htm")
        case .tire: ("AAA", "How to Change a Tire", "www.aaa.com/autorepair/articles/buying-car/how-to-change-a-tire-in-11-easy-steps")
        case .roadFlood: ("National Weather Service Pittsburgh", "Floods", "www.weather.gov/pbz/floods")
        case .reunite: ("American Red Cross", "Getting in Touch With Loved Ones", "www.redcross.org/about-us/news-and-events/news/2021/disasters-plan-on-how-to-get-in-touch-with-loved-ones.html")
        case .charge: ("FEMA", "Preparing for Emergencies", "www.fema.gov/print/pdf/node/333234")
        case .cold: ("CDC", "Preventing Hypothermia", "www.cdc.gov/winter-weather/prevention/")
        case .formula: ("CDC", "Questions About Infant Feeding in Emergencies", "www.cdc.gov/infant-feeding-emergencies-toolkit/php/faqs.html")
        case .tooth: ("NHS", "Knocked-out Tooth", "www.nhs.uk/conditions/knocked-out-tooth/")
        case .ache: ("NHS", "Toothache", "www.nhs.uk/symptoms/toothache/")
        case .vaccine: ("CDC", "About Tetanus", "www.cdc.gov/tetanus/about/")
        case .disinfection: ("EPA", "Emergency Disinfection of Drinking Water", "www.epa.gov/ground-water-and-drinking-water/emergency-disinfection-drinking-water")
        case .rain: ("CDC", "Collecting Rainwater and Your Health", "www.cdc.gov/drinking-water/about/collecting-rainwater-and-your-health-an-overview.html")
        case .nwr: ("National Weather Service", "NOAA All Hazards Weather Radio", "www.weather.gov/abr/nwr")
        }
    }
}
#endif
