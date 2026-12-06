import SwiftUI
import MessageUI
import UserNotifications
import UniformTypeIdentifiers
import MapKit
import WebKit
import EventKit
import Vision
import PhotosUI

/// Couleurs de la charte GymRénov, identiques à celles du site (anthracite, orange, afficheur LCD).
enum GymStyle {
    static let orange = Color(red: 1, green: 0.416, blue: 0.18)          // #FF6A2E
    static let ink = Color(red: 0.067, green: 0.071, blue: 0.082)        // #111215
    static let panel = Color(red: 0.11, green: 0.122, blue: 0.137)       // #1C1F23
    static let muted = Color(red: 0.62, green: 0.635, blue: 0.659)       // #9EA2A8
}

enum FacilityKind: String, Codable, CaseIterable, Identifiable {
    case crossfit = "Box de CrossFit"
    case gym = "Salle de musculation"
    case fitness = "Salle de sport / fitness"
    case studio = "Studio / coach"
    case club = "Club ou association"
    case company = "Entreprise / hôtel / CE"
    case individual = "Particulier"
    case other = "Autre établissement"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .crossfit: return "figure.cross.training"
        case .gym: return "dumbbell.fill"
        case .fitness: return "figure.run"
        case .studio: return "figure.strengthtraining.functional"
        case .club: return "person.3.fill"
        case .company: return "building.columns.fill"
        case .individual: return "house.fill"
        case .other: return "building.2"
        }
    }
}

enum WorkCategory: String, Codable, CaseIterable, Identifiable {
    case erg = "Ergos et cardio"
    case bar = "Barres et poids"
    case floor = "Sols et dalles"
    case wall = "Murs et structures"
    case strength = "Machines de musculation"
    case other = "Autres équipements"
    var id: String { rawValue }
}

enum WorkKind: String, Codable, CaseIterable, Identifiable {
    case cleaning = "Nettoyage"
    case disinfection = "Désinfection"
    case maintenance = "Entretien"
    case repair = "Réparation"
    case inspection = "Contrôle"
    var id: String { rawValue }
}

enum EquipmentCondition: String, Codable, CaseIterable, Identifiable {
    case ok = "OK"
    case watch = "À surveiller"
    case faulty = "Pas OK"
    case repair = "Pièce à changer"
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .ok: return .green
        case .watch: return .orange
        case .faulty, .repair: return .red
        }
    }
    var symbol: String {
        switch self {
        case .ok: return "checkmark.circle.fill"
        case .watch: return "exclamationmark.circle.fill"
        case .faulty: return "xmark.circle.fill"
        case .repair: return "wrench.adjustable.fill"
        }
    }
}

struct ErgCatalogItem: Identifiable, Codable {
    let id: String
    let brand: String
    let model: String
    let family: String
    var label: String { "\(brand) · \(model)" }
}

enum ErgCatalog {
    // Liste de départ : chaque équipement peut aussi être saisi librement.
    static let models: [ErgCatalogItem] = [
        .init(id: "c2-rowerg", brand: "Concept2", model: "RowErg", family: "Rameurs"),
        .init(id: "c2-rowerg-tall", brand: "Concept2", model: "RowErg pieds hauts", family: "Rameurs"),
        .init(id: "c2-model-d", brand: "Concept2", model: "Model D", family: "Rameurs"),
        .init(id: "c2-model-e", brand: "Concept2", model: "Model E", family: "Rameurs"),
        .init(id: "rogue-rower", brand: "Rogue", model: "Echo Rower", family: "Rameurs"),
        .init(id: "assault-rower-pro", brand: "Assault Fitness", model: "AssaultRower Pro", family: "Rameurs"),
        .init(id: "assault-rower-elite", brand: "Assault Fitness", model: "AssaultRower Elite", family: "Rameurs"),
        .init(id: "c2-ski-2", brand: "Concept2", model: "SkiErg 2", family: "SkiErg"),
        .init(id: "c2-ski-1", brand: "Concept2", model: "SkiErg 1", family: "SkiErg"),
        .init(id: "rogue-echo-ski", brand: "Rogue", model: "Echo SKI", family: "SkiErg"),
        .init(id: "c2-bike", brand: "Concept2", model: "BikeErg", family: "Vélos"),
        .init(id: "rogue-echo-3", brand: "Rogue", model: "Echo Bike V3", family: "Vélos"),
        .init(id: "rogue-echo-2", brand: "Rogue", model: "Echo Bike V2", family: "Vélos"),
        .init(id: "assault-classic", brand: "Assault Fitness", model: "AssaultBike Classic", family: "Vélos"),
        .init(id: "assault-prox", brand: "Assault Fitness", model: "AssaultBike Pro X", family: "Vélos"),
        .init(id: "assault-elite", brand: "Assault Fitness", model: "AssaultBike Elite", family: "Vélos"),
        .init(id: "assault-runner-classic", brand: "Assault Fitness", model: "AssaultRunner Classic", family: "Tapis de course"),
        .init(id: "assault-runner-pro", brand: "Assault Fitness", model: "AssaultRunner Pro", family: "Tapis de course"),
        .init(id: "assault-runner-elite", brand: "Assault Fitness", model: "AssaultRunner Elite", family: "Tapis de course"),
        .init(id: "c2-strength", brand: "Concept2", model: "StrengthErg", family: "Autres ergos")
    ]
    static let families = ["Rameurs", "SkiErg", "Vélos", "Tapis de course", "Autres ergos"]
    private static let customKey = "gymrenov.ergs.customModels.v1"
    static func loadCustomModels() -> [ErgCatalogItem] {
        guard let data = UserDefaults.standard.data(forKey: customKey) else { return [] }
        return (try? JSONDecoder().decode([ErgCatalogItem].self, from: data)) ?? []
    }
    static func saveCustomModels(_ models: [ErgCatalogItem]) {
        if let data = try? JSONEncoder().encode(models) {
            UserDefaults.standard.set(data, forKey: customKey)
        }
    }
}

enum PartCondition: String, Codable, CaseIterable, Identifiable {
    case unchecked = "Non contrôlée"
    case ok = "OK"
    case watch = "À surveiller"
    case faulty = "Pas OK"
    case replace = "À remplacer"
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .unchecked: return .gray
        case .ok: return .green
        case .watch: return .orange
        case .faulty, .replace: return .red
        }
    }
}

struct ErgComponent: Identifiable, Codable {
    var id = UUID()
    var name: String
    var state: PartCondition = .unchecked
    var note: String = ""
    var partReference: String = ""
    var priority: ErgCheckPriority? = nil
}

enum ErgCheckPriority: String, Codable, CaseIterable, Identifiable, Equatable {
    case principal = "Principal"
    case secondaire = "Secondaire"
    var id: String { rawValue }
}

struct ErgMaintenanceTask: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var priority: ErgCheckPriority
    var done = false
    var note = ""
}

enum ErgParts {
    // Contrôles de terrain : consulter la nomenclature du fabricant avant de commander une pièce.
    static let rower = ["Console et écran", "Piles / contacts de batterie", "Support et bras de console", "Câble et capteur de mouvement", "Poignée et liaison", "Chaîne / sangle de traction", "Guide de chaîne / sangle", "Pignon / transmission", "Cordon de rappel", "Poulies de rappel", "Roue d’inertie et carter", "Volet de résistance", "Grille de ventilation", "Rail / glissière", "Siège", "Roulettes et roulements du siège", "Repose-pieds", "Sangles et boucles de pieds", "Pied avant et pied arrière", "Châssis, vis et fixations"]
    static let skierg = ["Console et écran", "Piles / contacts de batterie", "Support de console", "Capteur et câblage", "Poignée gauche · grip et fixation", "Poignée droite · grip et fixation", "Corde de traction gauche · usure/fils effilochés", "Corde de traction droite · usure/fils effilochés", "Cordons de rappel · élasticité et fibres visibles", "Poulies de guidage · rotation libre", "Roue d’inertie et carter", "Volet de résistance", "Grille de ventilation", "Support mural / socle · stabilité", "Ancrages et visserie · serrage", "Stabilité générale de la machine"]
    static let bike = ["Console et écran", "Piles / contacts de batterie", "Support de console", "Capteur et câblage", "Pédale gauche", "Pédale droite", "Manivelles", "Axe de pédalier / roulements", "Transmission (chaîne / courroie)", "Tension de transmission", "Roue d’inertie / ventilateur", "Grille et carter de protection", "Selle", "Tige de selle et réglages", "Guidon / poignées", "Bras mobiles (si présents)", "Pieds stabilisateurs", "Châssis, vis et fixations"]
    static let runner = ["Console et écran", "Piles / contacts de batterie", "Capteur et câblage", "Bande de course / lames", "Rouleaux / roulements", "Guides latéraux", "Main courante", "Pieds stabilisateurs", "Châssis, vis et fixations"]
    static let strength = ["Poignées", "Câble / sangle", "Poulies", "Mécanisme de résistance", "Siège / appuis", "Console", "Châssis et fixations"]

    static func names(for model: String) -> [String] {
        let name = model.lowercased()
        if name.contains("ski") { return skierg }
        if name.contains("runner") || name.contains("tread") { return runner }
        if name.contains("bike") || name.contains("vélo") { return bike }
        if name.contains("strength") { return strength }
        return rower
    }
    static func source(brand: String, model: String) -> URL? {
        let name = model.lowercased()
        let address: String
        if brand.lowercased().contains("concept") {
            if name.contains("ski") { address = name.contains(" 1") ? "https://www.concept2.com/support/skierg/skierg1/manuals-and-schematics" : "https://www.concept2.com/support/skierg/skierg/manuals-and-schematics" }
            else if name.contains("bike") { address = "https://www.concept2.com/support/bikeerg/manuals-and-schematics" }
            else if name.contains("model e") { address = "https://www.concept2.com/support/indoor-rowers/model-e/manuals-and-schematics" }
            else if name.contains("model d") { address = "https://www.concept2.com/support/indoor-rowers/model-d/manuals-and-schematics" }
            else if name.contains("rowerg") { address = "https://www.concept2.com/support/indoor-rowers/rowerg/manuals-and-schematics" }
            else { address = "https://www.concept2.com/support" }
        } else if brand.lowercased().contains("rogue") {
            address = name.contains("rower") ? "https://www.roguefitness.com/fr/replacement-parts/echo-rower" : name.contains("bike") ? "https://www.roguefitness.com/fr/replacement-parts/echo-bike" : "https://www.roguefitness.com/fr/replacement-parts"
        } else if brand.lowercased().contains("assault") {
            address = "https://assaultfitness.de/gb/content/13-manuals"
        } else { return nil }
        return URL(string: address)
    }
    static func priority(model: String, component: String) -> ErgCheckPriority {
        let value = component.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        let primaryTerms = ["chaîne", "corde", "cordon", "pignon", "poignée", "roulettes", "roulement", "pédale", "manivelle", "transmission", "bande de course", "lame", "pied", "stabilité", "fixation", "vis", "sangle", "frein", "carter", "volant", "axe"]
        return primaryTerms.contains(where: { value.contains($0) }) ? .principal : .secondaire
    }
    static func initial(model: String) -> [ErgComponent] {
        names(for: model).map { ErgComponent(name: $0, priority: priority(model: model, component: $0)) }
    }
}

enum ErgMaintenanceCatalog {
    static func tasks(model: String, brand: String = "") -> [ErgMaintenanceTask] {
        let name = model.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        let make = brand.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        let primary: [String]
        let secondary: [String]
        if !make.isEmpty && !make.contains("concept") && (name.contains("ski") || name.contains("row") || name.contains("bike")) {
            if name.contains("ski") {
                primary = ["Inspecter les cordes/poignées, l’usure et le retour", "Vérifier poulies, ancrages, visserie et stabilité", "Nettoyer et désinfecter les poignées"]
                secondary = ["Dépoussiérer le carter et la grille selon la notice", "Contrôler console, support et câblage", "Noter compteur et anomalies"]
            } else if name.contains("bike") {
                primary = ["Inspecter pédales, manivelles, transmission et jeu", "Contrôler fixations et stabilité", "Vérifier poignées, selle et réglages"]
                secondary = ["Nettoyer et désinfecter les zones de contact", "Dépoussiérer ventilateur et carter selon la notice", "Noter compteur et anomalies"]
            } else {
                primary = ["Inspecter sangle/chaîne, poignée et retour", "Tester siège/roulettes ou patins et rail", "Contrôler fixations, pieds et stabilité"]
                secondary = ["Nettoyer et désinfecter les zones de contact", "Dépoussiérer carter et ventilateur selon la notice", "Noter compteur et anomalies"]
            }
        } else if name.contains("ski") {
            primary = ["Nettoyer et désinfecter les poignées", "Démêler les cordes et examiner leur longueur visible", "Inspecter corde(s) et cordon élastique de rappel", "Tester le retour des poignées", "Vérifier la rotation des poulies", "Contrôler le serrage des fixations et l’ancrage mural/socle", "Vérifier stabilité et absence de jeu"]
            secondary = ["Nettoyer la grille et dépoussiérer le carter si nécessaire", "Nettoyer l’écran sans pulvériser de liquide dessus", "Noter compteur/heure ou distance pour l’échéance de contrôle"]
        } else if name.contains("bike") || name.contains("vélo") {
            primary = ["Nettoyer et désinfecter selle, guidon et zones de contact", "Contrôler le serrage des pédales et des manivelles", "Tester pédales et roulements : jeu, bruit, rotation", "Tester stabilité du vélo et serrage des assemblages", "Vérifier réglage et coulissement de la tige de selle"]
            secondary = ["Dépoussiérer la roue d’inertie et sa grille si nécessaire", "Nettoyer l’écran sans pulvériser de liquide dessus", "Vérifier/calibrer selon notice après intervention ou nettoyage intérieur", "Noter compteur/heure pour l’échéance de contrôle"]
        } else if name.contains("runner") || name.contains("tread") {
            primary = ["Inspecter bande/lames et rouleaux avant utilisation", "Contrôler les fixations, les pieds et la stabilité", "Tester la rotation et repérer tout bruit anormal"]
            secondary = ["Nettoyer les surfaces et la zone de contact", "Dépoussiérer les éléments accessibles selon la notice", "Noter l’usage et les anomalies pour la prochaine visite"]
        } else if name.contains("strength") {
            primary = ["Tester câbles, sangles, terminaisons et poulies", "Contrôler les goupilles, verrous et pièces mobiles", "Vérifier la stabilité du châssis et le serrage des fixations"]
            secondary = ["Nettoyer et désinfecter les surfaces de contact", "Dépoussiérer carters et zones accessibles", "Noter bruit, jeu ou usure à surveiller"]
        } else {
            primary = ["Nettoyer le monorail/rail et retirer les résidus", "Nettoyer les roulettes du siège et vérifier leur rotation (graissage seulement si la notice du modèle le prévoit)", "Inspecter chaîne et liaison chaîne-poignée; vérifier les maillons raides", "Lubrifier la chaîne seulement à l’échéance fabricant avec le lubrifiant autorisé", "Tester le rappel de poignée et inspecter le cordon amortisseur", "Vérifier repose-pieds, boucles et sangles", "Vérifier stabilité, assemblages et serrage des vis"]
            secondary = ["Nettoyer poignée, siège et surfaces de contact", "Dépoussiérer la grille et le carter du ventilateur si nécessaire", "Nettoyer le moniteur et vérifier son support sans pulvériser dessus", "Noter le compteur et la date pour suivre les échéances d’entretien"]
        }
        return primary.map { ErgMaintenanceTask(title: $0, priority: .principal) }
            + secondary.map { ErgMaintenanceTask(title: $0, priority: .secondaire) }
    }
}

enum StrengthMachineCatalog {
    static let types = ["Poulie vis-à-vis / crossover", "Poulie haute / tirage vertical", "Poulie basse / tirage horizontal", "Double poulie réglable", "Presse à cuisses", "Développé poitrine", "Tirage dos", "Épaules", "Leg extension", "Leg curl", "Machine Smith", "Hack squat", "Machine à charges libres", "Tapis de course", "Vélo cardio", "Elliptique", "Autre machine"]
    static let cable = ["Câbles et terminaisons", "Poulies et axes", "Roulements de poulies", "Guides de câble", "Piles de poids", "Goupille de sélection", "Tiges de guidage", "Butées et protections", "Poignées et mousquetons", "Points d’ancrage", "Siège et sellerie", "Réglages et verrous", "Carter et visserie", "Stabilité du châssis", "Étiquettes de sécurité"]
    static let loaded = ["Bras articulés et axes", "Roulements / bagues", "Supports de disques", "Butées de fin de course", "Verrous de réglage", "Siège et sellerie", "Poignées", "Carter et visserie", "Stabilité du châssis", "Étiquettes de sécurité"]
    static let cardio = ["Console et alimentation", "Boutons et capteurs", "Ceinture / chaîne / courroie", "Moteur ou volant", "Rouleaux et roulements", "Plateforme et carters", "Poignées", "Arrêt d’urgence (si présent)", "Stabilité du châssis", "Visserie"]
    static func names(for model: String) -> [String] {
        let name = model.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        if ["poulie", "cable", "tirage", "crossover", "functional"].contains(where: { name.contains($0) }) { return cable }
        if ["tapis", "velo", "elliptique", "tread"].contains(where: { name.contains($0) }) { return cardio }
        return loaded
    }
}

struct MachineDocument: Identifiable {
    let title: String
    let address: String
    var id: String { address }
    var url: URL? { URL(string: address) }
}

enum MachineDocumentation {
    static func documents(brand: String, model: String, category: WorkCategory) -> [MachineDocument] {
        let brand = brand.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        let model = model.folding(options: .diacriticInsensitive, locale: .current).lowercased()
        func doc(_ title: String, _ url: String) -> MachineDocument { MachineDocument(title: title, address: url) }
        if brand.contains("concept") {
            let base: String
            if model.contains("strength") { base = "https://www.concept2.com/support/strengtherg" }
            else if model.contains("skierg 1") { base = "https://www.concept2.com/support/skierg/skierg1" }
            else if model.contains("ski") { base = "https://www.concept2.com/support/skierg/skierg2" }
            else if model.contains("bike") { base = "https://www.concept2.com/support/bikeerg" }
            else if model.contains("model e") { base = "https://www.concept2.com/support/indoor-rowers/model-e" }
            else if model.contains("model d") { base = "https://www.concept2.com/support/indoor-rowers/model-d" }
            else if model.contains("rowerg") { base = "https://www.concept2.com/support/indoor-rowers/rowerg" }
            else { return [] }
            let manualsURL = model.contains("ski") && !model.contains("skierg 1")
                ? "https://www.concept2.com/support/skierg/skierg/manuals-and-schematics"
                : "\(base)/manuals-and-schematics"
            let manuals = doc("Notice et vues éclatées du modèle", manualsURL)
            let specification = doc("Fiche fabricant · caractéristiques techniques", base)
            if model.contains("skierg 1") { return [manuals, specification] }
            let maintenance = doc("Guide d’entretien et périodicité", "\(base)/maintenance")
            if model.contains("rowerg") {
                return [doc("Notice RowErg officielle · PDF", "https://cms.concept2.com/sites/default/files/2024-11/RowErg_Manual_1024.pdf"),
                        doc("Fiche technique RowErg · PDF", "https://cms.concept2.com/sites/default/files/2024-06/RowErg_Specs.pdf"),
                        manuals, maintenance,
                        doc("Dépannage et réparations", "https://www.concept2.com/support/indoor-rowers/rowerg/troubleshooting")]
            }
            if model.contains("skierg 2") {
                return [doc("Notice SkiErg 2 officielle · PDF", "https://cms.concept2.com/sites/default/files/2024-09/SkiErg_Manual_0724.pdf"),
                        doc("Fiche technique SkiErg 2 · PDF", "https://cms.concept2.com/sites/default/files/2024-06/skierg2_specs.pdf"),
                        manuals, maintenance]
            }
            if model.contains("bikeerg") {
                return [doc("Notice BikeErg officielle · PDF", "https://cms.concept2.com/sites/default/files/2025-01/BikeErg_Manual_1124_web.pdf"),
                        doc("Fiche technique BikeErg · PDF", "https://cms.concept2.com/sites/default/files/2024-06/bikeerg_specificationsheet.pdf"),
                        manuals, maintenance]
            }
            if model.contains("rowerg") || model.contains("model d") || model.contains("model e") {
                return [manuals, maintenance,
                        doc("Dépannage et réparations", "https://www.concept2.com/support/indoor-rowers/rowerg/troubleshooting"), specification]
            }
            return [manuals, maintenance, specification]
        }
        if brand.contains("rogue") {
            if model.contains("echo rower") {
                return [doc("Fiche technique et notice du rameur", "https://www.roguefitness.com/fr/rogue-echo-rower-eu"),
                        doc("Pièces Echo Rower", "https://www.roguefitness.com/fr/replacement-parts/echo-rower")]
            }
            if model.contains("echo ski") {
                return [doc("Fiche technique et notice Echo SKI", "https://www.roguefitness.com/fr/rogue-echo-ski-eu")]
            }
            if model.contains("echo bike v3") {
                return [doc("Notice de montage Echo Bike V3", "https://assets.roguefitness.com/instructions/IP0895/IP0895_CUST_INSTR_V2"),
                        doc("Pièces Echo Bike", "https://www.roguefitness.com/fr/replacement-parts/echo-bike"),
                        doc("Fiche Echo Bike V3", "https://www.roguefitness.com/fr/rogue-echo-bike-eu")]
            }
            if model.contains("echo bike v2") {
                return [doc("Fiche Echo Bike · vérifier la version de la console", "https://www.roguefitness.com/fr/rogue-echo-bike-eu"),
                        doc("Pièces Echo Bike · vérifier compatibilité V2", "https://www.roguefitness.com/fr/replacement-parts/echo-bike")]
            }
        }
        if brand.contains("assault") {
            let family = model.contains("rower") ? "rowers" : model.contains("runner") ? "treadmills" : "bikes"
            let slug: String
            if model.contains("rower pro") { slug = "assault-rower-pro" }
            else if model.contains("rower elite") { slug = "assault-rower-elite" }
            else if model.contains("runner classic") { slug = "assault-runner-classic" }
            else if model.contains("runner pro") { slug = "assault-runner-pro" }
            else if model.contains("runner elite") { slug = "assault-runner-elite" }
            else if model.contains("bike classic") { slug = "assault-bike-classic" }
            else if model.contains("bike pro x") { slug = "assault-bike-pro-x" }
            else if model.contains("bike elite") { slug = "assault-bike-elite" }
            else { return [] }
            return [doc("Notice et vue éclatée · choisir ce modèle", "https://assaultfitness.de/gb/content/13-manuals"),
                    doc("Pièces détachées Assault · confirmer le modèle", "https://assaultfitness.de/gb/43-spare-parts"),
                    doc("Fiche technique du modèle", "https://www.assaultfitness.com/\(family)/\(slug)/")]
        }
        if category == .strength || category == .erg {
            if brand.contains("life fitness") || brand.contains("hammer strength") || brand.contains("cybex") {
                return [doc("Notices Life Fitness / Hammer Strength · choisir le modèle", "https://support.lifefitness.com/hc/en-us/p/Manuals-Resources"),
                        doc("Entretien machines de musculation", "https://support.lifefitness.com/hc/en-us/articles/27470776939287-Strength-Preventative-Maintenance")]
            }
            if brand.contains("technogym") { return [doc("Notices Technogym · rechercher le modèle", "https://www.technogym.com/en-INT/support/")] }
            if brand.contains("precor") { return [doc("Guides Precor · sélectionner le modèle", "https://www.precor.com/fr-FR/support/product-guides")] }
        }
        return []
    }
}

struct MachineDocumentsView: View {
    let brand: String
    let model: String
    let category: WorkCategory
    let customURL: String?
    let scannedCode: String?
    private var documents: [MachineDocument] { MachineDocumentation.documents(brand: brand, model: model, category: category) }
    private var searchURL: URL? {
        let name = "\(brand) \(model.isEmpty ? (scannedCode ?? "") : model)".trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let domain: String? = {
            let value = brand.lowercased()
            if value.contains("concept") { return "concept2.com" }
            if value.contains("rogue") { return "roguefitness.com" }
            if value.contains("assault") { return "assaultfitness.de" }
            if value.contains("life fitness") || value.contains("hammer") || value.contains("cybex") { return "lifefitness.com" }
            if value.contains("technogym") { return "technogym.com" }
            if value.contains("precor") { return "precor.com" }
            return nil
        }()
        var url = URLComponents(string: "https://www.google.com/search")
        url?.queryItems = [URLQueryItem(name: "q", value: "\(domain.map { "site:\($0) " } ?? "")\(name) manuel maintenance fiche technique")]
        return url?.url
    }
    var body: some View {
        Section("Notices, entretien et fiche technique") {
            if documents.isEmpty {
                Text("Aucune notice précise associée. Vérifie la marque, le modèle et la référence de l’étiquette, puis ajoute le lien officiel ci-dessous si tu l’as trouvé.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(documents) { document in
                    if let url = document.url { Link(destination: url) { Label(document.title, systemImage: "arrow.up.right.square") } }
                }
            }
            if let customURL, let url = URL(string: customURL), url.scheme == "https", url.host != nil {
                Link(destination: url) { Label("Notice ajoutée pour cette machine", systemImage: "doc.text") }
            }
            if let searchURL {
                Link(destination: searchURL) { Label("Chercher la notice avec le modèle ou le code relevé", systemImage: "magnifyingglass") }
            }
            Text("Choisis la version exacte sur le site du fabricant. Le numéro de série seul ne garantit pas qu’un document correspond à la bonne génération.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct MachineIdentificationView: View {
    let asset: ClientAsset
    let scanned: Bool
    private var catalogMatch: Bool {
        ErgCatalog.models.contains {
            $0.brand.caseInsensitiveCompare(asset.brand) == .orderedSame &&
            $0.model.caseInsensitiveCompare(asset.model) == .orderedSame
        }
    }
    var body: some View {
        Section(scanned ? "Résultat du scan · fiche de l’appareil" : "Fiche technique de l’appareil") {
            LabeledContent("Nom", value: asset.name.isEmpty ? "À identifier" : asset.name)
            LabeledContent("Marque", value: asset.brand.isEmpty ? "À identifier" : asset.brand)
            LabeledContent("Modèle exact", value: asset.model.isEmpty ? "À identifier" : asset.model)
            if let reference = asset.reference, !reference.isEmpty { LabeledContent("Référence constructeur", value: reference) }
            if let scannedCode = asset.scannedCode, !scannedCode.isEmpty { LabeledContent("Code scanné", value: scannedCode) }
            if !asset.serial.isEmpty { LabeledContent("Numéro de série", value: asset.serial) }
            Text(catalogMatch
                 ? "Modèle présent dans le catalogue : ouvre la notice, l’entretien et la fiche fabricant ci-dessous ; confirme la génération et le numéro de série."
                 : "Référence hors catalogue ou incomplète : les documents propres à ce modèle restent à vérifier sur le site du fabricant. Tu peux saisir le nom ou le modèle relevé sur la plaque.")
                .font(.caption).foregroundStyle(catalogMatch ? Color.green : Color.orange)
            if asset.category == .erg || asset.category == .strength {
                let checks = asset.components ?? (asset.category == .strength
                    ? StrengthMachineCatalog.names(for: asset.name).map { ErgComponent(name: $0) }
                    : ErgParts.initial(model: asset.model))
                DisclosureGroup("Pièces et points d’entretien · \(checks.count)") {
                    ForEach(checks) { part in Text("• \(part.name)").font(.caption) }
                }
                if asset.category == .erg, let console = asset.consoleModel,
                   let guide = ConsoleCatalog.guides.first(where: { $0.id == console }) {
                    NavigationLink { ConsoleGuideView(guide: guide) } label: {
                        Label("Commandes et piles de la console", systemImage: "display")
                    }
                }
            }
        }
    }
}

struct Facility: Identifiable, Codable {
    var id = UUID()
    var name: String
    var kind: FacilityKind
    var contact: String
    var phone: String
    var email: String
    var address: String
    var notes: String
}

struct ClientAsset: Identifiable, Codable {
    var id = UUID()
    var facilityID: UUID
    var category: WorkCategory
    var name: String
    var brand: String
    var model: String
    var serial: String
    var quantity: Int
    var notes: String
    // Facultatif pour relire sans perte les fiches et sauvegardes créées avant cette version.
    var reference: String? = nil
    var condition: EquipmentCondition? = nil
    var conditionNote: String? = nil
    var replacementPart: String? = nil
    var components: [ErgComponent]? = nil
    var consoleModel: String? = nil
    var batteryLevel: String? = nil
    var firmwareVersion: String? = nil
    var usageReading: String? = nil
    var dragReading: String? = nil
    var documentationURL: String? = nil
    var scannedCode: String? = nil
    var maintenanceTasks: [ErgMaintenanceTask]? = nil
    var maintenanceUpdatedAt: Date? = nil
}

struct WorkItem: Identifiable, Codable {
    var id = UUID()
    var category: WorkCategory
    var kind: WorkKind
    var assetID: UUID?
    var label: String
    var done = false
}

struct PlannedVisit: Identifiable, Codable {
    var id = UUID()
    var facilityID: UUID
    var date: Date
    var durationMinutes: Int
    var items: [WorkItem]
    var notes: String
    var nextIntervalWeeks: Int
    var reminderDays: Int
    var completedAt: Date? = nil
    var clientNotifiedAt: Date? = nil
}

final class BusinessStore: ObservableObject {
    static let soloID = UUID(uuidString: "736F6C6F-0000-4000-8000-000000000001")!
    @Published var facilities: [Facility] = [] { didSet { persist(); PhoneCalendarSync.shared.sync(visits: visits, facilities: facilities) } }
    @Published var assets: [ClientAsset] = [] { didSet { persist() } }
    @Published var visits: [PlannedVisit] = [] { didSet { persist(); PhoneCalendarSync.shared.sync(visits: visits, facilities: facilities) } }
    @Published var contracts: [CleaningContract] = [] { didSet { persistContracts() } }
    private let key = "gymrenov.crm.v1"
    private let contractsKey = "gymrenov.contracts.v1"
    private struct Snapshot: Codable {
        let facilities: [Facility]
        let assets: [ClientAsset]
        let visits: [PlannedVisit]
        let labelPhotos: [UUID: Data]?
        let customErgModels: [ErgCatalogItem]?
        let tariffItems: [TariffItem]?
        let contracts: [CleaningContract]?
        let floorReports: [FloorChecklistReport]?
        let clientChecklists: [ClientSuppliedChecklist]?
        let clientChecklistReports: [ClientSuppliedChecklistReport]?
        let boxInventories: [FacilityBoxInventory]?
        var billing: [ClientBilling]? = nil
        var customSpareParts: [CustomSparePart]? = nil
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) {
            facilities = snapshot.facilities
            assets = snapshot.assets
            visits = snapshot.visits
        }
        if let data = UserDefaults.standard.data(forKey: contractsKey),
           let saved = try? JSONDecoder().decode([CleaningContract].self, from: data) { contracts = saved }
    }

    func facility(_ id: UUID) -> Facility? { facilities.first { $0.id == id } }
    func asset(_ id: UUID?) -> ClientAsset? { assets.first { $0.id == id } }
    func update(_ facility: Facility) {
        if let index = facilities.firstIndex(where: { $0.id == facility.id }) { facilities[index] = facility }
        else { facilities.append(facility) }
    }
    func update(_ asset: ClientAsset) {
        if let index = assets.firstIndex(where: { $0.id == asset.id }) { assets[index] = asset }
        else { assets.append(asset) }
    }
    func update(_ visit: PlannedVisit) {
        if let index = visits.firstIndex(where: { $0.id == visit.id }) { visits[index] = visit }
        else { visits.append(visit) }
        if visit.completedAt == nil { scheduleLocalReminder(for: visit) }
        else { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [visit.id.uuidString]) }
    }
    func update(_ contract: CleaningContract) {
        guard !contracts.contains(where: { $0.id == contract.id && $0.signedAt != nil }) else { return }
        if let index = contracts.firstIndex(where: { $0.id == contract.id }) { contracts[index] = contract }
        else { contracts.append(contract) }
    }
    private func persistContracts() {
        if let data = try? JSONEncoder().encode(contracts) { UserDefaults.standard.set(data, forKey: contractsKey) }
    }
    func deleteFacility(_ id: UUID) {
        let removed = visits.filter { $0.facilityID == id }.map { $0.id.uuidString }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: removed)
        FloorChecklistPersistence.deleteClientData(facilityID: id)
        BoxInventoryStorage.delete(facilityID: id)
        BillingStorage.delete(facilityID: id)
        visits.removeAll { $0.facilityID == id }
        for asset in assets where asset.facilityID == id { deleteLabelPhoto(for: asset.id) }
        assets.removeAll { $0.facilityID == id }
        contracts.removeAll { $0.facilityID == id }
        facilities.removeAll { $0.id == id }
    }
    func deleteAsset(_ id: UUID) {
        deleteLabelPhoto(for: id)
        assets.removeAll { $0.id == id }
        for index in visits.indices {
            visits[index].items = visits[index].items.map { item in
                var copy = item
                if copy.assetID == id { copy.assetID = nil }
                return copy
            }
        }
    }
    func deleteVisit(_ id: UUID) {
        visits.removeAll { $0.id == id }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id.uuidString])
    }
    /// Applique les fiches reçues du site GymRénov (synchronisation). Renvoie le nombre de fiches modifiées ici.
    @discardableResult
    func applyRemote(facilities remoteFacilities: [Facility], assets remoteAssets: [ClientAsset],
                     visits remoteVisits: [PlannedVisit], deleted: [SiteSync.Tombstone]) -> Int {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        func same<T: Encodable>(_ a: T, _ b: T) -> Bool { (try? encoder.encode(a)) == (try? encoder.encode(b)) }
        var count = 0
        var newFacilities = facilities
        var newAssets = assets
        var newVisits = visits
        var changedVisits: [PlannedVisit] = []
        var removedVisitIDs: [String] = []
        for facility in remoteFacilities {
            if let index = newFacilities.firstIndex(where: { $0.id == facility.id }) {
                if !same(newFacilities[index], facility) { newFacilities[index] = facility; count += 1 }
            } else { newFacilities.append(facility); count += 1 }
        }
        let known = Set(newFacilities.map(\.id))
        for asset in remoteAssets where known.contains(asset.facilityID) {
            if let index = newAssets.firstIndex(where: { $0.id == asset.id }) {
                if !same(newAssets[index], asset) { newAssets[index] = asset; count += 1 }
            } else { newAssets.append(asset); count += 1 }
        }
        for visit in remoteVisits where known.contains(visit.facilityID) {
            if let index = newVisits.firstIndex(where: { $0.id == visit.id }) {
                if !same(newVisits[index], visit) { newVisits[index] = visit; changedVisits.append(visit); count += 1 }
            } else { newVisits.append(visit); changedVisits.append(visit); count += 1 }
        }
        for gone in deleted {
            guard let id = UUID(uuidString: gone.id) else { continue }
            switch gone.kind {
            case "facility":
                guard newFacilities.contains(where: { $0.id == id }) else { continue }
                FloorChecklistPersistence.deleteClientData(facilityID: id)
                BoxInventoryStorage.delete(facilityID: id)
                BillingStorage.delete(facilityID: id)
                removedVisitIDs += newVisits.filter { $0.facilityID == id }.map { $0.id.uuidString }
                newVisits.removeAll { $0.facilityID == id }
                for asset in newAssets where asset.facilityID == id { deleteLabelPhoto(for: asset.id) }
                newAssets.removeAll { $0.facilityID == id }
                contracts.removeAll { $0.facilityID == id }
                newFacilities.removeAll { $0.id == id }
                count += 1
            case "asset":
                guard newAssets.contains(where: { $0.id == id }) else { continue }
                deleteLabelPhoto(for: id)
                newAssets.removeAll { $0.id == id }
                for index in newVisits.indices {
                    newVisits[index].items = newVisits[index].items.map { item in
                        var copy = item
                        if copy.assetID == id { copy.assetID = nil }
                        return copy
                    }
                }
                count += 1
            case "visit":
                guard newVisits.contains(where: { $0.id == id }) else { continue }
                newVisits.removeAll { $0.id == id }
                removedVisitIDs.append(id.uuidString)
                count += 1
            default:
                continue
            }
        }
        guard count > 0 else { return 0 }
        if !removedVisitIDs.isEmpty {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: removedVisitIDs)
        }
        facilities = newFacilities
        assets = newAssets
        visits = newVisits
        for visit in changedVisits where visits.contains(where: { $0.id == visit.id }) {
            if visit.completedAt == nil { scheduleLocalReminder(for: visit) }
            else { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [visit.id.uuidString]) }
        }
        return count
    }
    private func persist() {
        let value = Snapshot(facilities: facilities, assets: assets, visits: visits,
                             labelPhotos: nil, customErgModels: nil, tariffItems: nil, contracts: nil,
                             floorReports: nil, clientChecklists: nil, clientChecklistReports: nil, boxInventories: nil)
        if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: key) }
        SiteSync.shared.localChanged()
    }
    private func labelURL(for id: UUID) -> URL {
        labelFolder.appendingPathComponent("\(id.uuidString).jpg")
    }
    private var labelFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ErgLabels", isDirectory: true)
    }
    func labelPhoto(for id: UUID) -> Data? { try? Data(contentsOf: labelURL(for: id)) }
    func saveLabelPhoto(_ data: Data, for id: UUID) throws {
        let url = labelURL(for: id)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
    func deleteLabelPhoto(for id: UUID) { try? FileManager.default.removeItem(at: labelURL(for: id)) }
    func exportBackup() throws -> URL {
        let photos = Dictionary(uniqueKeysWithValues: assets.compactMap { asset -> (UUID, Data)? in
            guard let data = labelPhoto(for: asset.id) else { return nil }
            return (asset.id, data)
        })
        let snapshot = Snapshot(facilities: facilities, assets: assets, visits: visits,
                                labelPhotos: photos, customErgModels: ErgCatalog.loadCustomModels(),
                                tariffItems: TariffCatalog.load(), contracts: contracts,
                                floorReports: FloorChecklistPersistence.loadReports(),
                                clientChecklists: FloorChecklistPersistence.loadClientLists(),
                                clientChecklistReports: FloorChecklistPersistence.loadClientReports(),
                                boxInventories: BoxInventoryStorage.loadAll(),
                                billing: BillingStorage.loadAll(),
                                customSpareParts: SparePartsStorage.load())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let stamp = BillingCalculator.isoDay(Date())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("GymRenov-sauvegarde-\(stamp).json")
        try encoder.encode(snapshot).write(to: url, options: .atomic)
        return url
    }
    func importBackup(from url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let snapshot = try decoder.decode(Snapshot.self, from: data)
        let clientIDs = Set(snapshot.facilities.map(\.id))
        guard snapshot.assets.allSatisfy({ clientIDs.contains($0.facilityID) || $0.facilityID == Self.soloID }),
              snapshot.visits.allSatisfy({ clientIDs.contains($0.facilityID) }),
              (snapshot.contracts ?? []).allSatisfy({ clientIDs.contains($0.facilityID) }),
              (snapshot.boxInventories ?? []).allSatisfy({ clientIDs.contains($0.facilityID) }),
              (snapshot.clientChecklists ?? []).allSatisfy({ item in UUID(uuidString: item.facilityID).map { clientIDs.contains($0) } ?? false }),
              (snapshot.clientChecklistReports ?? []).allSatisfy({ item in UUID(uuidString: item.facilityID).map { clientIDs.contains($0) } ?? false }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        // Préparer toutes les images avant de remplacer les données actuelles.
        let manager = FileManager.default
        let stage = labelFolder.deletingLastPathComponent().appendingPathComponent("ErgLabels-import-\(UUID().uuidString)", isDirectory: true)
        let previous = labelFolder.deletingLastPathComponent().appendingPathComponent("ErgLabels-previous-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: stage, withIntermediateDirectories: true)
        do {
            for (id, photo) in snapshot.labelPhotos ?? [:] where snapshot.assets.contains(where: { $0.id == id }) {
                try photo.write(to: stage.appendingPathComponent("\(id.uuidString).jpg"), options: .atomic)
            }
            if manager.fileExists(atPath: labelFolder.path) { try manager.moveItem(at: labelFolder, to: previous) }
            do { try manager.moveItem(at: stage, to: labelFolder) }
            catch {
                if manager.fileExists(atPath: previous.path) { try? manager.moveItem(at: previous, to: labelFolder) }
                throw error
            }
            try? manager.removeItem(at: previous)
        } catch {
            try? manager.removeItem(at: stage)
            throw error
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: visits.map { $0.id.uuidString })
        if let models = snapshot.customErgModels { ErgCatalog.saveCustomModels(models) }
        if let tariffs = snapshot.tariffItems { TariffCatalog.save(tariffs) }
        FloorChecklistPersistence.saveReports(snapshot.floorReports ?? [])
        FloorChecklistPersistence.saveClientLists(snapshot.clientChecklists ?? [])
        FloorChecklistPersistence.saveClientReports(snapshot.clientChecklistReports ?? [])
        BoxInventoryStorage.saveAll(snapshot.boxInventories ?? [])
        if let billing = snapshot.billing { BillingStorage.saveAll(billing.filter { clientIDs.contains($0.facilityID) }) }
        if let parts = snapshot.customSpareParts { SparePartsStorage.save(parts) }
        facilities = snapshot.facilities
        assets = snapshot.assets
        visits = snapshot.visits
        contracts = snapshot.contracts ?? []
        for visit in visits where visit.completedAt == nil { scheduleLocalReminder(for: visit) }
    }
    private func scheduleLocalReminder(for visit: PlannedVisit) {
        let reminderDate = visit.reminderDays == 0
            ? visit.date.addingTimeInterval(-2 * 3600)
            : Calendar.current.date(byAdding: .day, value: -visit.reminderDays, to: visit.date)
        guard let reminder = reminderDate, reminder > .now,
              let client = facility(visit.facilityID) else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in
            let content = UNMutableNotificationContent()
            content.title = "Intervention à venir · \(client.name)"
            content.body = "Ouvre la fiche pour préparer le rappel client."
            content.sound = .default
            let date = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder)
            center.removePendingNotificationRequests(withIdentifiers: [visit.id.uuidString])
            center.add(UNNotificationRequest(identifier: visit.id.uuidString, content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: false)))
        }
    }
}

struct DashboardView: View {
    @EnvironmentObject private var business: BusinessStore
    @AppStorage("business.brandName") private var brandName = "GymRénov"
    @AppStorage("backup.lastExport") private var lastExport: Double = 0
    @State private var settings = false
    private var future: [PlannedVisit] {
        business.visits.filter { $0.completedAt == nil && $0.date >= Calendar.current.startOfDay(for: .now) }
            .sorted { $0.date < $1.date }
    }
    private var toNotify: [PlannedVisit] {
        future.filter { visit in
            visit.clientNotifiedAt == nil &&
            (Calendar.current.date(byAdding: .day, value: -visit.reminderDays, to: visit.date) ?? visit.date) <= .now
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                missionMonitor
                BillingDashboardCard()
                quickActions
                if !toNotify.isEmpty { reminders }
                if backupIsOld { backupReminder }
                countersStrip
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .background(GymBackdrop())
        .navigationTitle(brandName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button { settings = true } label: { Label("Identité", systemImage: "gearshape") } }
        .sheet(isPresented: $settings) { BrandSettingsView() }
    }

    // MARK: En-tête : logo, date et accroche

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Image("GymRenovLogo")
                .resizable().scaledToFit()
                .frame(width: 110, height: 44)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(.white, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Logo GymRénov")
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))).capitalized)
                    .font(.caption.weight(.semibold)).foregroundStyle(GymStyle.muted)
                Text("TON TERRAIN. TON PLANNING.")
                    .font(.system(size: 22, weight: .heavy).width(.condensed))
                    .foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.8)
                SiteSyncBadge().padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 4)
    }

    // MARK: Prochaine mission, façon moniteur de rameur

    private var missionMonitor: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("PROCHAINE MISSION").font(.system(size: 11, weight: .bold)).tracking(1.4)
                if let visit = future.first {
                    Text(business.facility(visit.facilityID)?.name ?? "Établissement")
                        .font(.system(size: 30, weight: .bold).width(.condensed))
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(visit.date, format: .dateTime.weekday(.wide).day().month().hour().minute())
                        .font(.system(size: 15, weight: .semibold)).monospacedDigit()
                    Text("\(visit.items.count) tâche\(visit.items.count > 1 ? "s" : "") · \(future.count) RDV à venir")
                        .font(.caption.weight(.medium)).opacity(0.75)
                } else {
                    Text("Rien de programmé")
                        .font(.system(size: 30, weight: .bold).width(.condensed))
                    Text("Ouvre le planning pour caler ta prochaine intervention.")
                        .font(.caption.weight(.medium)).opacity(0.75)
                }
            }
            .foregroundStyle(GymStyle.lcdInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(GymStyle.lcd, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.35), lineWidth: 1))

            if let visit = future.first {
                NavigationLink { VisitDetailView(visitID: visit.id) } label: {
                    primaryButton("Ouvrir l’intervention", "arrow.right")
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink { PlanningView() } label: {
                    primaryButton("Ouvrir le planning", "calendar")
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(GymStyle.bezel, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }

    // MARK: Raccourcis

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 10) {
            GymSectionTitle("Raccourcis")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                NavigationLink { FacilityListView() } label: { shortcut("Clients et devis", "person.2.fill") }
                NavigationLink { PlanningView() } label: { shortcut("Planning", "calendar") }
                NavigationLink { SoloInventoryView() } label: { shortcut("Scanner en solo", "camera.viewfinder") }
                NavigationLink { TariffListView() } label: { shortcut("Grille tarifaire", "eurosign.circle.fill") }
                NavigationLink { FloorChecklistView() } label: { shortcut("Suivi du floor", "checklist.checked") }
                NavigationLink { ErgoMaintenanceHomeView() } label: { shortcut("Entretien et vidéos", "play.rectangle.on.rectangle.fill") }
                NavigationLink { EquipmentList() } label: { shortcut("Guides techniques", "wrench.adjustable.fill") }
                NavigationLink { SparePartsView() } label: { shortcut("Pièces détachées", "shippingbox.fill") }
                NavigationLink { QontoSettingsView() } label: { shortcut("Qonto et réglages", "building.columns.fill") }
                NavigationLink { SiteSyncSettingsView() } label: { shortcut("Site GymRénov", "globe") }
            }
            .buttonStyle(.plain)
        }
    }

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Rappels clients à préparer", systemImage: "bell.badge.fill")
                .font(.headline).foregroundStyle(GymStyle.orange)
            ForEach(toNotify.prefix(3)) { visit in
                NavigationLink { VisitDetailView(visitID: visit.id) } label: {
                    HStack {
                        Text(business.facility(visit.facilityID)?.name ?? "Client")
                        Spacer()
                        Text(visit.date, format: .dateTime.day().month()).foregroundStyle(GymStyle.muted)
                        Image(systemName: "chevron.right").font(.caption)
                    }
                    .font(.subheadline.bold())
                    .padding(14)
                    .background(GymStyle.panel, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(GymStyle.bezel, in: RoundedRectangle(cornerRadius: 20))
    }

    /// Pas de sauvegarde depuis 14 jours alors que des clients sont enregistrés.
    private var backupIsOld: Bool {
        !business.facilities.isEmpty && Date().timeIntervalSince1970 - lastExport > 14 * 86_400
    }

    private var backupReminder: some View {
        Button { settings = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "externaldrive.badge.exclamationmark").font(.title2).foregroundStyle(GymStyle.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pense à sauvegarder").font(.headline)
                    Text(lastExport == 0 ? "Aucune sauvegarde exportée : si l’iPhone est perdu, les fiches sont perdues."
                         : "Dernière sauvegarde le \(Date(timeIntervalSince1970: lastExport).formatted(date: .abbreviated, time: .omitted)). Exporte-la dans Fichiers ou iCloud Drive.")
                        .font(.caption).foregroundStyle(GymStyle.muted)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption)
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(GymStyle.bezel, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(GymStyle.orange.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var countersStrip: some View {
        HStack(alignment: .top, spacing: 10) {
            metric("CLIENTS", business.facilities.count)
            metric("BOX", business.facilities.filter { $0.kind == .crossfit }.count)
            metric("SALLES", business.facilities.filter { $0.kind == .gym || $0.kind == .fitness }.count)
            metric("RDV", future.count)
        }
        .padding(16)
        .background(GymStyle.bezel, in: RoundedRectangle(cornerRadius: 20))
    }

    private func primaryButton(_ title: String, _ symbol: String) -> some View {
        HStack {
            Text(title.uppercased()).font(.system(size: 15, weight: .bold)).tracking(0.8)
            Spacer()
            Image(systemName: symbol).font(.headline)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18).padding(.vertical, 15)
        .background(GymStyle.brandGradient, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: GymStyle.orangeDeep.opacity(0.45), radius: 14, y: 6)
    }

    private func metric(_ title: String, _ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(count)").font(.system(size: 28, weight: .bold).width(.condensed)).monospacedDigit()
            Text(title).font(.system(size: 10, weight: .bold)).tracking(1.1)
                .foregroundStyle(GymStyle.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white)
    }

    private func shortcut(_ title: String, _ symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(GymStyle.brandGradient, in: RoundedRectangle(cornerRadius: 10))
                .shadow(color: GymStyle.orangeDeep.opacity(0.35), radius: 8, y: 3)
            Text(title)
                .font(.system(size: 15, weight: .semibold).width(.condensed))
                .foregroundStyle(.white)
                .lineLimit(2).minimumScaleFactor(0.85)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(GymStyle.bezel, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.06), lineWidth: 1))
    }
}

struct BrandSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var business: BusinessStore
    @AppStorage("business.brandName") private var brandName = "GymRénov"
    @AppStorage("business.signature") private var signature = "Frédéric"
    @AppStorage("backup.lastExport") private var lastExport: Double = 0
    @State private var backupURL: BackupFile?
    @State private var infoMessage: String?
    @State private var showImport = false
    @State private var errorMessage: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("Identité de l'activité") {
                    TextField("Nom commercial", text: $brandName)
                    TextField("Signature des messages", text: $signature)
                    NavigationLink { BusinessCardView() } label: {
                        Label("Ma carte et mon QR code", systemImage: "qrcode")
                    }
                }
                Section {
                    Text("Le nom affiché ici et la signature des rappels peuvent changer quand tu auras choisi ton nom commercial. Le nom sous l'icône iPhone se modifie dans la cible Xcode.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Section("Banque") {
                    NavigationLink { QontoSettingsView() } label: {
                        Label("Banque Qonto (clé API et TVA)", systemImage: "building.columns")
                    }
                }
                Section("Site GymRénov") {
                    NavigationLink { SiteSyncSettingsView() } label: {
                        Label("Synchronisation avec le site", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                Section("Sauvegarde des clients") {
                    Button("Exporter les fiches et interventions") {
                        do {
                            backupURL = BackupFile(url: try business.exportBackup())
                            lastExport = Date().timeIntervalSince1970
                        }
                        catch { errorMessage = "Export impossible : \(error.localizedDescription)" }
                    }
                    Button("Importer une sauvegarde") { showImport = true }
                    if lastExport > 0 {
                        Text("Dernier export : \(Date(timeIntervalSince1970: lastExport).formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                    }
                    Text("Enregistre le fichier dans Fichiers > iCloud Drive pour le retrouver sur un autre appareil. L'import remplace les fiches clients, l'inventaire et le planning de cet iPhone. Conserve une copie avant de l'utiliser.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Identité")
            .toolbar { Button("Terminé") { dismiss() } }
            .sheet(item: $backupURL) { file in ActivitySheet(items: [file.url]) }
            .fileImporter(isPresented: $showImport, allowedContentTypes: [.json]) { result in
                do {
                    try business.importBackup(from: result.get())
                    infoMessage = "Sauvegarde importée : \(business.facilities.count) client\(business.facilities.count > 1 ? "s" : "")."
                }
                catch { errorMessage = "Import impossible : \(error.localizedDescription)" }
            }
            .alert("Sauvegarde", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
            .alert("Sauvegarde", isPresented: Binding(get: { infoMessage != nil }, set: { if !$0 { infoMessage = nil } })) {
                Button("OK") { infoMessage = nil }
            } message: { Text(infoMessage ?? "") }
        }
    }
}

struct BackupFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension Array where Element: Hashable {
    func uniqued() -> [Element] { Array(Set(self)).sorted { String(describing: $0) < String(describing: $1) } }
}

struct FacilityListView: View {
    @EnvironmentObject private var business: BusinessStore
    @State private var search = ""
    @State private var adding = false
    private func matching(_ kind: FacilityKind) -> [Facility] {
        business.facilities.filter { facility in
            facility.kind == kind && (search.isEmpty ||
                [facility.name, facility.address, facility.contact, facility.email, facility.phone, facility.notes]
                    .contains { field in field.localizedCaseInsensitiveContains(search) }) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    @State private var importingQonto = false
    @State private var newQontoClients = 0

    var body: some View {
        List {
            Section {
                Button { adding = true } label: {
                    Label("Nouveau client (particulier, box, salle…)", systemImage: "person.badge.plus")
                        .font(.headline).foregroundStyle(GymStyle.orange)
                }
                Button { importingQonto = true } label: {
                    HStack {
                        Label("Synchroniser avec Qonto", systemImage: "arrow.triangle.2.circlepath")
                        Spacer()
                        if newQontoClients > 0 {
                            Text("\(newQontoClients) nouveau\(newQontoClients > 1 ? "x" : "")")
                                .font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 3)
                                .background(GymStyle.orange, in: Capsule()).foregroundStyle(.white)
                        }
                    }
                }
                NavigationLink { QontoSettingsView() } label: { Label("Réglages Qonto (clé API et TVA)", systemImage: "building.columns") }
            } header: { Text("Accès rapide") } footer: {
                Text("Les clients créés dans Qonto apparaissent ici avec « Synchroniser avec Qonto » : tu choisis leur type et ils sont ajoutés, déjà reliés à Qonto.")
            }
            Section {
                NavigationLink {
                    OnlineFacilityDirectory(initialName: search, initialKind: .crossfit)
                } label: {
                    Label("Rechercher et ajouter une box de CrossFit", systemImage: "figure.cross.training")
                        .foregroundStyle(GymStyle.orange)
                }
                NavigationLink {
                    OnlineFacilityDirectory(initialName: search)
                } label: {
                    Label(search.isEmpty ? "Rechercher une salle de sport" : "Rechercher « \(search) » parmi les salles", systemImage: "magnifyingglass.circle.fill")
                        .foregroundStyle(GymStyle.orange)
                }
                Text("Les résultats de recherche s’ajoutent directement avec le bouton Ajouter. Vérifie l’affiliation CrossFit depuis le lien officiel avant de contacter la box.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if !search.isEmpty {
                let matches = CrossFitRegistry.matching(search).prefix(8)
                if !matches.isEmpty {
                    Section("Box correspondantes dans le registre") {
                        ForEach(Array(matches)) { entry in
                            NavigationLink {
                                RegistryEntryView(entry: entry)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.name).font(.headline)
                                    Text(entry.city).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            if business.facilities.isEmpty {
                Section { Text("Aucun client pour l’instant. Ajoute-en un ou synchronise Qonto.").foregroundStyle(.secondary) }
            }
            ForEach(FacilityKind.allCases.filter { !matching($0).isEmpty }) { kind in
                Section(kind.rawValue + " (\(matching(kind).count))") {
                    ForEach(matching(kind)) { facility in
                        NavigationLink {
                            FacilityDetailView(id: facility.id)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: kind.symbol)
                                    .font(.title3)
                                    .foregroundStyle(GymStyle.orange)
                                    .frame(width: 46, height: 46)
                                    .background(GymStyle.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(facility.name).font(.headline)
                                    Text(facility.address.isEmpty ? "Adresse à renseigner" : facility.address)
                                        .font(.caption).foregroundStyle(GymStyle.muted)
                                }
                            }.padding(.vertical, 5)
                        }
                        .listRowBackground(GymStyle.panel)
                    }
                }
            }
        }
        .navigationTitle("Clients")
        .searchable(text: $search, prompt: "Nom, ville, contact, téléphone…")
        .sheet(isPresented: $importingQonto, onDismiss: { Task { await countNewQontoClients() } }) {
            NavigationStack { QontoImportView() }
        }
        .task { await countNewQontoClients() }
        .toolbar { Button { adding = true } label: { Label("Ajouter un client", systemImage: "plus") } }
        .sheet(isPresented: $adding) { FacilityEditor(existing: nil, initialName: search) }
        .scrollContentBackground(.hidden)
        .background(GymBackdrop())
    }

    private func countNewQontoClients() async {
        guard QontoKeychain.isConfigured else { newQontoClients = 0; return }
        if let clients = try? await QontoAPI.allClients() {
            newQontoClients = QontoImport.newClients(clients, facilities: business.facilities).count
        }
    }
}

struct OfficialCrossFitDirectoryScreen: View {
    private let officialURL = URL(string: "https://www.crossfit.com/map")!

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Label("Annuaire officiel CrossFit", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(GymStyle.orange)
                Text("Recherche directement le nom ou la ville dans la carte ci-dessous. Toutes les box affichées proviennent du registre officiel, sans copie locale incomplète.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Link(destination: officialURL) {
                    Label("Ouvrir aussi dans Safari", systemImage: "safari")
                        .font(.caption.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(GymStyle.panel)

            OfficialCrossFitWebView(url: officialURL)
        }
        .background(GymStyle.ink)
        .navigationTitle("Box de CrossFit")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct OfficialCrossFitWebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.keyboardDismissMode = .onDrag
        webView.load(URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard webView.url == nil else { return }
        webView.load(URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData))
    }
}

struct RegistryEntry: Identifiable {
    let name: String
    let city: String
    let department: String
    var id: String { "\(name)|\(city)" }
}

enum CrossFitRegistry {
    // Relevé ponctuel de noms/villes sur l'annuaire officiel ; liste locale extensible.
    static let entries: [RegistryEntry] = [
        RegistryEntry(name: "BB Saint-André CrossFit", city: "Saint-André-lez-Lille", department: "59"),
        RegistryEntry(name: "CrossFit Alea", city: "Lille", department: "59"),
        RegistryEntry(name: "CrossFit Badass", city: "Angres", department: "62"),
        RegistryEntry(name: "CrossFit Bélénos", city: "Leulinghem", department: "62"),
        RegistryEntry(name: "CrossFit Calais", city: "Calais", department: "62"),
        RegistryEntry(name: "CrossFit Caudry", city: "Caudry", department: "59"),
        RegistryEntry(name: "CrossFit Dunkerque", city: "Armbouts-Cappel", department: "59"),
        RegistryEntry(name: "CrossFit F621", city: "Calais", department: "62"),
        RegistryEntry(name: "CrossFit Anastasis", city: "Hazebrouck", department: "59"),
        RegistryEntry(name: "CrossFit Hemanta", city: "Hem", department: "59"),
        RegistryEntry(name: "CrossFit Impala", city: "Villeneuve-d'Ascq", department: "59"),
        RegistryEntry(name: "CrossFit LXII", city: "Arras", department: "62"),
        RegistryEntry(name: "CrossFit Opportunity", city: "Arras", department: "62"),
        RegistryEntry(name: "CrossFit Rengō Valenciennes", city: "Onnaing", department: "59"),
        RegistryEntry(name: "CrossFit Safe", city: "Lomme", department: "59"),
        RegistryEntry(name: "CrossFit Vauban", city: "Lille", department: "59"),
        RegistryEntry(name: "Hygie CrossFit", city: "Seclin", department: "59"),
        RegistryEntry(name: "Kōyō CrossFit", city: "La Bassée", department: "59"),
        RegistryEntry(name: "MADMA CrossFit", city: "Roncq", department: "59"),
        RegistryEntry(name: "Nindo CrossFit Lens", city: "Lens", department: "62"),
        RegistryEntry(name: "Northwell Training Club CrossFit", city: "Brebières", department: "62"),
        RegistryEntry(name: "Virtus Honor CrossFit", city: "Thiant", department: "59")
    ]
    static func matching(_ query: String) -> [RegistryEntry] {
        let words = query.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return entries.filter { entry in
            let target = "\(entry.name) \(entry.city) \(entry.department)"
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            return words.allSatisfy { target.contains($0) }
        }
    }
}

struct CrossFitRegistryView: View {
    @EnvironmentObject private var business: BusinessStore
    @State private var query = ""
    @State private var adding = false
    var body: some View {
        List {
            Section {
                Text("Registre local consultable sans Internet. Il contient une première sélection de box du 59 et du 62 ; vérifie l'affiliation et l'adresse avant de contacter un club.")
                    .font(.subheadline)
                Link("Consulter toutes les affiliées sur le site CrossFit", destination: URL(string: "https://www.crossfit.com/gyms/france")!)
                Button { adding = true } label: { Label("Ajouter une box à mon registre", systemImage: "plus.circle") }
            }
            let results = CrossFitRegistry.matching(query)
            Section("Box · \(results.count)") {
                ForEach(results) { entry in
                    NavigationLink {
                        RegistryEntryView(entry: entry)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.name).font(.headline)
                            Text("\(entry.city) · \(entry.department)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if results.isEmpty {
                    Text("Pas dans la sélection hors ligne. Consulte l’annuaire officiel, toujours à jour.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    NavigationLink("Ouvrir l’annuaire officiel CrossFit") { OfficialCrossFitDirectoryScreen() }
                }
            }
            let personal = business.facilities.filter { facility in
                facility.kind == .crossfit && !CrossFitRegistry.entries.contains(where: { entry in
                    facility.name.compare(entry.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                }) && (query.isEmpty || facility.name.localizedCaseInsensitiveContains(query) || facility.address.localizedCaseInsensitiveContains(query))
            }
            if !personal.isEmpty {
                Section("Mes box ajoutées") {
                    ForEach(personal) { facility in
                        NavigationLink { FacilityDetailView(id: facility.id) } label: {
                            VStack(alignment: .leading) {
                                Text(facility.name)
                                Text(facility.address).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Registre CrossFit")
        .searchable(text: $query, prompt: "Nom, ville, département…")
        .sheet(isPresented: $adding) { FacilityEditor(existing: nil, initialName: query) }
    }
}

struct RegistryEntryView: View {
    @EnvironmentObject private var business: BusinessStore
    let entry: RegistryEntry
    @State private var savedID: UUID?
    private var existing: Facility? {
        business.facilities.first { $0.kind == .crossfit && $0.name.compare(entry.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }
    var body: some View {
        Form {
            Section("Box") {
                LabeledContent("Nom", value: entry.name)
                LabeledContent("Ville", value: entry.city)
                LabeledContent("Département", value: entry.department)
                Link("Vérifier sur l'annuaire officiel", destination: URL(string: "https://www.crossfit.com/gyms/france")!)
            }
            Section {
                Button(existing == nil ? "Créer la fiche client" : "Ouvrir la fiche client") {
                    if let existing { savedID = existing.id; return }
                    let facility = Facility(name: entry.name, kind: .crossfit, contact: "", phone: "", email: "", address: "\(entry.city) (\(entry.department))", notes: "Registre local GymRénov ; vérifier adresse, contact et affiliation avant prospection.")
                    business.update(facility)
                    savedID = facility.id
                }
            }
        }
        .navigationTitle(entry.name)
        .navigationDestination(item: $savedID) { id in FacilityDetailView(id: id) }
    }
}

// Recherche de lieux avec Apple Plans, puis recherche OpenStreetMap en complément.
struct FoundFacility: Identifiable {
    let id: String
    let name: String
    let address: String
    let phone: String
    let website: URL?
    let kind: FacilityKind
    let source: String
}

private struct OSMPlace: Decodable {
    let boundingbox: [String]
}
private struct OSMResponse: Decodable {
    let elements: [OSMElement]
}
private struct OSMElement: Decodable {
    let type: String
    let id: Int64
    let tags: [String: String]?
}

@MainActor
final class FacilityDirectorySearch: ObservableObject {
    @Published var results: [FoundFacility] = []
    @Published var loading = false
    @Published var error: String?
    private var searchTask: Task<Void, Never>?
    private let regionalBox = "49.85,1.45,51.15,4.35"

    func clear() {
        searchTask?.cancel()
        searchTask = nil
        results = []
        error = nil
        loading = false
    }

    func begin(name: String, area: String, kind: FacilityKind, chain: String) {
        clear()
        let place = area.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !place.isEmpty else { error = "Saisis une ville ou un département pour limiter la recherche."; return }
        loading = true
        searchTask = Task { await load(name: name, place: place, kind: kind, chain: chain) }
    }

    private func region(for place: String) -> String? {
        let normalized = place.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        switch normalized {
        case "lille": return "50.52,2.82,50.76,3.27"
        case "dunkerque": return "50.91,2.15,51.12,2.57"
        case "calais": return "50.87,1.70,51.04,2.10"
        case "boulogne", "boulogne-sur-mer": return "50.60,1.35,50.84,1.95"
        case "arras": return "50.18,2.57,50.40,3.02"
        case "arneke": return "50.77,2.23,50.93,2.56"
        case "59", "nord": return "49.86,2.03,51.11,4.35"
        case "62", "pas-de-calais", "pas de calais": return "49.85,1.45,51.10,3.28"
        case "nord / pas-de-calais", "nord et pas-de-calais", "nord pas de calais", "hauts-de-france": return regionalBox
        default: return nil
        }
    }

    private func box(for place: String) async throws -> String? {
        if let box = region(for: place) { return box }
        var geo = URLComponents(string: "https://nominatim.openstreetmap.org/search")!
        geo.queryItems = [URLQueryItem(name: "q", value: "\(place), France"),
                          URLQueryItem(name: "format", value: "jsonv2"),
                          URLQueryItem(name: "limit", value: "1")]
        var request = URLRequest(url: geo.url!)
        request.setValue("GymRenov/1.6 (iOS; fr.fredetvitres.gymrenov)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 18
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        guard let bounding = try JSONDecoder().decode([OSMPlace].self, from: data).first?.boundingbox,
              bounding.count == 4, let south = Double(bounding[0]), let north = Double(bounding[1]),
              let west = Double(bounding[2]), let east = Double(bounding[3]),
              north - south < 2.5, east - west < 4 else { return nil }
        // Étendre la ville aux communes voisines pour ne pas perdre les box en périphérie.
        return "\(max(41, south - 0.14)),\(max(-5.5, west - 0.18)),\(min(51.2, north + 0.14)),\(min(9.8, east + 0.18))"
    }

    private func loadPlaces(query: String) async throws -> [OSMElement] {
        let servers = ["https://overpass-api.de/api/interpreter", "https://overpass.private.coffee/api/interpreter"]
        var lastError: Error = URLError(.cannotConnectToHost)
        for address in servers {
            try Task.checkCancellation()
            do {
                var body = URLComponents()
                body.queryItems = [URLQueryItem(name: "data", value: query)]
                var request = URLRequest(url: URL(string: address)!)
                request.httpMethod = "POST"
                request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
                request.setValue("GymRenov/1.6 (iOS; fr.fredetvitres.gymrenov)", forHTTPHeaderField: "User-Agent")
                request.httpBody = body.percentEncodedQuery?.data(using: .utf8)
                request.timeoutInterval = 20
                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                return try JSONDecoder().decode(OSMResponse.self, from: data).elements
            } catch {
                if Task.isCancelled { throw error }
                lastError = error
            }
        }
        throw lastError
    }

    private func searchAppleMaps(name: String, place: String, kind: FacilityKind, chain: String) async throws -> [FoundFacility] {
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let term = typed.isEmpty ? (kind == .crossfit ? "CrossFit" : chain == "Toutes les salles" ? "salle de sport" : chain) : typed
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "\(term), \(place), France"
        request.resultTypes = .pointOfInterest
        let response = try await MKLocalSearch(request: request).start()
        try Task.checkCancellation()
        let all = response.mapItems.compactMap { item -> FoundFacility? in
            guard let title = item.name, !title.isEmpty else { return nil }
            let address = item.placemark.title ?? "Adresse à vérifier"
            let coordinates = item.placemark.coordinate
            return FoundFacility(id: "apple:\(coordinates.latitude),\(coordinates.longitude):\(title)",
                                 name: title, address: address, phone: item.phoneNumber ?? "",
                                 website: item.url, kind: kind, source: "Apple Plans")
        }
        // Apple Plans tient déjà compte du nom et de la zone. Un second filtre mot à mot
        // supprimait à tort les salles dont le nom public diffère légèrement de la recherche.
        let foldedTerm = term.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        return all.sorted { left, right in
            let leftName = left.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            let rightName = right.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            let leftMatches = leftName.contains(foldedTerm)
            let rightMatches = rightName.contains(foldedTerm)
            if leftMatches != rightMatches { return leftMatches }
            return left.name.localizedStandardCompare(right.name) == .orderedAscending
        }
    }

    private func load(name: String, place: String, kind: FacilityKind, chain: String) async {
        defer { if !Task.isCancelled { loading = false } }
        var appleError: Error?
        do {
            let found = try await searchAppleMaps(name: name, place: place, kind: kind, chain: chain)
            guard !Task.isCancelled else { return }
            if !found.isEmpty { results = found; return }
        } catch {
            if Task.isCancelled { return }
            appleError = error
        }
        do {
            guard let box = try await box(for: place) else {
                error = "Zone introuvable ou trop grande. Essaie Lille, Nord, Pas-de-Calais ou une autre ville."
                return
            }
            guard !Task.isCancelled else { return }
            let selector: String
            if kind == .crossfit { selector = "nwr[\"name\"~\"CrossFit\",i](\(box));" }
            else { selector = "nwr[\"leisure\"=\"fitness_centre\"](\(box));" }
            let query = "[out:json][timeout:18];(\(selector));out body center;"
            let items = try await loadPlaces(query: query)
            guard !Task.isCancelled else { return }
            let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            results = items.compactMap { item -> FoundFacility? in
                guard let tags = item.tags, let title = tags["name"], !title.isEmpty else { return nil }
                if kind == .crossfit && !title.localizedCaseInsensitiveContains("CrossFit") { return nil }
                if !typed.isEmpty && !title.localizedCaseInsensitiveContains(typed) { return nil }
                if kind == .gym && chain != "Toutes les salles" &&
                    !title.localizedCaseInsensitiveContains(chain) &&
                    !(tags["brand"]?.localizedCaseInsensitiveContains(chain) ?? false) { return nil }
                let street = [tags["addr:housenumber"], tags["addr:street"]].compactMap { $0 }.joined(separator: " ")
                let address = [street, tags["addr:postcode"] ?? "", tags["addr:city"] ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
                let website = tags["website"] ?? tags["contact:website"] ?? ""
                let websiteURL = URL(string: website)
                return FoundFacility(id: "\(item.type)/\(item.id)", name: title,
                                     address: address.isEmpty ? "Adresse à vérifier" : address,
                                     phone: tags["phone"] ?? tags["contact:phone"] ?? "",
                                     website: ["https", "http"].contains(websiteURL?.scheme?.lowercased() ?? "") ? websiteURL : nil,
                                     kind: kind, source: "© contributeurs OpenStreetMap (ODbL)")
            }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            if results.isEmpty { error = "Aucun résultat pour ce nom dans cette ville. Vérifie l'orthographe ou ouvre l'annuaire de l'enseigne ci-dessous." }
        } catch {
            if !Task.isCancelled {
                let cause = appleError?.localizedDescription ?? error.localizedDescription
                self.error = "Recherche en ligne indisponible (\(cause)). Vérifie la connexion et réessaie."
            }
        }
    }
}

struct OnlineFacilityDirectory: View {
    @EnvironmentObject private var business: BusinessStore
    @StateObject private var directory = FacilityDirectorySearch()
    var initialName = ""
    @State private var kind: FacilityKind
    @State private var chain = "Toutes les salles"
    @State private var name = ""
    @State private var area = ""
    @State private var selected: FoundFacility?
    @State private var importedID: UUID?
    @State private var checklistID: UUID?
    private let chains = ["Toutes les salles", "L'Orange bleue", "Fitness Park", "Basic-Fit", "Keepcool"]

    init(initialName: String = "", initialKind: FacilityKind = .gym) {
        self.initialName = initialName
        _kind = State(initialValue: initialKind)
    }

    private var officialURL: URL? {
        let address: String
        if kind == .crossfit { address = "https://www.crossfit.com/map" }
        else if kind == .gym {
            switch chain {
            case "L'Orange bleue": address = "https://www.lorangebleue.fr/"
            case "Fitness Park": address = "https://www.fitnesspark.fr/club/"
            case "Basic-Fit": address = "https://www.basic-fit.com/fr-fr/club-finder"
            case "Keepcool": address = "https://www.keepcool.fr/"
            default: return nil
            }
        } else { return nil }
        return URL(string: address)
    }

    var body: some View {
        Form {
            Section("Rechercher en ligne") {
                Picker("Catégorie", selection: $kind) {
                    ForEach(FacilityKind.allCases) { option in Text(option.rawValue).tag(option) }
                }
                if kind == .gym {
                    Picker("Enseigne", selection: $chain) {
                        ForEach(chains, id: \.self) { Text($0).tag($0) }
                    }
                }
                TextField("Nom de la box ou de la salle", text: $name).submitLabel(.search)
                    .onSubmit { directory.begin(name: name, area: area, kind: kind, chain: chain) }
                TextField("Ville ou département", text: $area).submitLabel(.search)
                    .onSubmit { directory.begin(name: name, area: area, kind: kind, chain: chain) }
                Button {
                    directory.begin(name: name, area: area, kind: kind, chain: chain)
                } label: {
                    Label("Chercher les établissements", systemImage: "magnifyingglass")
                }
                .disabled(directory.loading)
                if directory.loading { ProgressView("Recherche en cours…") }
                if directory.loading {
                    Button("Annuler la recherche") { directory.clear() }
                        .foregroundStyle(.secondary)
                }
            }
            Section("Source et vérification") {
                Text("Recherche Apple Plans avec recherche OpenStreetMap en complément. Vérifie les coordonnées avant de contacter un club.")
                    .font(.subheadline)
                if kind == .crossfit {
                    Text("Un nom contenant CrossFit ne confirme pas l'affiliation : vérifie la box sur la carte officielle.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Le bouton Ajouter à droite d’un résultat enregistre la box dans GymRenov et ouvre sa fiche. Le lien officiel sert à vérifier l’affiliation.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let officialURL {
                    Link(destination: officialURL) {
                        Label(kind == .crossfit ? "Ouvrir l'annuaire officiel CrossFit" : "Ouvrir l'annuaire de l'enseigne", systemImage: "arrow.up.right.square")
                    }
                }
                Link("Données complémentaires : © contributeurs OpenStreetMap · ODbL", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
                    .font(.caption)
            }
            if let message = directory.error {
                Section { Text(message).foregroundStyle(.secondary) }
            }
            Section("Établissements trouvés · \(directory.results.count)") {
                ForEach(directory.results) { result in
                    HStack(spacing: 12) {
                        Button { selected = result } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(result.name).font(.headline).foregroundStyle(.primary)
                                Text(result.address).font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        Button { addToGymRenov(result) } label: {
                            Label(savedFacility(for: result) == nil ? "Ajouter" : "Ouvrir", systemImage: savedFacility(for: result) == nil ? "plus.circle.fill" : "checkmark.circle.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(GymStyle.orange)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .navigationTitle("Annuaire des salles")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(name)|\(area)|\(kind.rawValue)|\(chain)") {
            guard name.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3,
                  !area.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            directory.begin(name: name, area: area, kind: kind, chain: chain)
        }
        .sheet(item: $selected) { result in
                OnlineFacilityDetail(result: result, onImport: { importedID = $0 }, onOpenChecklist: { checklistID = $0 })
                .environmentObject(business)
        }
        .navigationDestination(item: $importedID) { id in FacilityDetailView(id: id) }
        .navigationDestination(item: $checklistID) { id in FloorChecklistView(facilityID: id) }
        .onChange(of: kind) { _, _ in directory.clear() }
        .onChange(of: chain) { _, _ in directory.clear() }
        .onChange(of: name) { _, _ in directory.clear() }
        .onChange(of: area) { _, _ in directory.clear() }
        .onAppear {
            if name.isEmpty { name = initialName }
        }
    }

    private func savedFacility(for result: FoundFacility) -> Facility? {
        let name = result.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        return business.facilities.first { facility in
            guard facility.kind == result.kind,
                  facility.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) == name else { return false }
            let oldAddress = facility.address.trimmingCharacters(in: .whitespacesAndNewlines)
            let newAddress = result.address == "Adresse à vérifier" ? "" : result.address
            return oldAddress.isEmpty || newAddress.isEmpty || oldAddress.compare(newAddress, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    private func addToGymRenov(_ result: FoundFacility) {
        if let saved = savedFacility(for: result) {
            importedID = saved.id
            return
        }
        let facility = Facility(name: result.name, kind: result.kind, contact: "", phone: result.phone, email: "",
                                address: result.address == "Adresse à vérifier" ? "" : result.address,
                                notes: "Source : \(result.source). Vérifier coordonnées et affiliation éventuelle.")
        business.update(facility)
        importedID = facility.id
    }
}

struct OnlineFacilityDetail: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let result: FoundFacility
    let onImport: (UUID) -> Void
    let onOpenChecklist: (UUID) -> Void
    private var existing: Facility? {
        business.facilities.first {
            $0.name.compare(result.name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame &&
            $0.address.compare(result.address == "Adresse à vérifier" ? "" : result.address, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Établissement") {
                    LabeledContent("Nom", value: result.name)
                    LabeledContent("Catégorie", value: result.kind.rawValue)
                    LabeledContent("Source", value: result.source)
                    Text(result.address)
                    if !result.phone.isEmpty, let url = URL(string: "tel:\(result.phone.filter { $0.isNumber || $0 == "+" })") {
                        Link(result.phone, destination: url)
                    }
                    if let url = result.website { Link("Site de l'établissement", destination: url) }
                }
                Section {
                    Button(existing == nil ? "Ajouter à mes clients" : "Ouvrir la fiche déjà enregistrée") {
                        let id: UUID
                        if let existing { id = existing.id }
                        else {
                            let facility = Facility(name: result.name, kind: result.kind, contact: "", phone: result.phone, email: "", address: result.address == "Adresse à vérifier" ? "" : result.address, notes: "Source : \(result.source). Vérifier coordonnées et affiliation éventuelle.")
                            business.update(facility)
                            id = facility.id
                        }
                        dismiss()
                        onImport(id)
                    }
                    Button(existing == nil ? "Ajouter et ouvrir le suivi d’entretien" : "Ouvrir le suivi d’entretien") {
                        let id: UUID
                        if let existing { id = existing.id }
                        else {
                            let facility = Facility(name: result.name, kind: result.kind, contact: "", phone: result.phone, email: "", address: result.address == "Adresse à vérifier" ? "" : result.address, notes: "Source : \(result.source). Vérifier coordonnées et affiliation éventuelle.")
                            business.update(facility)
                            id = facility.id
                        }
                        dismiss()
                        onOpenChecklist(id)
                    }
                }
            }
            .navigationTitle(result.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
        }
    }
}

struct FacilityEditor: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let existing: Facility?
    let initialName: String
    @State private var facility = Facility(name: "", kind: .crossfit, contact: "", phone: "", email: "", address: "", notes: "")
    init(existing: Facility?, initialName: String = "") {
        self.existing = existing
        self.initialName = initialName
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Établissement") {
                    TextField("Nom de la box ou salle", text: $facility.name)
                    Picker("Type", selection: $facility.kind) { ForEach(FacilityKind.allCases) { Text($0.rawValue).tag($0) } }
                    TextField("Adresse", text: $facility.address)
                }
                Section("Contact") {
                    TextField("Nom du responsable", text: $facility.contact)
                    TextField("Téléphone", text: $facility.phone).keyboardType(.phonePad)
                    TextField("Email", text: $facility.email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                }
                Section("Notes") { TextField("Accès, horaires, consignes…", text: $facility.notes, axis: .vertical).lineLimit(3...6) }
            }
            .navigationTitle(existing == nil ? "Nouveau client" : "Modifier la fiche")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { business.update(facility); dismiss() }
                        .disabled(facility.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                if let existing { facility = existing }
                else { facility.name = initialName.trimmingCharacters(in: .whitespacesAndNewlines) }
            }
        }
    }
}

struct FacilityDetailView: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var editing = false
    @State private var addingAsset = false
    @State private var addingStrength = false
    @State private var scanningCategory: WorkCategory?
    @State private var addingOther = false
    @State private var addingVisit = false
    @State private var confirmDelete = false
    @State private var step: ClientStep = .client
    @StateObject private var billingModel: BillingModel
    @AppStorage("billing.vatRate") private var vatRate = 0.2

    init(id: UUID) {
        self.id = id
        _billingModel = StateObject(wrappedValue: BillingModel(facilityID: id))
    }
    private var facility: Facility? { business.facility(id) }
    private var assets: [ClientAsset] { business.assets.filter { $0.facilityID == id } }
    private var ergos: [ClientAsset] { assets.filter { $0.category == .erg }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending } }
    private var visits: [PlannedVisit] { business.visits.filter { $0.facilityID == id }.sorted { $0.date > $1.date } }
    private var clientList: some View {
        List {
            if let facility {
                Section("Contact") {
                    LabeledContent("Type", value: facility.kind.rawValue)
                    if !facility.contact.isEmpty { LabeledContent("Responsable", value: facility.contact) }
                    if !facility.address.isEmpty { Text(facility.address) }
                    if let url = URL(string: "tel:\(facility.phone.filter { $0.isNumber || $0 == "+" })"), !facility.phone.isEmpty {
                        Link(destination: url) { Label(facility.phone, systemImage: "phone") }
                    }
                    if let url = URL(string: "mailto:\(facility.email)"), !facility.email.isEmpty {
                        Link(destination: url) { Label(facility.email, systemImage: "envelope") }
                    }
                    if !facility.notes.isEmpty { Text(facility.notes).font(.subheadline) }
                    NavigationLink { QuoteComposerView(initialClientID: id) } label: {
                        Label("Préparer une proposition en euros", systemImage: "eurosign.circle")
                    }
                }
                Section("Suivi d’entretien de cette box / salle") {
                    NavigationLink { FacilityBoxInventoryView(facilityID: id) } label: {
                        Label("Inventaire détaillé du matériel", systemImage: "list.bullet.clipboard")
                    }
                    NavigationLink { FloorChecklistView(facilityID: id) } label: {
                        Label("Cases à cocher et comptes rendus", systemImage: "checklist.checked")
                    }
                    NavigationLink { ClientSuppliedChecklistsView(facilityID: id) } label: {
                        Label("Listes envoyées par cette salle", systemImage: "tray.and.arrow.down")
                    }
                    Text("Les brouillons et comptes rendus sont rattachés à cette fiche client.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Contrats de nettoyage") {
                    NavigationLink { ClientContractsView(facilityID: id) } label: {
                        Label("Contrat et annexe 1", systemImage: "signature")
                    }
                    Text("Un contrat personnalisé, ses versions signées et son PDF sont conservés sur cette fiche.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section {
                    if ergos.isEmpty {
                        Text("Aucun ergo enregistré. Ajoute un appareil pour suivre son état et son numéro de série.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        HStack(spacing: 15) {
                            statusCount(.ok)
                            statusCount(.watch)
                            statusCount(.repair)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 4)
                        ForEach(ergos) { asset in
                            NavigationLink { AssetDetailView(assetID: asset.id) } label: {
                                AssetInventoryRow(asset: asset)
                            }
                        }
                    }
                    Button { addingAsset = true } label: {
                        Label(facility.kind == .crossfit ? "Ajouter un ergo à cette box" : "Ajouter un ergo à cette salle", systemImage: "plus.circle.fill")
                            .foregroundStyle(GymStyle.orange)
                    }
                    Button { scanningCategory = .erg } label: {
                        Label("Scanner l’étiquette d’un ergo", systemImage: "camera.viewfinder")
                    }
                } header: {
                    Text("TABLEAU DES ERGOS · \(ergos.count)")
                } footer: {
                    Text("Une fiche par machine : modèle, référence, numéro de série et état individuel.")
                }
                Section("MACHINES DE MUSCULATION · \(assets.filter { $0.category == .strength }.count)") {
                    ForEach(assets.filter { $0.category == .strength }) { machine in
                        NavigationLink { AssetDetailView(assetID: machine.id) } label: { AssetInventoryRow(asset: machine) }
                    }
                    Button { addingStrength = true } label: { Label("Ajouter une machine", systemImage: "plus.circle.fill") }
                    Button { scanningCategory = .strength } label: { Label("Scanner l’étiquette d’une machine", systemImage: "camera.viewfinder") }
                }
                Section("Autres équipements · \(assets.filter { $0.category != .erg && $0.category != .strength }.count)") {
                    ForEach(WorkCategory.allCases.filter { $0 != .erg && $0 != .strength }) { category in
                        let group = assets.filter { $0.category == category }
                        if !group.isEmpty {
                            Text(category.rawValue).font(.caption.bold()).foregroundStyle(.secondary)
                            ForEach(group) { asset in
                                NavigationLink { AssetDetailView(assetID: asset.id) } label: {
                                    AssetInventoryRow(asset: asset)
                                }
                            }
                        }
                    }
                    Button { addingOther = true } label: { Label("Ajouter un équipement ou une zone", systemImage: "plus.circle") }
                }
                Section("Interventions · \(visits.count)") {
                    ForEach(visits) { visit in
                        NavigationLink {
                            VisitDetailView(visitID: visit.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(visit.date, format: .dateTime.weekday().day().month().year().hour().minute())
                                Text(visit.completedAt == nil ? "Programmée · \(visit.items.count) tâches" : "Terminée · \(visit.items.count) tâches")
                                    .font(.caption).foregroundStyle(visit.completedAt == nil ? Color.orange : Color.green)
                            }
                        }
                    }
                    Button { addingVisit = true } label: { Label("Programmer une intervention", systemImage: "calendar.badge.plus") }
                }
                Section {
                    Button("Supprimer la fiche, ses interventions et ses contrats", role: .destructive) { confirmDelete = true }
                }
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            StepHeader(step: $step, subtitles: stepSubtitles)
            Group {
                switch step {
                case .client: clientList
                case .quote: ClientBillingView(facilityID: id, model: billingModel, mode: .quote,
                                               onEditQuote: { withAnimation(.snappy) { step = .quote } })
                case .intervention:
                    InterventionStepView(facilityID: id, model: billingModel, onInvoice: { withAnimation(.snappy) { step = .send } })
                case .send: ClientBillingView(facilityID: id, model: billingModel, mode: .send,
                                              onEditQuote: { withAnimation(.snappy) { step = .quote } })
                case .windows: WindowsBillingView(facilityID: id, model: billingModel)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .background(GymStyle.background)
        .safeAreaInset(edge: .bottom, spacing: 0) { monitor }
        .navigationTitle(facility?.name ?? "Client")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Modifier") { editing = true }.disabled(facility == nil) }
        .sheet(isPresented: $editing) { if let facility { FacilityEditor(existing: facility) } }
        .sheet(isPresented: $addingAsset) { AssetEditor(facilityID: id, existing: nil) }
        .sheet(isPresented: $addingStrength) { AssetEditor(facilityID: id, existing: nil, initialCategory: .strength) }
        .sheet(item: $scanningCategory) { category in
            AssetEditor(facilityID: id, existing: nil, initialCategory: category, openScanner: true)
        }
        .sheet(isPresented: $addingOther) { AssetEditor(facilityID: id, existing: nil, initialCategory: .other) }
        .sheet(isPresented: $addingVisit) { VisitEditor(facilityID: id, existing: nil) }
        .confirmationDialog("Supprimer définitivement ce client, ses contrats signés, ses PDF, son inventaire et ses interventions ? Exporter une sauvegarde avant si nécessaire.", isPresented: $confirmDelete) {
            Button("Supprimer", role: .destructive) { business.deleteFacility(id); dismiss() }
        }
    }

    private var billingTotals: BillingTotals {
        BillingCalculator.compute(billingModel.billing, groups: BillingCalculator.groups(for: billingModel.billing), vatRate: vatRate)
    }

    private var stepSubtitles: [ClientStep: String] {
        let billing = billingModel.billing
        return [
            .client: billing.qontoClientID != nil ? "lié à Qonto" : "fiche",
            .quote: billing.offer.rawValue,
            .intervention: "\(visits.count) interv.",
            .send: billing.quoteNumber ?? "PDF, Qonto",
            .windows: billing.windows.quoteNumber ?? "nettoyage"
        ]
    }

    private var monitor: some View {
        let billing = billingModel.billing
        if step == .windows {
            let windowsTotals = WindowsCalculator.compute(billing.windows,
                                                          company: UserDefaults.standard.string(forKey: "windows.companyName") ?? WindowsCalculator.defaultCompany,
                                                          prefix: true, vatRate: vatRate)
            return MonitorBar(label: "Total HT · Vitres",
                              value: windowsTotals.ht.formatted(.currency(code: "EUR")),
                              detail: billing.windows.frequency.rawValue + "\n" + windowsTotals.ttc.formatted(.currency(code: "EUR")) + " TTC")
        }
        let totals = billingTotals
        let count = BillingCalculator.groups(for: billing).reduce(0) { $0 + $1.count }
        let monthly = billing.offer == .monthly
        let detail: String
        if step == .intervention {
            let ok = ergos.filter { $0.condition == .ok }.count
            let watch = ergos.filter { $0.condition == .watch }.count
            let bad = ergos.filter { $0.condition == .repair || $0.condition == .faulty }.count
            detail = "\(ok) OK\n\(watch) à surveiller · \(bad) anomalie\(bad > 1 ? "s" : "")"
        } else if monthly {
            detail = "\(count) ergo\(count > 1 ? "s" : "")\n" + (totals.ht * Double(billing.commitmentMonths)).formatted(.currency(code: "EUR")) + " / \(billing.commitmentMonths) mois"
        } else {
            detail = "\(count) ergo\(count > 1 ? "s" : "")\n" + totals.ttc.formatted(.currency(code: "EUR")) + " TTC"
        }
        return MonitorBar(
            label: (monthly ? "Par mois HT" : "Total HT") + " · " + billing.offer.rawValue,
            value: totals.ht.formatted(.currency(code: "EUR")),
            detail: detail,
            actionTitle: step.next == nil ? nil : step.nextTitle,
            action: { if let next = step.next { withAnimation(.snappy) { step = next } } })
    }

    private func statusCount(_ status: EquipmentCondition) -> some View {
        let count = ergos.filter {
            $0.quantity == 1 && ($0.condition == status || (status == .repair && $0.condition == .faulty))
        }.count
        return HStack(spacing: 5) {
            Circle().fill(status.color).frame(width: 8, height: 8)
            Text("\(count) \(status == .repair ? "Anomalies" : status.rawValue)")
                .font(.caption2.weight(.semibold))
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(status.color)
    }
}

struct SoloInventoryView: View {
    @EnvironmentObject private var business: BusinessStore
    @State private var scanning: WorkCategory?
    @State private var selectedAsset: ClientAsset?
    @State private var deletingAsset: ClientAsset?
    @State private var confirmAssetDeletion = false
    private var machines: [ClientAsset] {
        business.assets.filter { $0.facilityID == BusinessStore.soloID }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    var body: some View {
        List {
            Section("Scanner sans fiche client") {
                Button { scanning = .erg } label: { Label("Scanner un ergo ou appareil cardio", systemImage: "camera.viewfinder") }
                Button { scanning = .strength } label: { Label("Scanner une machine de musculation", systemImage: "camera.viewfinder") }
                Text("L’appareil reste dans cet inventaire jusqu’à son attribution à une salle.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Machines sans client · \(machines.count)") {
                ForEach(machines) { asset in
                    NavigationLink { AssetDetailView(assetID: asset.id) } label: { AssetInventoryRow(asset: asset) }
                        .swipeActions {
                            Button(role: .destructive) { deletingAsset = asset; confirmAssetDeletion = true } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                    Button("Attribuer \(asset.name) à un client") { selectedAsset = asset }
                        .font(.caption).foregroundStyle(GymStyle.orange)
                }
            }
        }
        .navigationTitle("Scanner en solo")
        .sheet(item: $scanning) { category in
            AssetEditor(facilityID: BusinessStore.soloID, existing: nil, initialCategory: category, openScanner: true)
        }
        .sheet(item: $selectedAsset) { asset in
            NavigationStack {
                List {
                    ForEach(business.facilities.sorted { $0.name < $1.name }) { facility in
                        Button(facility.name) {
                            var assigned = asset
                            assigned.facilityID = facility.id
                            business.update(assigned)
                            selectedAsset = nil
                        }
                    }
                    if business.facilities.isEmpty { Text("Ajoute d’abord une salle dans Clients.") }
                }
                .navigationTitle("Attribuer la machine")
                .toolbar { Button("Annuler") { selectedAsset = nil } }
            }
        }
        .confirmationDialog("Supprimer cette machine et la photo de son étiquette ?", isPresented: $confirmAssetDeletion) {
            Button("Supprimer la machine", role: .destructive) {
                if let deletingAsset { business.deleteAsset(deletingAsset.id) }
                deletingAsset = nil
            }
            Button("Annuler", role: .cancel) { deletingAsset = nil }
        }
    }
}

struct AssetInventoryRow: View {
    let asset: ClientAsset
    var body: some View {
        let groupedErgos = (asset.category == .erg || asset.category == .strength) && asset.quantity > 1
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: groupedErgos ? "square.on.square" : (asset.condition?.symbol ?? "questionmark.circle.fill"))
                .font(.title2).foregroundStyle(groupedErgos ? Color.gray : (asset.condition?.color ?? Color.gray))
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(asset.quantity > 1 ? "\(asset.quantity) × \(asset.name)" : asset.name).font(.headline)
                Text([asset.brand, asset.model].filter { !$0.isEmpty && $0 != asset.name }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                let ids = [asset.reference.map { "Réf. \($0)" },
                           asset.serial.isEmpty ? nil : "Série \(asset.serial)"].compactMap { $0 }
                if !ids.isEmpty { Text(ids.joined(separator: " · ")).font(.caption2).foregroundStyle(.secondary) }
                Text(groupedErgos ? "Groupe à séparer pour un suivi individuel" : (asset.condition?.rawValue ?? "État à renseigner"))
                    .font(.caption.bold()).foregroundStyle(groupedErgos ? Color.gray : (asset.condition?.color ?? Color.gray))
                if !groupedErgos && asset.condition == .watch, let note = asset.conditionNote, !note.isEmpty {
                    Text(note).font(.caption).foregroundStyle(.orange).lineLimit(2)
                }
                if !groupedErgos && asset.condition == .repair, let part = asset.replacementPart, !part.isEmpty {
                    Text("À remplacer : \(part)").font(.caption).foregroundStyle(.red).lineLimit(2)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private enum MachineTab: String, CaseIterable {
    case fiche = "Fiche", entretien = "Entretien", tarif = "Tarif", documents = "Documents"
}

struct AssetDetailView: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let assetID: UUID
    @State private var editing = false
    @State private var scanning = false
    @State private var confirmDelete = false
    @State private var tab: MachineTab = .fiche
    @State private var tariffToEdit: TariffItem?
    @State private var tariffRevision = 0
    private var asset: ClientAsset? { business.asset(assetID) }
    private func tariffs(for asset: ClientAsset) -> [TariffItem] {
        // La fiche ne propose que les prix liés au modèle confirmé, jamais un tarif générique voisin.
        guard !asset.model.isEmpty || !asset.name.isEmpty else { return [] }
        let label = "\(asset.brand) · \(asset.model)"
        return TariffCatalog.load().filter {
            $0.equipment == label || $0.equipment == asset.model || $0.equipment == asset.name
        }
    }
    var body: some View {
        Form {
            if let asset {
                Section {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(asset.brand.isEmpty ? asset.name : "\(asset.brand) · \(asset.model)")
                            .font(.title3.bold())
                        Text(business.facility(asset.facilityID)?.name ?? "Inventaire solo")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Label(asset.condition?.rawValue ?? "État à renseigner",
                              systemImage: asset.condition?.symbol ?? "questionmark.circle")
                            .font(.caption.bold()).foregroundStyle(asset.condition?.color ?? .gray)
                    }
                    HStack {
                        Button { scanning = true } label: { Label("Scanner l’étiquette", systemImage: "camera.viewfinder") }
                        Spacer()
                        Button("Modifier") { editing = true }
                    }
                }
                Section {
                    Picker("Rubrique", selection: $tab) {
                        ForEach(MachineTab.allCases, id: \.self) { value in
                            Text(value.rawValue).tag(value)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                if tab == .fiche {
                Section("Identification de l’appareil") {
                    if let photo = business.labelPhoto(for: asset.id), let image = UIImage(data: photo) {
                        Image(uiImage: image).resizable().scaledToFit()
                            .frame(maxWidth: .infinity).frame(maxHeight: 280)
                            .accessibilityLabel("Étiquette photographiée de cet appareil")
                    }
                    LabeledContent("Catégorie", value: asset.category.rawValue)
                    LabeledContent("Quantité", value: "\(asset.quantity)")
                    if !asset.brand.isEmpty { LabeledContent("Marque", value: asset.brand) }
                    if !asset.model.isEmpty { LabeledContent("Modèle", value: asset.model) }
                    if let reference = asset.reference, !reference.isEmpty { LabeledContent("Référence produit", value: reference) }
                    if !asset.serial.isEmpty { LabeledContent("Numéro de série", value: asset.serial) }
                    if !asset.notes.isEmpty { Text(asset.notes) }
                }
                }
                if tab == .documents && (asset.category == .erg || asset.category == .strength) {
                    MachineIdentificationView(asset: asset, scanned: business.labelPhoto(for: asset.id) != nil)
                    MachineDocumentsView(brand: asset.brand, model: asset.model,
                                         category: asset.category, customURL: asset.documentationURL,
                                         scannedCode: asset.scannedCode)
                }
                if tab == .documents {
                    SparePartsSection(brand: asset.brand, model: asset.model, category: asset.category)
                }
                if tab == .tarif && (asset.category == .erg || asset.category == .strength) {
                    Section("Grille tarifaire · euros HT") {
                        if tariffs(for: asset).isEmpty {
                            Text("Aucun tarif pour ce modèle. Ajoute une ligne à la grille tarifaire.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        ForEach(tariffs(for: asset)) { tariff in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(tariff.service).font(.subheadline)
                                    Text("Par \(tariff.unit)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(tariff.laborHT + tariff.partsHT == 0
                                     ? "Sur devis"
                                     : (tariff.laborHT + tariff.partsHT).formatted(.currency(code: "EUR")) + " HT")
                                    .font(.subheadline)
                            }
                            Button("Modifier ce tarif") { tariffToEdit = tariff }
                                .font(.caption)
                            NavigationLink("Préparer un devis avec ce tarif") {
                                QuoteComposerView(initialClientID: asset.facilityID, initialTariff: tariff)
                            }
                            .font(.caption)
                        }
                        NavigationLink("Voir et gérer toute la grille") { TariffListView() }
                        NavigationLink("Préparer un devis pour ce client") {
                            QuoteComposerView(initialClientID: asset.facilityID)
                        }
                    }
                    .id(tariffRevision)
                }
                if tab == .fiche {
                Section("État de l’appareil") {
                    if (asset.category == .erg || asset.category == .strength) && asset.quantity > 1 {
                        Text("État collectif provisoire : sépare ce groupe pour suivre chaque machine séparément.")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    Label(asset.condition?.rawValue ?? "État à renseigner", systemImage: asset.condition?.symbol ?? "questionmark.circle")
                        .font(.headline).foregroundStyle(asset.condition?.color ?? .gray)
                    if asset.condition == .ok { Text("Appareil OK").font(.subheadline) }
                    if let note = asset.conditionNote, !note.isEmpty { Text(note).font(.subheadline) }
                    if asset.condition == .repair, let part = asset.replacementPart, !part.isEmpty {
                        LabeledContent("Pièce à remplacer", value: part)
                    }
                }
                }
                if tab == .entretien && (asset.category == .erg || asset.category == .strength) {
                    let parts = asset.components ?? (asset.category == .erg ? ErgParts.initial(model: asset.model) : StrengthMachineCatalog.names(for: asset.name).map { ErgComponent(name: $0) })
                    Section("Contrôle des pièces · \(parts.filter { $0.state != .unchecked }.count)/\(parts.count)") {
                        ForEach(parts) { part in
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(part.name).font(.subheadline.bold())
                                    if !part.note.isEmpty { Text(part.note).font(.caption).foregroundStyle(.secondary) }
                                    if !part.partReference.isEmpty { Text("Référence : \(part.partReference)").font(.caption) }
                                }
                                Spacer()
                                Text(part.state.rawValue).font(.caption.bold()).foregroundStyle(part.state.color)
                            }
                        }
                        Button("Renseigner les contrôles") { editing = true }
                    }
                }
                if tab == .entretien && asset.category == .erg {
                    Section("Actions réalisées pour ce numéro de série") {
                        if let date = asset.maintenanceUpdatedAt {
                            LabeledContent("Mise à jour", value: date.formatted(date: .abbreviated, time: .shortened))
                        }
                        ForEach((asset.maintenanceTasks ?? ErgMaintenanceCatalog.tasks(model: asset.model, brand: asset.brand)).sorted { $0.priority == $1.priority ? $0.title < $1.title : $0.priority == .principal }) { task in
                            VStack(alignment: .leading, spacing: 3) {
                                Label(task.title, systemImage: task.done ? "checkmark.circle.fill" : "circle")
                                    .font(.subheadline).foregroundStyle(task.done ? Color.green : Color.gray)
                                HStack {
                                    Text(task.priority.rawValue).font(.caption2).foregroundStyle(.secondary)
                                    if !task.note.isEmpty { Text("· \(task.note)").font(.caption).foregroundStyle(.secondary) }
                                }
                            }
                        }
                        Button("Renseigner les actions de ce passage") { editing = true }
                    }
                }
                if tab == .fiche && asset.category == .erg {
                    Section("Console et mesures") {
                        if let console = asset.consoleModel, !console.isEmpty { LabeledContent("Console", value: console) }
                        if let battery = asset.batteryLevel, !battery.isEmpty { LabeledContent("Batterie", value: battery) }
                        if let firmware = asset.firmwareVersion, !firmware.isEmpty { LabeledContent("Micrologiciel", value: firmware) }
                        if let usage = asset.usageReading, !usage.isEmpty { LabeledContent("Compteur", value: usage) }
                        if let drag = asset.dragReading, !drag.isEmpty { LabeledContent("Résistance mesurée", value: drag) }
                        if let console = asset.consoleModel,
                           let guide = ConsoleCatalog.guides.first(where: { $0.id == console }) {
                            NavigationLink { ConsoleGuideView(guide: guide) } label: { Label("Guide de cette console", systemImage: "display") }
                        }
                    }
                }
                if tab == .fiche && (asset.category == .erg || asset.category == .strength) {
                    Section {
                        if asset.quantity > 1 {
                            Text("Cette ancienne fiche regroupe plusieurs appareils. Sépare-les pour attribuer un état et un numéro de série à chacun.")
                                .font(.caption).foregroundStyle(.secondary)
                            Button("Créer une fiche par appareil") { splitGroupedMachines(asset) }
                        } else {
                            Button("Ajouter un autre exemplaire de ce modèle") {
                                var another = asset
                                another.id = UUID()
                                another.serial = ""
                                another.condition = nil
                                another.conditionNote = nil
                                another.replacementPart = nil
                                another.components = another.components?.map { part in
                                    var fresh = part
                                    fresh.id = UUID()
                                    fresh.state = .unchecked
                                    fresh.note = ""
                                    fresh.partReference = ""
                                    return fresh
                                }
                                another.batteryLevel = nil
                                another.firmwareVersion = nil
                                another.usageReading = nil
                                another.dragReading = nil
                                business.update(another)
                            }
                        }
                    }
                }
                if tab == .fiche {
                    Section { Button("Supprimer cette machine", role: .destructive) { confirmDelete = true } }
                }
            }
        }
        .navigationTitle(asset?.name ?? "Équipement")
        .toolbar { Button("Modifier") { editing = true }.disabled(asset == nil) }
        .sheet(isPresented: $editing) { if let asset { AssetEditor(facilityID: asset.facilityID, existing: asset) } }
        .sheet(isPresented: $scanning) {
            if let asset { AssetEditor(facilityID: asset.facilityID, existing: asset, openScanner: true) }
        }
        .sheet(item: $tariffToEdit) { item in
            TariffEditor(item: item, onSave: { updated in
                var all = TariffCatalog.load()
                if let index = all.firstIndex(where: { $0.id == updated.id }) {
                    all[index] = updated
                    TariffCatalog.save(all)
                    tariffRevision += 1
                }
            }, onDelete: {
                TariffCatalog.save(TariffCatalog.load().filter { $0.id != item.id })
                tariffRevision += 1
                tariffToEdit = nil
            })
        }
        .confirmationDialog("Supprimer cet élément de l'inventaire ?", isPresented: $confirmDelete) {
            Button("Supprimer", role: .destructive) { business.deleteAsset(assetID); dismiss() }
        }
    }

    private func splitGroupedMachines(_ asset: ClientAsset) {
        guard asset.quantity > 1 else { return }
        var first = asset
        first.quantity = 1
        business.update(first)
        for _ in 1..<asset.quantity {
            var copy = first
            copy.id = UUID()
            copy.serial = ""
            copy.condition = nil
            copy.conditionNote = nil
            copy.replacementPart = nil
            copy.components = copy.components?.map { part in
                var fresh = part
                fresh.id = UUID()
                fresh.state = .unchecked
                fresh.note = ""
                fresh.partReference = ""
                return fresh
            }
            copy.batteryLevel = nil
            copy.firmwareVersion = nil
            copy.usageReading = nil
            copy.dragReading = nil
            business.update(copy)
        }
    }
}

struct AssetEditor: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let facilityID: UUID
    let existing: ClientAsset?
    let openScanner: Bool
    @State private var asset: ClientAsset
    @State private var selectedModelID: String
    @State private var selectedMachineType: String
    @State private var customModels = ErgCatalog.loadCustomModels()
    @State private var addingCatalogModel = false
    @State private var newBrand = ""
    @State private var newModel = ""
    @State private var deletingCustomModel: ErgCatalogItem?
    @State private var confirmModelDeletion = false
    @State private var components: [ErgComponent]
    @State private var maintenanceTasks: [ErgMaintenanceTask]
    @State private var newMaintenanceTask = ""
    @State private var labelImage: Data?
    @State private var photoChanged = false
    @State private var photoItem: PhotosPickerItem?
    @State private var takingPhoto = false
    @State private var scannerOpened = false
    @State private var readingPhoto = false
    @State private var recognizedText = ""
    @State private var barcodeText = ""
    @State private var recognitionMessage = ""
    @State private var photoError: String?
    @State private var newPartName = ""
    private var availableModels: [ErgCatalogItem] { ErgCatalog.models + customModels }
    init(facilityID: UUID, existing: ClientAsset?, initialCategory: WorkCategory = .erg, openScanner: Bool = false) {
        self.facilityID = facilityID
        self.existing = existing
        self.openScanner = openScanner
        _asset = State(initialValue: existing ?? ClientAsset(facilityID: facilityID, category: initialCategory, name: "", brand: "", model: "", serial: "", quantity: 1, notes: ""))
        let initialComponents: [ErgComponent]
        if let saved = existing?.components { initialComponents = saved }
        else if (existing?.category ?? initialCategory) == .strength {
            initialComponents = StrengthMachineCatalog.names(for: existing?.name ?? "Poulie").map { ErgComponent(name: $0) }
        } else { initialComponents = ErgParts.initial(model: existing?.model ?? "RowErg") }
        _components = State(initialValue: initialComponents)
        _maintenanceTasks = State(initialValue: existing?.maintenanceTasks ?? ErgMaintenanceCatalog.tasks(model: existing?.model ?? "RowErg", brand: existing?.brand ?? ""))
        _labelImage = State(initialValue: nil)
        _selectedMachineType = State(initialValue: StrengthMachineCatalog.types.contains(existing?.name ?? "") ? (existing?.name ?? "") : "")
        let matchingID = existing.flatMap { asset in
            (ErgCatalog.models + ErgCatalog.loadCustomModels()).first {
                $0.brand == asset.brand && $0.model == asset.model
            }?.id
        }
        _selectedModelID = State(initialValue: matchingID ?? "")
    }
    var body: some View {
        NavigationStack {
            Form {
                if existing == nil, let facility = business.facility(facilityID) {
                    Section {
                        Label("Machine enregistrée chez : \(facility.name)", systemImage: "building.2.fill")
                            .font(.subheadline.bold())
                    }
                }
                Section("Type et modèle") {
                    Picker("Catégorie", selection: $asset.category) {
                        ForEach(WorkCategory.allCases) { Text($0.rawValue).tag($0) }
                    }
                    if asset.category == .erg {
                        Picker("Choisir un ergo", selection: $selectedModelID) {
                            Text("Autre modèle / saisie libre").tag("")
                            ForEach(ErgCatalog.families, id: \.self) { family in
                                Section(family) {
                                    ForEach(availableModels.filter { $0.family == family }) { item in
                                        Text(item.label).tag(item.id)
                                    }
                                }
                            }
                        }
                        Button(addingCatalogModel ? "Masquer l’ajout de modèle" : "Ajouter un modèle au catalogue") {
                            addingCatalogModel.toggle()
                        }
                        if addingCatalogModel {
                            TextField("Marque du nouvel appareil", text: $newBrand)
                            TextField("Nom exact du modèle", text: $newModel)
                            Button("Enregistrer ce modèle dans le catalogue") { addCatalogModel() }
                                .disabled(newBrand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                          newModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            Text("Le modèle sera réutilisable pour toutes tes box et salles sur cet iPhone.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if !customModels.isEmpty {
                            DisclosureGroup("Gérer mes modèles ajoutés · \(customModels.count)") {
                                ForEach(customModels) { model in
                                    HStack {
                                        Text(model.label).font(.subheadline)
                                        Spacer()
                                        Button(role: .destructive) {
                                            deletingCustomModel = model
                                            confirmModelDeletion = true
                                        } label: { Label("Supprimer", systemImage: "trash") }
                                            .labelStyle(.iconOnly)
                                            .buttonStyle(.borderless)
                                    }
                                }
                                Text("Supprimer un modèle du catalogue ne supprime pas les machines déjà enregistrées chez les clients.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Text("Une fiche par appareil : ajoute séparément chaque rameur, SkiErg ou vélo.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if asset.category == .strength {
                        Picker("Type de machine", selection: $selectedMachineType) {
                            Text("À identifier / saisie libre").tag("")
                            ForEach(StrengthMachineCatalog.types, id: \.self) { Text($0).tag($0) }
                        }
                        Text("Choisis le type puis relève la marque et le modèle exact sur l’étiquette.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    TextField(asset.category == .erg || asset.category == .strength ? "Nom de cette machine" : "Nom : barre, dalles, zone…", text: $asset.name)
                    if (asset.category != .erg && asset.category != .strength) || asset.quantity > 1 {
                        Stepper("Quantité : \(asset.quantity)", value: $asset.quantity, in: 1...1000)
                        if (asset.category == .erg || asset.category == .strength) && asset.quantity > 1 {
                            Text("Plusieurs appareils sur cette ancienne fiche. Utilise « Créer une fiche par appareil » après enregistrement.")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                    TextField("Marque", text: $asset.brand)
                    TextField("Modèle", text: $asset.model)
                }
                Section("Identification") {
                    if asset.category == .erg || asset.category == .strength {
                        if let labelImage, let picture = UIImage(data: labelImage) {
                            Image(uiImage: picture).resizable().scaledToFit()
                                .frame(maxWidth: .infinity).frame(maxHeight: 240)
                                .accessibilityLabel("Photo de l’étiquette de cet appareil")
                        }
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button { takingPhoto = true } label: {
                                Label("Photographier l’étiquette", systemImage: "camera.fill")
                            }
                        }
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Choisir une photo existante", systemImage: "photo.on.rectangle")
                        }
                        if readingPhoto { ProgressView("Lecture de l’étiquette…") }
                        if let photoError { Text(photoError).font(.caption).foregroundStyle(.red) }
                        if !recognitionMessage.isEmpty { Text(recognitionMessage).font(.caption).foregroundStyle(GymStyle.orange) }
                        if !recognizedText.isEmpty {
                            DisclosureGroup("Texte lu sur l’étiquette · à vérifier") {
                                Text(recognizedText).font(.caption).textSelection(.enabled)
                            }
                        }
                        if !barcodeText.isEmpty {
                            LabeledContent("Code-barres / QR lu", value: barcodeText)
                                .font(.caption).textSelection(.enabled)
                        }
                        Text("La photo reste sur la fiche et dans les sauvegardes. Vérifie les champs : la lecture automatique peut confondre un numéro de machine et celui de la console.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    TextField("Référence du produit / du modèle", text: Binding(
                        get: { asset.reference ?? "" }, set: { asset.reference = $0 }
                    ))
                    TextField("Numéro de série de cet appareil", text: $asset.serial)
                        .textInputAutocapitalization(.characters)
                    Text("La référence du modèle et le numéro de série de la machine sont deux informations différentes.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if asset.category == .erg || asset.category == .strength {
                    MachineIdentificationView(asset: asset, scanned: labelImage != nil)
                    MachineDocumentsView(brand: asset.brand, model: asset.model,
                                         category: asset.category, customURL: asset.documentationURL,
                                         scannedCode: asset.scannedCode)
                    Section("Notice propre à cet appareil") {
                        TextField("Lien HTTPS de la notice (facultatif)", text: Binding(
                            get: { asset.documentationURL ?? "" }, set: { asset.documentationURL = $0 }
                        ))
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        if let value = asset.documentationURL, !value.isEmpty,
                           !isValidDocumentationURL(value) {
                            Text("Utilise une adresse HTTPS complète pour enregistrer cette notice.")
                                .font(.caption).foregroundStyle(.orange)
                        }
                        Text("Tu peux enregistrer un lien de notice supplémentaire sans faire de mise à jour de l’application.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("État et suivi") {
                    Picker("État de la machine", selection: $asset.condition) {
                        Text("À contrôler").tag(nil as EquipmentCondition?)
                        ForEach(EquipmentCondition.allCases) { condition in
                            Label(condition.rawValue, systemImage: condition.symbol)
                                .tag(Optional(condition))
                        }
                    }
                    if let condition = asset.condition {
                        Label(condition.rawValue, systemImage: condition.symbol)
                            .font(.headline).foregroundStyle(condition.color)
                    }
                    if asset.condition == .watch {
                        TextField("À surveiller : symptôme, contrôle à prévoir…", text: Binding(
                            get: { asset.conditionNote ?? "" }, set: { asset.conditionNote = $0 }
                        ), axis: .vertical).lineLimit(2...4)
                        if (asset.conditionNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("Décris ce qu’il faut surveiller pour enregistrer l’état orange.")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    } else if asset.condition == .repair {
                        TextField("Pièce à remplacer (obligatoire)", text: Binding(
                            get: { asset.replacementPart ?? "" }, set: { asset.replacementPart = $0 }
                        ))
                        TextField("Panne constatée / précision", text: Binding(
                            get: { asset.conditionNote ?? "" }, set: { asset.conditionNote = $0 }
                        ), axis: .vertical).lineLimit(2...4)
                        if (asset.replacementPart ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text("Indique la pièce à changer pour enregistrer l’état rouge.")
                                .font(.caption).foregroundStyle(.red)
                        }
                    } else if asset.condition == .ok {
                        Text("Appareil OK · indicateur vert").font(.caption).foregroundStyle(.green)
                    } else if asset.condition == .faulty {
                        TextField("Anomalie constatée", text: Binding(
                            get: { asset.conditionNote ?? "" }, set: { asset.conditionNote = $0 }
                        ), axis: .vertical).lineLimit(1...3)
                    }
                    TextField("Autres remarques", text: $asset.notes, axis: .vertical).lineLimit(2...5)
                }
                if asset.category == .erg {
                    Section("Actions de ce passage · \(maintenanceTasks.filter(\.done).count)/\(maintenanceTasks.count) faites") {
                        Text("Chaque fiche correspond à un ergomètre et à son numéro de série. Coche uniquement ce que tu as réellement contrôlé ou réalisé.")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach($maintenanceTasks) { $task in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(task.priority.rawValue.uppercased())
                                        .font(.caption2.bold()).foregroundStyle(task.priority == .principal ? GymStyle.orange : .secondary)
                                    Spacer()
                                    Button(role: .destructive) {
                                        maintenanceTasks.removeAll { $0.id == task.id }
                                    } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                                }
                                Toggle(task.title, isOn: $task.done).tint(GymStyle.orange)
                                if task.done || !task.note.isEmpty {
                                    TextField("Produit utilisé, résultat ou précision", text: $task.note, axis: .vertical).lineLimit(1...3)
                                }
                            }.padding(.vertical, 3)
                        }
                        TextField("Ajouter une action ou un point spécifique", text: $newMaintenanceTask)
                        Button("Ajouter ce point") { addMaintenanceTask() }
                            .disabled(newMaintenanceTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Text("Pour le RowErg Concept2 : la notice prévoit le nettoyage du rail et des roulettes, pas leur graissage. La chaîne se lubrifie selon le compteur et la notice, avec l’huile autorisée.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if asset.category == .erg {
                    Section("Console et diagnostics") {
                        Picker("Type de console", selection: Binding(
                            get: { asset.consoleModel ?? "" }, set: { asset.consoleModel = $0 }
                        )) {
                            Text("À identifier").tag("")
                            ForEach(ConsoleCatalog.guides) { guide in Text(guide.title).tag(guide.id) }
                        }
                        TextField("Batterie : valeur et unité affichées", text: Binding(
                            get: { asset.batteryLevel ?? "" }, set: { asset.batteryLevel = $0 }
                        ))
                        TextField("Version logicielle", text: Binding(
                            get: { asset.firmwareVersion ?? "" }, set: { asset.firmwareVersion = $0 }
                        ))
                        TextField("Compteur d’utilisation / mètres", text: Binding(
                            get: { asset.usageReading ?? "" }, set: { asset.usageReading = $0 }
                        ))
                        TextField("Drag factor / autre mesure", text: Binding(
                            get: { asset.dragReading ?? "" }, set: { asset.dragReading = $0 }
                        ))
                        if let guide = ConsoleCatalog.guides.first(where: { $0.id == (asset.consoleModel ?? "") }) {
                            NavigationLink { ConsoleGuideView(guide: guide) } label: {
                                Label("Voir les boutons et parcours de la console", systemImage: "display")
                            }
                        }
                        Text("Note exactement la valeur vue à l’écran et la date de contrôle dans les remarques.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if asset.category == .erg || asset.category == .strength {
                    Section {
                        Text("Contrôle individuel · \(components.filter { $0.state != .unchecked }.count)/\(components.count) pièces examinées")
                            .font(.subheadline).foregroundStyle(.secondary)
                        ForEach($components) { $component in
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    Text(component.name).font(.headline)
                                    Spacer()
                                    Text((component.priority ?? ErgParts.priority(model: asset.model, component: component.name)).rawValue)
                                        .font(.caption2.bold())
                                        .foregroundStyle((component.priority ?? ErgParts.priority(model: asset.model, component: component.name)) == .principal ? GymStyle.orange : .secondary)
                                }
                                Picker("État", selection: $component.state) {
                                    ForEach(PartCondition.allCases) { state in Text(state.rawValue).tag(state) }
                                }
                                .tint(component.state.color)
                                if component.state != .ok && component.state != .unchecked {
                                    TextField("Observation", text: $component.note, axis: .vertical).lineLimit(1...3)
                                }
                                if component.state == .replace {
                                    TextField("Référence exacte de la pièce (si connue)", text: $component.partReference)
                                }
                                Button(role: .destructive) {
                                    let id = component.id
                                    components.removeAll { $0.id == id }
                                } label: { Label("Retirer ce contrôle", systemImage: "trash") }
                                    .font(.caption)
                                    .buttonStyle(.borderless)
                            }.padding(.vertical, 4)
                        }
                        .onDelete { components.remove(atOffsets: $0) }
                        TextField("Ajouter une pièce / un contrôle", text: $newPartName)
                        Button("Ajouter cette pièce") {
                            let name = newPartName.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !name.isEmpty { components.append(ErgComponent(name: name)); newPartName = "" }
                        }.disabled(newPartName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Button("Ajouter les contrôles suggérés pour ce modèle") { mergeSuggestedParts() }
                        Text("Ces noms servent à l’inspection. Vérifie la référence de commande dans la nomenclature du fabricant selon le numéro de série.")
                            .font(.caption).foregroundStyle(.secondary)
                    } header: { Text("Pièces et points de contrôle") }
                }
            }
            .navigationTitle(existing == nil ? "Ajouter à l'inventaire" : "Modifier l'équipement")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { saveAsset() }
                        .disabled(!canSave || readingPhoto)
                }
            }
            .onChange(of: selectedModelID) { _, id in
                guard let item = availableModels.first(where: { $0.id == id }) else { return }
                asset.category = .erg
                asset.name = item.model
                asset.brand = item.brand
                asset.model = item.model
                if existing == nil { asset.quantity = 1 }
                if asset.consoleModel == nil || asset.consoleModel == "" {
                    asset.consoleModel = item.brand.contains("Concept") && !["Model D", "Model E", "SkiErg 1"].contains(item.model) ? "pm5" : ""
                }
                if existing == nil && components.allSatisfy({ $0.state == .unchecked }) {
                    components = ErgParts.initial(model: item.model)
                } else { mergeSuggestedParts() }
                if existing == nil || existing?.model != item.model || existing?.brand != item.brand {
                    maintenanceTasks = ErgMaintenanceCatalog.tasks(model: item.model, brand: item.brand)
                }
            }
            .onChange(of: selectedMachineType) { _, type in
                guard !type.isEmpty else { return }
                asset.category = .strength
                if existing == nil { asset.name = type; asset.quantity = 1 }
                if existing == nil && components.allSatisfy({ $0.state == .unchecked }) {
                    components = StrengthMachineCatalog.names(for: type).map { ErgComponent(name: $0) }
                } else { mergeSuggestedParts() }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        processLabelPhoto(data)
                    } else { photoError = "Impossible de charger la photo choisie." }
                }
            }
            .sheet(isPresented: $takingPhoto) {
                LabelCamera { image in
                    if let data = image.jpegData(compressionQuality: 0.85) { processLabelPhoto(data) }
                }
            }
            .onAppear {
                if let existing, labelImage == nil { labelImage = business.labelPhoto(for: existing.id) }
                if openScanner && !scannerOpened && UIImagePickerController.isSourceTypeAvailable(.camera) {
                    scannerOpened = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { takingPhoto = true }
                }
            }
            .onChange(of: asset.condition) { _, condition in
                if condition == .ok {
                    asset.conditionNote = nil
                    asset.replacementPart = nil
                } else if condition == .watch {
                    asset.replacementPart = nil
                } else if condition == .faulty {
                    asset.replacementPart = nil
                }
            }
            .onChange(of: components.map(\.state)) { _, _ in refreshOverallCondition() }
            .confirmationDialog("Supprimer ce modèle du catalogue ?", isPresented: $confirmModelDeletion) {
                Button("Supprimer le modèle", role: .destructive) {
                    if let deletingCustomModel {
                        customModels.removeAll { $0.id == deletingCustomModel.id }
                        ErgCatalog.saveCustomModels(customModels)
                        if selectedModelID == deletingCustomModel.id { selectedModelID = "" }
                    }
                    deletingCustomModel = nil
                }
                Button("Annuler", role: .cancel) { deletingCustomModel = nil }
            }
        }
    }

    private var canSave: Bool {
        guard !asset.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if let address = asset.documentationURL, !address.isEmpty, !isValidDocumentationURL(address) { return false }
        if asset.condition == .watch {
            return !(asset.conditionNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if asset.condition == .repair {
            return !(asset.replacementPart ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return true
    }

    private func isValidDocumentationURL(_ address: String) -> Bool {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return url.scheme == "https" && url.host != nil
    }

    private func mergeSuggestedParts() {
        let existingNames = Set(components.map { $0.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) })
        let names = asset.category == .strength ? StrengthMachineCatalog.names(for: asset.name) : ErgParts.names(for: asset.model)
        for name in names where !existingNames.contains(name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)) {
            components.append(ErgComponent(name: name, priority: ErgParts.priority(model: asset.model, component: name)))
        }
    }

    private func addMaintenanceTask() {
        let title = newMaintenanceTask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        maintenanceTasks.append(ErgMaintenanceTask(title: title, priority: .secondaire))
        newMaintenanceTask = ""
    }

    private func refreshOverallCondition() {
        let replacements = components.filter { $0.state == .replace }
        let faulty = components.filter { $0.state == .faulty }
        let watch = components.filter { $0.state == .watch }
        if !replacements.isEmpty {
            asset.condition = .repair
            asset.replacementPart = replacements.map(\.name).joined(separator: ", ")
            asset.conditionNote = (replacements + faulty).compactMap {
                $0.note.isEmpty ? nil : "\($0.name) : \($0.note)"
            }.joined(separator: " ; ")
        } else if !faulty.isEmpty {
            asset.condition = .faulty
            asset.conditionNote = faulty.map { $0.note.isEmpty ? $0.name : "\($0.name) : \($0.note)" }.joined(separator: " ; ")
            asset.replacementPart = nil
        } else if !watch.isEmpty {
            asset.condition = .watch
            asset.conditionNote = watch.map { $0.note.isEmpty ? $0.name : "\($0.name) : \($0.note)" }.joined(separator: " ; ")
            asset.replacementPart = nil
        } else if !components.isEmpty && components.allSatisfy({ $0.state == .ok }) {
            asset.condition = .ok
            asset.conditionNote = nil
            asset.replacementPart = nil
        } else {
            asset.condition = nil
            asset.conditionNote = nil
            asset.replacementPart = nil
        }
    }

    private func saveAsset() {
        asset.components = asset.category == .erg || asset.category == .strength ? components : nil
        if asset.category == .erg {
            asset.maintenanceTasks = maintenanceTasks
            if maintenanceTasks != (existing?.maintenanceTasks ?? ErgMaintenanceCatalog.tasks(model: existing?.model ?? "RowErg", brand: existing?.brand ?? "")),
               maintenanceTasks.contains(where: \.done) {
                asset.maintenanceUpdatedAt = .now
            }
        }
        if photoChanged, let labelImage {
            do { try business.saveLabelPhoto(labelImage, for: asset.id) }
            catch { photoError = "Photo non enregistrée : \(error.localizedDescription)"; return }
        }
        business.update(asset)
        dismiss()
    }

    private func processLabelPhoto(_ data: Data) {
        readingPhoto = true
        photoError = nil
        Task.detached(priority: .userInitiated) {
            guard let image = UIImage(data: data) else {
                await MainActor.run { photoError = "Format de photo illisible."; readingPhoto = false }
                return
            }
            let width = min(image.size.width, 1800)
            let size = CGSize(width: width, height: width * image.size.height / image.size.width)
            // Échelle 1 : 1800 pixels au plus (et non 1800 points × 3 sur un iPhone récent).
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = 1
            let upright = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
            guard let jpeg = upright.jpegData(compressionQuality: 0.72), let cgImage = upright.cgImage else {
                await MainActor.run { photoError = "Photo non exploitable."; readingPhoto = false }
                return
            }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            let barcodeRequest = VNDetectBarcodesRequest()
            let text: String
            let barcode: String
            do {
                try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request, barcodeRequest])
                text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
                barcode = (barcodeRequest.results ?? []).compactMap(\.payloadStringValue).joined(separator: " · ")
            } catch { text = ""; barcode = "" }
            await MainActor.run {
                labelImage = jpeg
                photoChanged = true
                recognizedText = text
                barcodeText = barcode
                asset.scannedCode = barcode.isEmpty ? nil : barcode
                let searchable = text + "\n" + barcode
                if let serial = LabelReader.value(in: text, labels: ["serial(?:\\s*(?:number|no\\.?|#))?", "s/?n", "n[°o]\\s*de\\s*s[ée]rie"]),
                   asset.serial.isEmpty { asset.serial = serial }
                if let reference = LabelReader.value(in: text, labels: ["part(?:\\s*(?:number|no\\.?|#))?", "p/?n", "r[ée]f(?:[ée]rence)?"]),
                   (asset.reference ?? "").isEmpty { asset.reference = reference }
                if let brand = LabelReader.knownBrand(in: searchable), asset.brand.isEmpty { asset.brand = brand }
                if let model = LabelReader.knownErg(in: searchable), asset.category == .erg {
                    selectedModelID = model.id
                    asset.brand = model.brand
                    asset.model = model.model
                    asset.name = model.model
                    if components.allSatisfy({ $0.state == .unchecked }) { components = ErgParts.initial(model: model.model) }
                    recognitionMessage = "Modèle reconnu : \(model.label). Sa fiche et ses documents sont affichés ci-dessous ; confirme la génération."
                } else {
                    if let modelNumber = LabelReader.value(in: text, labels: ["model(?:\\s*(?:number|no\\.?|#))?", "mod(?:[èe]le)?\\s*(?:n[°o])?", "product\\s*name"]),
                       asset.model.isEmpty { asset.model = modelNumber; if asset.name.isEmpty { asset.name = modelNumber } }
                    if asset.category == .strength, let machineType = LabelReader.strengthType(in: text) {
                        selectedMachineType = machineType
                        if asset.name.isEmpty { asset.name = machineType }
                    }
                    recognitionMessage = "Données lues : la fiche ci-dessous indique ce qui est identifié et les documents disponibles. Vérifie le modèle exact avant de commander une pièce."
                }
                if text.isEmpty && barcode.isEmpty {
                    photoError = "Photo enregistrée ; aucune inscription ni code reconnu. Saisis le modèle manuellement."
                }
                readingPhoto = false
            }
        }
    }

    private func addCatalogModel() {
        let brand = newBrand.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = newModel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !brand.isEmpty, !model.isEmpty else { return }
        if let existing = availableModels.first(where: {
            $0.brand.compare(brand, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame &&
            $0.model.compare(model, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }) {
            selectedModelID = existing.id
        } else {
            let item = ErgCatalogItem(id: UUID().uuidString, brand: brand, model: model, family: "Autres ergos")
            customModels.append(item)
            ErgCatalog.saveCustomModels(customModels)
            selectedModelID = item.id
        }
        newBrand = ""
        newModel = ""
        addingCatalogModel = false
    }
}

private enum LabelReader {
    private static func compact(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }
    static func knownBrand(in text: String) -> String? {
        let normalized = compact(text)
        let brands = ["Concept2", "Rogue", "Assault Fitness", "Life Fitness", "Hammer Strength", "Technogym", "Precor", "Matrix", "Cybex", "Panatta"]
        if let found = brands.first(where: { normalized.contains(compact($0)) }) { return found }
        if ["rowerg", "skierg", "bikeerg", "strengtherg"].contains(where: { normalized.contains($0) }) { return "Concept2" }
        if ["assaultbike", "assaultrower", "assaultrunner"].contains(where: { normalized.contains($0) }) { return "Assault Fitness" }
        if ["echobike", "echorower", "echoski"].contains(where: { normalized.contains($0) }) { return "Rogue" }
        return nil
    }
    static func knownErg(in text: String) -> ErgCatalogItem? {
        let normalized = compact(text)
        guard let brand = knownBrand(in: text) else { return nil }
        // Une mention « Echo Bike » sans V2/V3 ou « SkiErg » sans génération ne suffit pas.
        return ErgCatalog.models.sorted { $0.model.count > $1.model.count }.first {
            $0.brand == brand && normalized.contains(compact($0.model))
        }
    }
    static func strengthType(in text: String) -> String? {
        let normalized = compact(text)
        let clues: [(String, String)] = [
            ("crossover", "Poulie vis-à-vis / crossover"),
            ("functionaltrainer", "Double poulie réglable"),
            ("latpulldown", "Poulie haute / tirage vertical"),
            ("seatedrow", "Poulie basse / tirage horizontal"),
            ("legpress", "Presse à cuisses"),
            ("legextension", "Leg extension"),
            ("legcurl", "Leg curl"),
            ("hacksquat", "Hack squat")
        ]
        return clues.first { normalized.contains($0.0) }?.1
    }
    static func value(in text: String, labels: [String]) -> String? {
        let pattern = "(?im)(?:^|\\n)\\s*(?:" + labels.joined(separator: "|") + ")\\s*[:#-]?\\s*([A-Z0-9][A-Z0-9./-]{3,})"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }
}

private struct LabelCamera: UIViewControllerRepresentable {
    let onPhoto: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onPhoto: onPhoto, dismiss: dismiss) }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onPhoto: (UIImage) -> Void
        let dismiss: DismissAction
        init(onPhoto: @escaping (UIImage) -> Void, dismiss: DismissAction) {
            self.onPhoto = onPhoto
            self.dismiss = dismiss
        }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let photo = info[.originalImage] as? UIImage { onPhoto(photo) }
            dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { dismiss() }
    }
}

// GymRénov reste la source des interventions ; seul son calendrier dédié est modifié.
// Les autres calendriers de l'iPhone sont affichés en lecture seule.
struct PhoneAgendaEvent: Identifiable {
    let id: String
    let title: String
    let calendarName: String
    let start: Date
    let end: Date
    let allDay: Bool
    let tint: Color
}

final class PhoneCalendarSync: ObservableObject {
    static let shared = PhoneCalendarSync()
    @Published private(set) var otherEvents: [PhoneAgendaEvent] = []
    @Published private(set) var enabled = false
    @Published private(set) var message: String?

    private let store = EKEventStore()
    private let calendarKey = "gymrenov.calendar.identifier"
    private let eventIDsKey = "gymrenov.calendar.eventIDs"
    private var eventIDs: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: eventIDsKey) as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: eventIDsKey) }
    }
    private init() { enabled = EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    func activate(visits: [PlannedVisit], facilities: [Facility], month: Date) {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess:
            enabled = true
            sync(visits: visits, facilities: facilities)
            refresh(month: month)
        case .notDetermined:
            store.requestFullAccessToEvents { [weak self] allowed, error in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.enabled = allowed
                    if allowed {
                        self.sync(visits: visits, facilities: facilities)
                        self.refresh(month: month)
                    } else {
                        self.message = error?.localizedDescription ?? "Accès au calendrier refusé. Autorise GymRénov dans Réglages > Confidentialité et sécurité > Calendriers."
                    }
                }
            }
        default:
            enabled = false
            message = "Autorise l’accès au calendrier dans Réglages > Confidentialité et sécurité > Calendriers."
        }
    }

    func sync(visits: [PlannedVisit], facilities: [Facility]) {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        enabled = true
        do {
            let calendar = try dedicatedCalendar()
            let facilityByID = Dictionary(uniqueKeysWithValues: facilities.map { ($0.id, $0) })
            var ids = eventIDs
            let liveIDs = Set(visits.map { $0.id.uuidString })
            // Supprime uniquement les anciens événements créés dans le calendrier GymRénov.
            for (visitID, eventID) in ids where !liveIDs.contains(visitID) {
                if let old = store.event(withIdentifier: eventID), old.calendar.calendarIdentifier == calendar.calendarIdentifier {
                    try store.remove(old, span: .thisEvent)
                }
                ids.removeValue(forKey: visitID)
            }
            for visit in visits {
                let key = visit.id.uuidString
                guard let facility = facilityByID[visit.facilityID] else { continue }
                let event = ids[key].flatMap { store.event(withIdentifier: $0) } ?? EKEvent(eventStore: store)
                // Un événement déplacé par l'utilisateur ne doit jamais être modifié ailleurs.
                if event.eventIdentifier != nil && event.calendar.calendarIdentifier != calendar.calendarIdentifier {
                    ids.removeValue(forKey: key)
                    continue
                }
                let newTitle = "GymRénov · \(facility.name)"
                let newEnd = visit.date.addingTimeInterval(TimeInterval(visit.durationMinutes * 60))
                let newLocation = facility.address.isEmpty ? nil : facility.address
                let tasks = visit.items.map { "• \($0.category.rawValue) : \($0.label)" }.joined(separator: "\n")
                let newNotes = "Intervention GymRénov\n\(tasks)\n\(visit.notes)\nIdentifiant : \(key)"
                if event.eventIdentifier != nil,
                   event.title == newTitle, event.startDate == visit.date, event.endDate == newEnd,
                   event.location == newLocation, event.notes == newNotes { continue }
                event.calendar = calendar
                event.title = newTitle
                event.startDate = visit.date
                event.endDate = newEnd
                event.location = newLocation
                event.notes = newNotes
                try store.save(event, span: .thisEvent)
                if let identifier = event.eventIdentifier { ids[key] = identifier }
            }
            eventIDs = ids
            message = nil
        } catch {
            message = "Synchronisation du calendrier impossible : \(error.localizedDescription)"
        }
    }

    func refresh(month: Date) {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            otherEvents = []
            enabled = false
            return
        }
        enabled = true
        let cal = Calendar.current
        guard let start = cal.date(from: cal.dateComponents([.year, .month], from: month)),
              let end = cal.date(byAdding: .month, value: 1, to: start) else { return }
        let ownID = UserDefaults.standard.string(forKey: calendarKey)
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        otherEvents = store.events(matching: predicate)
            .filter { $0.calendar.calendarIdentifier != ownID }
            .map { event in
                PhoneAgendaEvent(id: event.eventIdentifier ?? UUID().uuidString,
                                 title: event.title ?? "Rendez-vous", calendarName: event.calendar.title,
                                 start: event.startDate, end: event.endDate,
                                 allDay: event.isAllDay, tint: Color(uiColor: UIColor(cgColor: event.calendar.cgColor)))
            }
            .sorted { $0.start < $1.start }
    }

    /// Créneaux occupés des AUTRES calendriers de l'iPhone (Fred et Vitres, perso, Google…),
    /// envoyés au site pour éviter les doubles réservations. Le calendrier GymRénov, les anniversaires,
    /// les abonnements (jours fériés, flux du site) et les événements marqués « Disponible » sont ignorés.
    func busyForSite() -> [[String: Any]]? {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        guard let end = cal.date(byAdding: .day, value: 200, to: start) else { return nil }
        let ownID = UserDefaults.standard.string(forKey: calendarKey)
        let calendars = store.calendars(for: .event).filter {
            $0.calendarIdentifier != ownID && $0.type != .birthday && $0.type != .subscription
                && !$0.title.localizedCaseInsensitiveContains("GymRénov")
        }
        guard !calendars.isEmpty else { return [] }
        let iso = ISO8601DateFormatter()
        iso.timeZone = TimeZone.current
        iso.formatOptions = [.withInternetDateTime]
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: calendars)
        let events = store.events(matching: predicate)
            .filter { $0.availability != .free && $0.status != .canceled }
            .prefix(1500)
        return events.map { event in
            [
                "id": event.eventIdentifier ?? UUID().uuidString,
                "title": event.title ?? "Rendez-vous",
                "calendar": event.calendar.title,
                "start": iso.string(from: event.startDate),
                "end": iso.string(from: event.endDate),
                "allDay": event.isAllDay
            ] as [String: Any]
        }
    }

    private func dedicatedCalendar() throws -> EKCalendar {
        if let id = UserDefaults.standard.string(forKey: calendarKey),
           let existing = store.calendar(withIdentifier: id), existing.allowsContentModifications {
            return existing
        }
        // Favorise un calendrier iCloud/CalDAV quand il est disponible sur l'iPhone.
        let candidates = store.sources.filter { $0.sourceType == .calDAV } +
            store.sources.filter { $0.sourceType == .local } +
            store.sources.filter { $0.sourceType != .local && $0.sourceType != .calDAV }
        var lastError: Error?
        for source in candidates {
            do {
                let calendar = EKCalendar(for: .event, eventStore: store)
                calendar.title = "GymRénov"
                calendar.cgColor = UIColor(red: 1, green: 0.32, blue: 0.03, alpha: 1).cgColor
                calendar.source = source
                try store.saveCalendar(calendar, commit: true)
                UserDefaults.standard.set(calendar.calendarIdentifier, forKey: calendarKey)
                return calendar
            } catch { lastError = error }
        }
        throw lastError ?? CocoaError(.fileWriteNoPermission)
    }
}

/// Client choisi pour programmer une intervention (affiche la bonne fiche dès la première ouverture).
struct FacilityPick: Identifiable { let id: UUID }

struct PlanningView: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var phoneCalendar = PhoneCalendarSync.shared
    @State private var selectedFacility: FacilityPick?
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)
    @State private var displayedMonth = Date.now
    @State private var showHistory = false

    private let calendar = Calendar.current
    private let weekdays = ["LUN", "MAR", "MER", "JEU", "VEN", "SAM", "DIM"]
    private var monthStart: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) ?? displayedMonth
    }
    private var monthCells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }
        let weekday = calendar.component(.weekday, from: monthStart)
        let leading = (weekday + 5) % 7
        let dates = range.compactMap { day in calendar.date(byAdding: .day, value: day - 1, to: monthStart) }
        return Array(repeating: nil, count: leading) + dates
    }
    private var monthVisits: [PlannedVisit] {
        business.visits.filter { calendar.isDate($0.date, equalTo: monthStart, toGranularity: .month) }
    }
    private var selectedVisits: [PlannedVisit] {
        business.visits.filter { calendar.isDate($0.date, inSameDayAs: selectedDate) }.sorted { $0.date < $1.date }
    }
    private var selectedPhoneEvents: [PhoneAgendaEvent] {
        phoneCalendar.otherEvents.filter { calendar.isDate($0.start, inSameDayAs: selectedDate) }
    }
    private var overdue: [PlannedVisit] {
        business.visits.filter { $0.completedAt == nil && $0.date < calendar.startOfDay(for: .now) }.sorted { $0.date < $1.date }
    }
    private var upcoming: [PlannedVisit] {
        business.visits.filter { $0.completedAt == nil && $0.date >= calendar.startOfDay(for: .now) }.sorted { $0.date < $1.date }
    }
    private var completed: [PlannedVisit] {
        business.visits.filter { $0.completedAt != nil }.sorted { $0.date > $1.date }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                planningHeader
                phoneCalendarCard
                calendarCard
                selectedDayCard

                if !overdue.isEmpty {
                    visitSection(title: "À TRAITER", subtitle: "\(overdue.count) intervention(s) en retard", visits: overdue, accent: .red)
                }

                visitSection(title: "PROCHAINES INTERVENTIONS", subtitle: "Ton planning à venir", visits: Array(upcoming.prefix(8)), accent: GymStyle.orange)

                if !completed.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Button { withAnimation(.easeInOut) { showHistory.toggle() } } label: {
                            HStack {
                                Label("HISTORIQUE · \(completed.count)", systemImage: "checkmark.seal.fill")
                                    .font(.caption.bold()).tracking(1.1)
                                Spacer()
                                Image(systemName: showHistory ? "chevron.up" : "chevron.down")
                            }
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        if showHistory {
                            ForEach(completed.prefix(12)) { visit in visitCard(visit, accent: .green) }
                        }
                    }
                    .padding(18)
                    .background(GymStyle.panel, in: RoundedRectangle(cornerRadius: 20))
                }
            }
            .padding(16)
        }
        .navigationTitle("Planning")
        .background(GymBackdrop())
        .toolbar {
            Menu {
                ForEach(business.facilities.sorted { $0.name < $1.name }) { facility in
                    Button(facility.name) { selectedFacility = FacilityPick(id: facility.id) }
                }
            } label: { Label("Programmer", systemImage: "calendar.badge.plus") }
            .disabled(business.facilities.isEmpty)
        }
        .sheet(item: $selectedFacility) { pick in
            VisitEditor(facilityID: pick.id, existing: nil, suggestedDate: suggestedVisitDate)
        }
        .onAppear { reloadPhoneCalendar() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { reloadPhoneCalendar() } }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            phoneCalendar.refresh(month: displayedMonth)
        }
    }

    private func reloadPhoneCalendar() {
        guard phoneCalendar.enabled else { return }
        phoneCalendar.sync(visits: business.visits, facilities: business.facilities)
        phoneCalendar.refresh(month: displayedMonth)
    }

    private var phoneCalendarCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "calendar.badge.clock")
                    .font(.title2).foregroundStyle(GymStyle.orange)
                VStack(alignment: .leading, spacing: 3) {
                    Text(phoneCalendar.enabled ? "Agenda iPhone connecté" : "Relier l’agenda iPhone")
                        .font(.headline).foregroundStyle(.white)
                    Text(phoneCalendar.enabled
                         ? "GymRénov en orange · autres calendriers visibles"
                         : "Vois tes autres rendez-vous et retrouve GymRénov dans Calendrier.")
                        .font(.caption).foregroundStyle(GymStyle.muted)
                }
            }
            if !phoneCalendar.enabled {
                Button {
                    if EKEventStore.authorizationStatus(for: .event) == .denied {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    } else {
                        phoneCalendar.activate(visits: business.visits, facilities: business.facilities, month: displayedMonth)
                    }
                } label: {
                    Label("Connecter mon calendrier", systemImage: "link")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity).padding(.vertical, 11)
                }
                .buttonStyle(.borderedProminent).tint(GymStyle.orange)
            }
            if let message = phoneCalendar.message {
                Text(message).font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(17)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GymStyle.panel, in: RoundedRectangle(cornerRadius: 19))
    }

    private var suggestedVisitDate: Date {
        calendar.date(bySettingHour: 9, minute: 0, second: 0, of: selectedDate) ?? selectedDate
    }

    private var planningHeader: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ORGANISATION").font(.caption.bold()).tracking(1.8)
                    Text("Ton mois en un coup d’œil")
                        .font(.title2.bold())
                }
                Spacer()
                Image(systemName: "calendar.circle.fill")
                    .font(.system(size: 42))
            }
            HStack(spacing: 10) {
                PlanningMetric(value: monthVisits.count, label: "CE MOIS")
                PlanningMetric(value: upcoming.count, label: "À VENIR")
                PlanningMetric(value: overdue.count, label: "EN RETARD")
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(
            LinearGradient(colors: [GymStyle.orange, Color(red: 0.78, green: 0.16, blue: 0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24)
        )
    }

    private var calendarCard: some View {
        VStack(spacing: 15) {
            HStack {
                Button { changeMonth(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(monthStart.formatted(.dateTime.month(.wide).year()).capitalized)
                    .font(.headline)
                Spacer()
                Button { changeMonth(1) } label: { Image(systemName: "chevron.right") }
            }
            .font(.title3.bold())
            .foregroundStyle(GymStyle.ink)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 8) {
                ForEach(weekdays, id: \.self) { day in
                    Text(day).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                }
                ForEach(Array(monthCells.enumerated()), id: \.offset) { _, date in
                    if let date {
                        PlanningCalendarDay(
                            date: date,
                            selected: calendar.isDate(date, inSameDayAs: selectedDate),
                            today: calendar.isDateInToday(date),
                            visits: monthVisits.filter { calendar.isDate($0.date, inSameDayAs: date) },
                            hasPhoneEvent: phoneCalendar.otherEvents.contains { calendar.isDate($0.start, inSameDayAs: date) }
                        ) { selectedDate = date }
                    } else {
                        Color.clear.frame(height: 47)
                    }
                }
            }
            Button("Revenir à aujourd’hui") {
                selectedDate = calendar.startOfDay(for: .now)
                displayedMonth = .now
            }
            .font(.caption.bold())
            .foregroundStyle(GymStyle.orange)
        }
        .padding(18)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
    }

    private var selectedDayCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("JOUR SÉLECTIONNÉ").font(.caption.bold()).tracking(1.3).foregroundStyle(GymStyle.orange)
                    Text(selectedDate.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized)
                        .font(.title3.bold()).foregroundStyle(.white)
                }
                Spacer()
                addVisitButton
            }
            if selectedVisits.isEmpty && selectedPhoneEvents.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "calendar.badge.plus").font(.largeTitle).foregroundStyle(GymStyle.orange)
                    Text("Aucune intervention ce jour-là").font(.headline)
                    Text(business.facilities.isEmpty ? "Ajoute d’abord une box ou une salle." : "Programme directement une intervention à cette date.")
                        .font(.caption).foregroundStyle(GymStyle.muted).multilineTextAlignment(.center)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
            } else {
                ForEach(selectedVisits) { visit in visitCard(visit, accent: visit.completedAt == nil ? GymStyle.orange : .green) }
                ForEach(selectedPhoneEvents) { event in
                    HStack(spacing: 11) {
                        Circle().fill(event.tint).frame(width: 11, height: 11)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(event.title).font(.subheadline.bold()).foregroundStyle(.white)
                            Text("\(event.calendarName) · \(event.allDay ? "Toute la journée" : event.start.formatted(date: .omitted, time: .shortened))")
                                .font(.caption).foregroundStyle(GymStyle.muted)
                        }
                        Spacer()
                    }
                    .padding(13)
                    .background(GymStyle.ink, in: RoundedRectangle(cornerRadius: 13))
                }
            }
        }
        .padding(18)
        .background(GymStyle.panel, in: RoundedRectangle(cornerRadius: 22))
    }

    private var addVisitButton: some View {
        Menu {
            ForEach(business.facilities.sorted { $0.name < $1.name }) { facility in
                Button(facility.name) { selectedFacility = FacilityPick(id: facility.id) }
            }
        } label: {
            Image(systemName: "plus")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(GymStyle.orange, in: Circle())
        }
        .disabled(business.facilities.isEmpty)
    }

    private func visitSection(title: String, subtitle: String, visits: [PlannedVisit], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.caption.bold()).tracking(1.3).foregroundStyle(accent)
            Text(subtitle).font(.title3.bold()).foregroundStyle(.white)
            if visits.isEmpty {
                Text("Aucune intervention programmée")
                    .font(.subheadline).foregroundStyle(GymStyle.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(GymStyle.panel, in: RoundedRectangle(cornerRadius: 15))
            } else {
                ForEach(visits) { visit in visitCard(visit, accent: accent) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func visitCard(_ visit: PlannedVisit, accent: Color) -> some View {
        NavigationLink {
            VisitDetailView(visitID: visit.id)
        } label: {
            HStack(spacing: 13) {
                VStack(spacing: 2) {
                    Text(visit.date, format: .dateTime.day()).font(.title2.bold())
                    Text(visit.date, format: .dateTime.month(.abbreviated)).font(.caption.bold()).textCase(.uppercase)
                }
                .foregroundStyle(.white)
                .frame(width: 52, height: 58)
                .background(accent, in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 4) {
                    Text(business.facility(visit.facilityID)?.name ?? "Client supprimé").font(.headline)
                    Label(visit.date.formatted(date: .omitted, time: .shortened) + " · \(visit.durationMinutes) min", systemImage: "clock.fill")
                        .font(.caption).foregroundStyle(GymStyle.muted)
                    Text(visit.items.map(\.category.rawValue).uniqued().joined(separator: " · "))
                        .font(.caption2).foregroundStyle(accent).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
            .foregroundStyle(.white)
            .padding(13)
            .background(GymStyle.panel, in: RoundedRectangle(cornerRadius: 16))
            .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 2).fill(accent).frame(width: 3).padding(.vertical, 12) }
        }
        .buttonStyle(.plain)
    }

    private func changeMonth(_ offset: Int) {
        guard let newMonth = calendar.date(byAdding: .month, value: offset, to: monthStart) else { return }
        displayedMonth = newMonth
        selectedDate = newMonth
        phoneCalendar.refresh(month: newMonth)
    }
}

private struct PlanningMetric: View {
    let value: Int
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(value)").font(.system(size: 28, weight: .black, design: .rounded))
            Text(label).font(.system(size: 9, weight: .bold)).tracking(0.8).opacity(0.82)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 13))
    }
}

private struct PlanningCalendarDay: View {
    let date: Date
    let selected: Bool
    let today: Bool
    let visits: [PlannedVisit]
    let hasPhoneEvent: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Text(date, format: .dateTime.day())
                    .font(.subheadline.weight(today || selected ? .bold : .medium))
                HStack(spacing: 2) {
                    ForEach(Array(visits.prefix(3).enumerated()), id: \.offset) { _, visit in
                        Circle()
                            .fill(visit.completedAt == nil ? GymStyle.orange : Color.green)
                            .frame(width: 5, height: 5)
                    }
                    if hasPhoneEvent {
                        Circle().fill(selected ? .white : .blue).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .foregroundStyle(selected ? .white : GymStyle.ink)
            .frame(maxWidth: .infinity, minHeight: 47)
            .background(selected ? GymStyle.orange : (today ? GymStyle.orange.opacity(0.13) : Color.clear), in: RoundedRectangle(cornerRadius: 11))
            .overlay { RoundedRectangle(cornerRadius: 11).stroke(today && !selected ? GymStyle.orange : .clear, lineWidth: 1.5) }
        }
        .buttonStyle(.plain)
    }
}

struct VisitEditor: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let facilityID: UUID
    let existing: PlannedVisit?
    @State private var visit: PlannedVisit
    @State private var category: WorkCategory = .erg
    @State private var kind: WorkKind = .cleaning
    @State private var label = ""
    @State private var selectedAsset: UUID?
    private var matchingAssets: [ClientAsset] { business.assets.filter { $0.facilityID == facilityID && $0.category == category } }
    init(facilityID: UUID, existing: PlannedVisit?, suggestedDate: Date? = nil) {
        self.facilityID = facilityID
        self.existing = existing
        _visit = State(initialValue: existing ?? PlannedVisit(facilityID: facilityID,
            date: suggestedDate ?? Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now,
            durationMinutes: 120, items: [], notes: "", nextIntervalWeeks: 0, reminderDays: 2))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Rendez-vous · \(business.facility(facilityID)?.name ?? "")") {
                    DatePicker("Date et heure", selection: $visit.date)
                    Stepper("Durée : \(visit.durationMinutes) min", value: $visit.durationMinutes, in: 15...720, step: 15)
                    Picker("Rappel personnel", selection: $visit.reminderDays) {
                        Text("Le jour même (2 h avant)").tag(0)
                        ForEach(1...14, id: \.self) { Text("\($0) jour(s) avant").tag($0) }
                    }
                    Picker("Prochain passage proposé", selection: $visit.nextIntervalWeeks) {
                        Text("Aucun").tag(0)
                        Text("Chaque semaine").tag(1)
                        Text("Toutes les 2 semaines").tag(2)
                        Text("Toutes les 4 semaines").tag(4)
                        Text("Toutes les 8 semaines").tag(8)
                        Text("Toutes les 12 semaines").tag(12)
                        Text("Toutes les 26 semaines").tag(26)
                        Text("Chaque année").tag(52)
                    }
                }
                Section("Tâches prévues") {
                    ForEach(visit.items) { item in
                        VStack(alignment: .leading) {
                            Text(item.label).font(.headline)
                            Text("\(item.category.rawValue) · \(item.kind.rawValue)")
                                .font(.caption).foregroundStyle(.secondary)
                            Button(role: .destructive) {
                                visit.items.removeAll { $0.id == item.id }
                            } label: { Label("Retirer cette tâche", systemImage: "trash") }
                                .font(.caption)
                                .buttonStyle(.borderless)
                        }
                    }.onDelete { visit.items.remove(atOffsets: $0) }
                }
                Section("Ajouter une tâche") {
                    Picker("Catégorie", selection: $category) { ForEach(WorkCategory.allCases) { Text($0.rawValue).tag($0) } }
                    Picker("Action", selection: $kind) { ForEach(WorkKind.allCases) { Text($0.rawValue).tag($0) } }
                    Picker("Équipement / zone", selection: $selectedAsset) {
                        Text("Aucun élément précis").tag(nil as UUID?)
                        ForEach(matchingAssets) { asset in
                            Text(asset.name).tag(Optional(asset.id))
                        }
                    }
                    TextField("Ex. laver 3 rameurs, désinfecter 80 m²…", text: $label)
                    Button("Ajouter cette tâche") {
                        visit.items.append(WorkItem(category: category, kind: kind, assetID: selectedAsset, label: label))
                        label = ""
                    }.disabled(label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Section("Consignes") { TextField("Accès, produits, observations…", text: $visit.notes, axis: .vertical).lineLimit(2...5) }
            }
            .navigationTitle(existing == nil ? "Nouvelle intervention" : "Modifier l'intervention")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        // Une tâche tapée mais pas encore ajoutée n'est pas perdue.
                        let pending = label.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !pending.isEmpty {
                            visit.items.append(WorkItem(category: category, kind: kind, assetID: selectedAsset, label: pending))
                            label = ""
                        }
                        business.update(visit); dismiss()
                    }
                    .disabled(visit.items.isEmpty && label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onChange(of: category) { _, _ in selectedAsset = nil }
        }
    }
}

struct VisitDetailView: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    let visitID: UUID
    @State private var editing = false
    @State private var confirming = false
    @State private var deleting = false
    @State private var sharing: ShareChannel?
    private var visit: PlannedVisit? { business.visits.first { $0.id == visitID } }
    private var client: Facility? { visit.flatMap { business.facility($0.facilityID) } }
    var body: some View {
        List {
            if let visit {
                Section("Rendez-vous") {
                    LabeledContent("Client", value: client?.name ?? "")
                    LabeledContent("Date", value: visit.date.formatted(date: .long, time: .shortened))
                    LabeledContent("Durée", value: "\(visit.durationMinutes) min")
                    LabeledContent("Statut", value: visit.completedAt == nil ? "Programmée" : "Terminée")
                    if let completedAt = visit.completedAt { Text("Terminée le \(completedAt.formatted(date: .abbreviated, time: .shortened))") }
                    if !visit.notes.isEmpty { Text(visit.notes) }
                }
                ForEach(WorkCategory.allCases) { category in
                    let tasks = visit.items.filter { $0.category == category }
                    if !tasks.isEmpty {
                        Section {
                            ForEach(tasks) { task in
                                Button {
                                    guard visit.completedAt == nil else { return }
                                    var copy = visit
                                    if let index = copy.items.firstIndex(where: { $0.id == task.id }) {
                                        copy.items[index].done.toggle()
                                        business.update(copy)
                                    }
                                } label: {
                                    HStack(alignment: .top, spacing: 10) {
                                        Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(task.done ? Color.green : Color.secondary)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(task.label).foregroundStyle(.primary)
                                            Text(task.kind.rawValue + (business.asset(task.assetID).map { " · \($0.name)" } ?? ""))
                                                .font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }.buttonStyle(.plain)
                            }
                        } header: {
                            Text(category.rawValue.uppercased() + " · \(tasks.filter(\.done).count)/\(tasks.count)")
                                .foregroundStyle(GymStyle.orange)
                        }
                    }
                }
                Section("Prévenir le client") {
                    Text("L'application prépare le message. Tu le vérifies et confirmes l'envoi dans Messages ou Mail.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button { sharing = .sms } label: {
                        Label("PRÉPARER UN SMS CLIENT", systemImage: "message.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                        .buttonStyle(.borderedProminent)
                        .tint(GymStyle.orange)
                        .disabled(client?.phone.isEmpty != false)
                    Button { sharing = .email } label: { Label("Préparer un email", systemImage: "envelope") }
                        .disabled(client?.email.isEmpty != false)
                    if let client, visit.clientNotifiedAt != nil {
                        Text("Préparation du rappel enregistrée le \(visit.clientNotifiedAt!.formatted(date: .abbreviated, time: .shortened)) pour \(client.name).")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("Suivi") {
                    if visit.completedAt == nil {
                        Button("Marquer l'intervention terminée") { confirming = true }
                            .disabled(visit.items.contains { !$0.done })
                        if visit.items.contains(where: { !$0.done }) {
                            Text("Coche toutes les tâches avant de terminer.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if visit.completedAt != nil && visit.nextIntervalWeeks > 0 {
                        Button("Programmer le prochain passage (\(visit.nextIntervalWeeks) semaines)") {
                            guard let date = Calendar.current.date(byAdding: .weekOfYear, value: visit.nextIntervalWeeks, to: visit.date) else { return }
                            var next = visit
                            next.id = UUID()
                            next.date = date
                            next.completedAt = nil
                            next.clientNotifiedAt = nil
                            next.items = next.items.map { item in var new = item; new.id = UUID(); new.done = false; return new }
                            business.update(next)
                        }
                        .disabled(business.visits.contains { other in
                            other.id != visit.id && other.facilityID == visit.facilityID && other.completedAt == nil &&
                            Calendar.current.date(byAdding: .weekOfYear, value: visit.nextIntervalWeeks, to: visit.date)
                                .map { abs(other.date.timeIntervalSince($0)) < 60 } == true
                        })
                    }
                    Button("Supprimer l'intervention", role: .destructive) { deleting = true }
                }
            }
        }
        .navigationTitle("Intervention")
        .scrollContentBackground(.hidden)
        .background(GymBackdrop())
        .toolbar { Button("Modifier") { editing = true }.disabled(visit?.completedAt != nil) }
        .sheet(isPresented: $editing) { if let visit { VisitEditor(facilityID: visit.facilityID, existing: visit) } }
        .sheet(item: $sharing) { channel in
            if let visit, let client {
                ComposeView(channel: channel, client: client, visit: visit) { didSend in
                    if didSend, var updated = business.visits.first(where: { $0.id == visitID }) {
                        updated.clientNotifiedAt = .now
                        business.update(updated)
                    }
                }
            }
        }
        .confirmationDialog("Confirmer la fin de l'intervention ?", isPresented: $confirming) {
            Button("Terminer") {
                if var updated = visit { updated.completedAt = .now; business.update(updated) }
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [visitID.uuidString])
            }
        }
        .confirmationDialog("Supprimer cette intervention ?", isPresented: $deleting) {
            Button("Supprimer", role: .destructive) { business.deleteVisit(visitID); dismiss() }
        }
    }
}

enum ShareChannel: String, Identifiable { case sms, email; var id: String { rawValue } }

struct ComposeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("business.signature") private var signature = "Frédéric"
    let channel: ShareChannel
    let client: Facility
    let visit: PlannedVisit
    let completion: (Bool) -> Void
    private var message: String {
        "Bonjour \(client.contact.isEmpty ? client.name : client.contact), je vous confirme notre prochaine intervention chez \(client.name) le \(visit.date.formatted(date: .long, time: .shortened)). Au programme : \(visit.items.map { $0.category.rawValue.lowercased() }.uniqued().joined(separator: ", ")). Merci, \(signature)."
    }
    var body: some View {
        NavigationStack {
            Group {
                if channel == .sms && MFMessageComposeViewController.canSendText() {
                    SMSComposer(phone: client.phone, text: message) { result in completion(result); dismiss() }
                } else if channel == .email && MFMailComposeViewController.canSendMail() {
                    MailComposer(email: client.email, subject: "Intervention prévue · \(client.name)", text: message) { result in completion(result); dismiss() }
                } else {
                    Form {
                        Text("Aucune application de messagerie compatible n'est configurée sur cet appareil. Copie le texte et envoie-le depuis ton application habituelle.")
                        Text(message).textSelection(.enabled)
                        if let encoded = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                           let url = URL(string: channel == .email ? "mailto:\(client.email)?subject=Intervention%20pr%C3%A9vue&body=\(encoded)" : "sms:\(client.phone.filter { $0.isNumber || $0 == "+" })") {
                            Link("Ouvrir \(channel == .email ? "Mail" : "Messages")", destination: url)
                        }
                    }
                }
            }
            .navigationTitle(channel == .sms ? "SMS client" : "Email client")
            .toolbar { Button("Fermer") { dismiss() } }
        }
    }
}

struct SMSComposer: UIViewControllerRepresentable {
    let phone: String
    let text: String
    let completion: (Bool) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }
    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.recipients = [phone]
        controller.body = text
        controller.messageComposeDelegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: MFMessageComposeViewController, context: Context) {}
    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let completion: (Bool) -> Void
        init(completion: @escaping (Bool) -> Void) { self.completion = completion }
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            completion(result == .sent)
        }
    }
}

struct MailComposer: UIViewControllerRepresentable {
    let email: String
    let subject: String
    let text: String
    let completion: (Bool) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }
    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.setToRecipients([email])
        controller.setSubject(subject)
        controller.setMessageBody(text, isHTML: false)
        controller.mailComposeDelegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}
    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let completion: (Bool) -> Void
        init(completion: @escaping (Bool) -> Void) { self.completion = completion }
        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            completion(result == .sent && error == nil)
        }
    }
}
