import SwiftUI
import LinkPresentation
import UIKit

@main
struct GymRenovApp: App {
    @StateObject private var store = MaintenanceStore()
    @StateObject private var business = BusinessStore()
    @Environment(\.scenePhase) private var scenePhase

    init() { GymTheme.apply() }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(store)
                .environmentObject(business)
                .tint(GymStyle.orange)
                .preferredColorScheme(.dark)
                .onAppear { SiteSync.shared.attach(business) }
                .onChange(of: scenePhase) { _, phase in
                    // Synchro avec le site à chaque retour dans l'appli, et avant de passer en arrière-plan.
                    SiteSync.shared.attach(business)
                    if phase == .active { SiteSync.shared.appBecameActive() }
                    else if phase == .background { SiteSync.shared.appWentBackground() }
                }
        }
    }
}

struct Step: Identifiable {
    let id: String
    let title: String
    let detail: String
}

struct Procedure: Identifiable {
    let id: String
    let title: String
    let frequency: String
    let steps: [Step]
    let source: String
    let caution: String
}

struct Equipment: Identifiable {
    let id: String
    let name: String
    let brand: String
    let symbol: String
    let summary: String
    let procedures: [Procedure]
}

struct Supply: Identifiable {
    let id: String
    let name: String
    let category: String
    let usage: String
    let url: String
    let note: String
}

struct ProductReference: Identifiable {
    let title: String
    let url: URL
    let photoURL: URL?
    var id: String { url.absoluteString }
    init(_ title: String, _ address: String, image: String? = nil) {
        self.title = title
        self.url = URL(string: address)!
        if let image {
            var optimized = URLComponents(string: "https://www.concept2.com/_next/image")!
            optimized.queryItems = [URLQueryItem(name: "url", value: image),
                                    URLQueryItem(name: "w", value: "640"),
                                    URLQueryItem(name: "q", value: "75")]
            self.photoURL = optimized.url
        } else { self.photoURL = nil }
    }
}

struct ServiceRecord: Codable, Identifiable {
    var id = UUID()
    let equipment: String
    let procedure: String
    let date: Date
    let note: String
}

final class MaintenanceStore: ObservableObject {
    @Published var records: [ServiceRecord] = [] { didSet { save() } }
    private let key = "gymrenov.records.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let stored = try? JSONDecoder().decode([ServiceRecord].self, from: data) {
            records = stored
        }
    }

    func add(equipment: String, procedure: String, note: String) {
        records.insert(ServiceRecord(equipment: equipment, procedure: procedure, date: .now, note: note), at: 0)
    }

    func remove(at offsets: IndexSet) { records.remove(atOffsets: offsets) }

    private func save() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

enum Catalog {
    static func s(_ id: String, _ title: String, _ detail: String) -> Step { Step(id: id, title: title, detail: detail) }
    static let equipmentPhotos: [String: [ProductReference]] = [
        "bar": [ProductReference("Exemple : Rogue Ohio Bar inox · confirmer la référence de la barre", "https://www.roguefitness.com/fr/the-ohio-bar-stainless-steel-eu")],
        "rower": [ProductReference("RowErg / Model D", "https://www.concept2.com/support/indoor-rowers/rowerg", image: "https://cms.concept2.com/sites/default/files/styles/max_2048/public/2024-05/RowERG_comparison_Profile_DeviceHolder-2100x1002-1fbb62d5-8ccb-4d20-8a9b-06df67f517da.jpg?itok=2Rzk7b8c"),
                  ProductReference("Model E gris : variante à identifier", "https://www.concept2.com/support/indoor-rowers/model-e", image: "https://cms.concept2.com/sites/default/files/styles/max_2048/public/2024-05/MODEL_E_GRAY_3Q-2100x1421-19d291de-cf00-4a17-b259-1f69781d25cd.jpg?itok=FDSXZN39")],
        "skierg": [ProductReference("Concept2 SkiErg 2", "https://www.concept2.com/support/skierg/skierg2", image: "https://cms.concept2.com/sites/default/files/styles/max_2048/public/2024-05/skierg2-with-stand_1.jpg?itok=CZz-PT4n")],
        "bikeerg": [ProductReference("Concept2 BikeErg", "https://www.concept2.com/support/bikeerg", image: "https://cms.concept2.com/sites/default/files/styles/max_2048/public/2024-05/bikeerg-profile-tablet-1000.jpg?itok=Rj9JizD-")],
        "echo": [ProductReference("Rogue Echo Bike V3 · vérifier la génération", "https://www.roguefitness.com/fr/rogue-echo-bike-eu")],
        "assaultclassic": [ProductReference("AssaultBike Classic", "https://www.assaultfitness.com/bikes/assault-bike-classic/")],
        "assaultprox": [ProductReference("AssaultBike Pro X", "https://www.assaultfitness.com/bikes/assault-bike-pro-x/")],
        "wallball": [ProductReference("Rogue KG Medicine Ball", "https://www.roguefitness.com/fr/rogue-kg-medicine-balls")]
    ]
    static let supplyPhotos: [String: ProductReference] = [
        "kit": ProductReference("Rogue Barbell Cleaning Kit", "https://www.roguefitness.com/fr/rogue-barbell-cleaning-kit-eu"),
        "brush": ProductReference("Barbell Rescue Nylon Brush", "https://www.roguefitness.com/fr/barbell-rescue-nylon-brush-black"),
        "oil": ProductReference("Huile de chaîne Concept2", "https://www.concept2.com/product/871"),
        "foam": ProductReference("U-Sport Fitness & Gym Cleaner 400 ml", "https://www.physiosupplies.fr/nettoyant-pour-fitness-et-salle-de-sport-u-sport")
    ]
    // Kit de préparation : la taille des fixations internes dépend de la version et de l'intervention.
    static let tools: [String: [String]] = [
        "bar": ["Brosse nylon et chiffons non pelucheux", "Pour un manchon à circlips compatible : pince à circlips, lunettes et bac à pièces"],
        "rower": ["Chiffons et essuie-tout", "Huile minérale purifiée, 3-IN-ONE ou huile moteur 20W pour la chaîne", "Lampe et aspirateur à embout souple pour le volant", "Tournevis ou clés adaptés à la notice exacte pour les fixations"],
        "skierg": ["Chiffon et savon doux", "Tournevis six lobes fourni par Concept2 pour les 8 vis du cache inférieur droit", "Une deuxième personne pour l'inspection des cordons", "Lampe pour examiner les poulies et cordons"],
        "bikeerg": ["Chiffon et nettoyant doux", "Clé Allen de 6 mm fournie ou clé à pédale de 15 mm pour les fixations indiquées par Concept2", "Lampe et aspirateur pour le volant", "Si réglage de la tige de selle : clé de 1/2 pouce"],
        "echo": ["Chiffon légèrement humidifié", "Lampe et aspirateur à embout souple", "Clés adaptées à la version et à la notice Rogue pour les fixations accessibles"],
        "assaultclassic": ["Chiffon", "Lampe et aspirateur à embout souple", "Clés et lubrifiant à déterminer selon la notice de la version et la tâche sur la chaîne"],
        "assaultprox": ["Chiffon", "Lampe et aspirateur à embout souple", "Clés adaptées à la notice du modèle pour les fixations accessibles"],
        "wallball": ["Chiffon, savon doux et balance pour le diagnostic", "Si une couture locale est réparable hors garantie : aiguille courbe de tapissier, fil polyester ou nylon résistant, pince et dé à coudre", "Lunettes et gants pour la réparation ; fil et aiguille à choisir selon l'enveloppe"]
    ]
    static let barClean = Procedure(id: "bar-clean", title: "Nettoyer et désinfecter", frequency: "Après usage / selon besoin", steps: [
        s("1", "Identifier la finition", "Repérer marque, modèle, finition et présence de rouille. Tester le produit sur une zone discrète."),
        s("2", "Retirer la magnésie", "Brosser le moletage à sec avec une brosse nylon, puis essuyer avec un chiffon non pelucheux."),
        s("3", "Nettoyer", "Appliquer un détergent doux sur le chiffon et nettoyer la barre. Empêcher tout liquide de pénétrer dans les manchons."),
        s("4", "Désinfecter", "Choisir un désinfectant compatible avec la finition et suivre exactement l'étiquette, notamment le temps de contact. Essuyer et sécher."),
        s("5", "Protéger", "Si la finition le permet, appliquer une fine couche d'huile 3-en-1 avec une brosse nylon, puis essuyer tout excédent avant remise en service.")
    ], source: "https://guides.roguefitness.com/Guide/Barbell+Cleaning+Guide/10", caution: "Ne pas laisser de détergent entrer dans les manchons. Ne pas promettre que la mousse nettoyante désinfecte.")

    static let barSleeve = Procedure(id: "bar-sleeve", title: "Démonter et remonter le manchon Rogue", frequency: "Intervention ciblée · barre compatible uniquement", steps: [
        s("1", "Confirmer le modèle", "Identifier la référence Rogue et vérifier que son montage correspond exactement au guide officiel à circlips. Photographier les deux extrémités et le jeu initial."),
        s("2", "Préparer le poste", "Décharger et caler la barre. Mettre les lunettes ; disposer une pince à circlips, un chiffon et un plateau pour ranger les pièces dans l'ordre."),
        s("3", "Retirer le circlip extérieur", "Couvrir l'extrémité du manchon avec la main ; comprimer puis retirer délicatement le circlip extérieur et le bouchon, comme dans le guide Rogue."),
        s("4", "Déposer la quincaillerie", "Reculer le manchon vers le centre. Poser dans l'ordre : rondelle pleine, 0 à 2 cales fines, 2 demi-rondelles, rondelle pleine. Noter le nombre exact de cales."),
        s("5", "Sortir et essuyer", "Faire coulisser le manchon sans forcer. Essuyer l'excès d'huile de l'axe, des deux bagues et de la quincaillerie. Inspecter usure, corrosion et jeu."),
        s("6", "Remonter et contrôler", "Suivre le guide officiel en sens inverse avec les mêmes pièces et cales. Vérifier que le circlip est bien engagé, que le manchon tourne librement et reste retenu ; en cas de doute, immobiliser la barre.")
    ], source: "https://guides.roguefitness.com/Guide/How+to+Disassemble+a+Barbell/17", caution: "Seulement pour les barres Rogue à montage correspondant. Les barres à roulements ou autres systèmes demandent leur propre notice. Le guide constructeur fait foi pour l'huile, les pièces et le remontage.")

    static let rower = Equipment(id: "rower", name: "RowErg / Model D et E", brand: "Concept2", symbol: "figure.rower", summary: "Rail, chaîne, cage de ventilation et points d'usure.", procedures: [
        Procedure(id: "row-daily", title: "Nettoyage quotidien", frequency: "Après chaque usage", steps: [s("1", "Rail", "Essuyer le rail avec chiffon ou tampon non abrasif, eau savonneuse ou nettoyant pour vitres."), s("2", "Surfaces", "Essuyer poignée, siège et zones de contact avec un produit compatible appliqué sur chiffon ; sécher."), s("3", "Contrôle", "Tester la course du siège, le retour de poignée et l'absence de bruit anormal.")], source: "https://www.concept2.com/support/indoor-rowers/model-d/maintenance", caution: "Pas d'acide, javel ou abrasif sur le rail ; ne pas pulvériser le moniteur."),
        Procedure(id: "row-chain", title: "Huiler la chaîne", frequency: "Toutes les 50 h / chaque semaine en club", steps: [s("1", "Inspecter", "Examiner la chaîne et ses maillons ; sortir doucement la poignée."), s("2", "Huiler", "Mettre environ une cuillère à café d'huile minérale purifiée, 3-IN-ONE ou huile moteur 20W sur un essuie-tout, puis passer sur toute la longueur de la chaîne."), s("3", "Finir", "Essuyer l'excès, actionner doucement et vérifier que la poignée revient correctement.")], source: "https://www.concept2.com/support/indoor-rowers/model-d/maintenance", caution: "Ne pas nettoyer la chaîne avec un solvant ou WD-40 ; remplacer toute pièce usée selon Concept2."),
        Procedure(id: "row-250", title: "Inspection et ventilation", frequency: "Toutes les 250 h / chaque mois en club", steps: [s("1", "Chaîne et liaison", "Vérifier maillons raides, liaison chaîne-poignée et usure du boulon en U."), s("2", "Retour et fixations", "Contrôler le cordon de rappel et le serrage des vis accessibles."), s("3", "Volant", "Éclairer la cage ; ouvrir et aspirer seulement selon le guide Concept2 propre au modèle, puis remonter et tester.")], source: "https://www.concept2.com/support/indoor-rowers/model-d/maintenance", caution: "Si chaîne, pignon, liaison ou cordon sont usés, ne pas utiliser la machine avant réparation.")
    ])

    static let skierg = Equipment(id: "skierg", name: "SkiErg 2", brand: "Concept2", symbol: "figure.skiing.downhill", summary: "Poignées, cordes et ventilation ; pas de chaîne à huiler.", procedures: [
        Procedure(id: "ski-clean", title: "Nettoyer et détordre", frequency: "Régulièrement", steps: [s("1", "Essuyer", "Nettoyer châssis et poignées avec chiffon et savon doux ; essuyer à sec."), s("2", "Détordre", "Tirer les deux poignées, tenir les cordes en haut, laisser tourner les poignées puis lisser les cordes ; répéter comme indiqué par Concept2."), s("3", "Vérifier", "Contrôler le retour symétrique et l'état apparent des cordes.")], source: "https://www.concept2.com/support/skierg/skierg2/maintenance", caution: "Ne pulvériser aucun liquide sur l'écran."),
        Procedure(id: "ski-50", title: "Inspecter les cordes", frequency: "Tous les 500 000 m / environ 50 h", steps: [s("1", "Cordes de poignée", "Sortir les poignées à fond et examiner usure localisée, effilochage et dégâts."), s("2", "Accéder au compartiment", "Pour SkiErg 2, déposer les 8 vis du cache inférieur droit avec l'outil six lobes prévu par Concept2."), s("3", "Cordons internes", "À deux, tirer lentement les poignées pour observer cordes, élastiques et poulies, puis reposer le cache."), s("4", "Décider", "Remplacer par les références Concept2 correspondantes en cas de dommage significatif ; immobiliser la machine en attendant.")], source: "https://www.concept2.com/support/skierg/skierg2/maintenance", caution: "Les cordes et élastiques sont de types différents : conserver la bonne référence pour chacun.")
    ])

    static let bikeerg = Equipment(id: "bikeerg", name: "BikeErg", brand: "Concept2", symbol: "bicycle", summary: "Selle, pédales, volant et contrôle de calibration.", procedures: [
        Procedure(id: "bike-daily", title: "Essuyer les surfaces", frequency: "Après chaque usage", steps: [s("1", "Essuyer", "Nettoyer selle, guidon, marchepied et extérieur du volant avec chiffon et nettoyant compatible."), s("2", "Sécher", "Ôter l'humidité des zones de contact et tester le fonctionnement.")], source: "https://www.concept2.com/support/bikeerg/maintenance", caution: "Pas de javel ni d'abrasif grossier."),
        Procedure(id: "bike-250", title: "Vérifier les fixations et le volant", frequency: "Toutes les 250 h", steps: [s("1", "Manivelles et pédales", "Contrôler les six fixations avec clé Allen 6 mm fournie ou clé à pédale de 15 mm selon la fixation."), s("2", "Assemblage", "Vérifier les vis d'assemblage accessibles."), s("3", "Ventilation", "Éclairer le volant, aspirer la poussière si nécessaire puis vérifier la calibration sur le PM : More Options > Utilities > Calibration Utilities.")], source: "https://www.concept2.com/support/bikeerg/maintenance", caution: "Ne pas trop serrer le tube de selle ; consulter la notice avant tout démontage intérieur.")
    ])

    static let wallball = Equipment(id: "wallball", name: "Wall ball / medicine ball Rogue", brand: "Rogue Fitness", symbol: "circle.fill", summary: "Diagnostic, nettoyage et reprise éventuelle d'une couture locale.", procedures: [
        Procedure(id: "wall-inspect", title: "Contrôler et nettoyer", frequency: "Après usage / avant toute réparation", steps: [
            s("1", "Identifier", "Relever marque, poids affiché, modèle et date d'achat. Photographier toute zone abîmée et retirer le ballon du service."),
            s("2", "Inspecter", "Examiner toute la couture et l'enveloppe : déchirure, garniture visible, déformation et humidité. Peser le ballon et comparer au poids indiqué."),
            s("3", "Nettoyer", "Essuyer la surface avec un chiffon et un nettoyant doux compatible avec le vinyle ; ne pas détremper la couture, puis laisser sécher complètement."),
            s("4", "Décider", "Pour quelques points ouverts avec enveloppe intacte, consulter la fiche réparation après vérification de la garantie. En cas de fuite, déchirure, déformation ou poids anormal, laisser hors service et demander un avis au fabricant.")
        ], source: "https://www.roguefitness.com/fr/rogue-kg-medicine-balls", caution: "Les medicine balls Rogue sont cousus et garnis : ne pas chercher une valve ou une chambre à air sans avoir identifié le modèle exact."),
        Procedure(id: "wall-repair", title: "Reprendre une couture locale", frequency: "Seulement après diagnostic et accord du client", steps: [
            s("1", "Vérifier la garantie", "Contrôler facture et conditions de garantie ; contacter Rogue avant toute modification d'un produit potentiellement couvert."),
            s("2", "Valider la réparabilité", "Intervenir uniquement sur quelques points de couture ouverts avec enveloppe intacte, garniture sèche et poids stable. Sinon, proposer un remplacement ou un avis du fabricant."),
            s("3", "Préparer", "Retirer le ballon du service. Nettoyer et sécher la zone. Photographier l'ancienne couture et choisir un fil résistant compatible avec l'enveloppe."),
            s("4", "Recoudre", "Avec une aiguille courbe de tapissier, reprendre les trous existants et le trajet des points d'origine, en reprenant aussi les points intacts de chaque côté. Garder les bords joints sans percer la garniture ni créer de nouveaux trous inutiles."),
            s("5", "Contrôler", "Nouer et rentrer le fil ; vérifier toute la périphérie, la tenue de la couture, l'absence de fuite de garniture, la forme et le poids. Tester progressivement hors public et consigner l'intervention ; maintenir hors service si le doute subsiste.")
        ], source: "https://www.roguefitness.com/fr/warranty", caution: "Méthode de couture d'atelier, non fournie ni approuvée par Rogue : aucune remise en service sans contrôle de tenue. Une déchirure du vinyle, une fuite ou un remplissage déplacé demandent l'avis du fabricant ou le remplacement.")
    ])

    static let equipment: [Equipment] = [
        Equipment(id: "bar", name: "Barre olympique Rogue", brand: "Rogue Fitness", symbol: "dumbbell.fill", summary: "Moletage, rouille légère, manchons et circlips selon modèle.", procedures: [barClean, barSleeve]),
        rower, skierg, bikeerg, wallball,
        Equipment(id: "cable-machine", name: "Machines à poulies et à charges", brand: "Salle de musculation", symbol: "figure.strengthtraining.traditional", summary: "Câbles, poulies, poids, fixations, sellerie et étiquettes de sécurité.", procedures: [
            Procedure(id: "cable-inspection", title: "Inspection et entretien de base", frequency: "À chaque intervention / selon notice constructeur", steps: [
                s("1", "Identifier", "Photographier l’étiquette et relever marque, modèle et numéro de série ; consulter la notice de cette version avant de démonter."),
                s("2", "Mettre hors service si anomalie", "En cas de câble effiloché, attache endommagée, goupille défectueuse ou jeu anormal, signaler la machine et empêcher son utilisation jusqu’à réparation."),
                s("3", "Contrôler et nettoyer", "Examiner les câbles, poulies, attaches, tiges de guidage, pile de poids, selle et visserie accessibles ; nettoyer les surfaces conformément à la notice."),
                s("4", "Noter par pièce", "Dans la fiche de la salle, indiquer OK, À surveiller, Pas OK ou À remplacer pour chaque élément, avec la référence exacte si elle est connue."),
                s("5", "Commander et vérifier", "Chercher la pièce à partir de la marque, du modèle et du numéro de série dans la documentation du fabricant ; effectuer et tracer le contrôle après réparation.")
            ], source: "https://support.lifefitness.com/hc/en-us/articles/27470776939287-Strength-Preventative-Maintenance", caution: "Guide d’inspection général : pièces, serrages et lubrifiants varient selon la machine. Ne pas remettre en service une machine présentant un défaut sur ses câbles ou attaches.")
        ]),
        Equipment(id: "echo", name: "Echo Bike", brand: "Rogue Fitness", symbol: "bicycle", summary: "Vélo à courroie : nettoyage et inspection sans huile de chaîne.", procedures: [
            Procedure(id: "echo-clean", title: "Nettoyer et contrôler", frequency: "Après usage / périodiquement", steps: [s("1", "Essuyer", "Nettoyer poignées, selle, cadre et commandes au chiffon légèrement humidifié, sans asperger l'écran."), s("2", "Dépoussiérer", "Aspirer la poussière autour de la cage de ventilation sans toucher les pièces mobiles."), s("3", "Inspecter", "Vérifier pédales, manivelles, fixations visibles et bruits ; pour courroie et pièces internes, identifier la version et ouvrir la documentation Rogue correspondante.")], source: "https://guides.roguefitness.com/c/Echo_Bike", caution: "Echo Bike à courroie : ne pas appliquer d'huile de chaîne sur la courroie. La procédure interne dépend de la version.")
        ]),
        Equipment(id: "assaultclassic", name: "AssaultBike Classic", brand: "Assault Fitness", symbol: "bicycle", summary: "Version à chaîne : distinguer clairement des versions à courroie.", procedures: [
            Procedure(id: "assault-classic", title: "Entretien de base", frequency: "Après usage / inspection périodique", steps: [s("1", "Nettoyer", "Essuyer poignées, selle et cadre ; sécher les traces de sueur."), s("2", "Inspecter", "Contrôler vis, pédales, jeu et bruits ; inspecter la chaîne et ses carters sans toucher une transmission en mouvement."), s("3", "Réglage", "Si la chaîne est détendue ou bruyante, identifier la version et suivre le guide constructeur pour tension et lubrification avant d'intervenir.")], source: "https://www.assaultfitness.com/bikes/assault-bike-classic/", caution: "La quantité et le type de lubrifiant demandent la notice de la version exacte. Arrêter l'usage si la transmission est endommagée.")
        ]),
        Equipment(id: "assaultprox", name: "AssaultBike Pro X", brand: "Assault Fitness", symbol: "bicycle", summary: "Version à courroie à deux étages.", procedures: [
            Procedure(id: "assault-prox", title: "Nettoyage et inspection", frequency: "Après usage / inspection périodique", steps: [s("1", "Essuyer", "Nettoyer cadre, selle, poignées et console avec un chiffon ; sécher."), s("2", "Dépoussiérer", "Aspirer la grille de ventilation sans contact avec les pièces mobiles."), s("3", "Contrôler", "Vérifier fixations et bruits ; consulter le support Assault Fitness pour une intervention sur la courroie.")], source: "https://www.assaultfitness.com/bikes/assault-bike-pro-x/", caution: "Transmission par courroie : ne pas appliquer d'huile de chaîne.")
        ])
    ]

    static let supplies: [Supply] = [
        Supply(id: "kit", name: "Rogue Barbell Cleaning Kit", category: "Barres", usage: "Brosse nylon + huile 3-IN-ONE pour moletage et protection", url: "https://www.roguefitness.com/fr/rogue-barbell-cleaning-kit-eu", note: "Choix simple pour débuter les barres Rogue ; essuyer l'excédent d'huile."),
        Supply(id: "brush", name: "Barbell Rescue Nylon Brush", category: "Barres", usage: "Brosse nylon enveloppante pour retirer la magnésie", url: "https://www.roguefitness.com/fr/barbell-rescue-nylon-brush-black", note: "Privilégier nylon sur une finition inconnue."),
        Supply(id: "circlip", name: "Pince à circlips + lunettes", category: "Outils", usage: "Démontage des manchons Rogue à circlip", url: "https://guides.roguefitness.com/Guide/How+to+Disassemble+a+Barbell/17", note: "Le lien montre l'outil requis et la procédure ; vérifier la compatibilité de la barre."),
        Supply(id: "oil", name: "Huile de chaîne Concept2 3-IN-ONE", category: "Lubrifiants", usage: "Chaîne de RowErg / Model D et E", url: "https://www.concept2.com/product/871", note: "Vérifier les frais et la disponibilité en France ; huile minérale purifiée ou 20W aussi admises par Concept2."),
        Supply(id: "foam", name: "U-Sport Fitness & Gym Cleaner 400 ml", category: "Nettoyants", usage: "Mousse nettoyante pour surfaces compatibles", url: "https://www.physiosupplies.fr/nettoyant-pour-fitness-et-salle-de-sport-u-sport", note: "Nettoyant moussant, sans allégation de désinfection vérifiée ; tester sur peinture et plastique. Appliquer sur chiffon près des mécanismes."),
        Supply(id: "disinfect", name: "Désinfectant compatible équipements sportifs", category: "Désinfection", usage: "Surfaces de contact après détergence", url: "https://guides.roguefitness.com/Guide/Barbell+Cleaning+Guide/10", note: "Choisir un produit vendu en France avec fiche biocide, matériaux compatibles et temps de contact vérifiables. Éviter alcool, phénols, javel et ammoniaque sur barres Rogue selon leur guide."),
        Supply(id: "cloth", name: "Chiffons microfibres non pelucheux", category: "Outils", usage: "Essuyage, séchage et finition", url: "https://www.roguefitness.com/fr/replacement-parts/cleaning-maintenance", note: "Prévoir des chiffons séparés pour détergent, désinfectant et huile."),
        Supply(id: "vacuum", name: "Aspirateur à embout brosse souple", category: "Outils", usage: "Poussière dans les cages de ventilation accessibles", url: "https://www.concept2.com/support/indoor-rowers/model-d/maintenance", note: "Un aspirateur classique avec flexible et brosse douce convient ; suivre l'ouverture du volant du modèle exact.")
    ]
}

struct MainView: View {
    var body: some View {
        TabView {
            NavigationStack { DashboardView() }
                .tabItem { Label("Accueil", systemImage: "house.fill") }
            NavigationStack { FacilityListView() }
                .tabItem { Label("Clients", systemImage: "building.2.fill") }
            NavigationStack { PlanningView() }
                .tabItem { Label("Planning", systemImage: "calendar") }
            NavigationStack { EquipmentList() }
                .tabItem { Label("Technique", systemImage: "wrench.adjustable.fill") }
            NavigationStack { SupplyList() }
                .tabItem { Label("Produits", systemImage: "bag.fill") }
        }
        .toolbarBackground(GymStyle.ink, for: .tabBar)
        .background(GymStyle.background.ignoresSafeArea())
        .toolbarBackground(.visible, for: .tabBar)
    }
}

struct ConsoleAction: Identifiable {
    let title: String
    let path: String
    let result: String
    var id: String { title }
}

struct ConsoleGuide: Identifiable {
    let id: String
    let title: String
    let forMachines: String
    let actions: [ConsoleAction]
    let notes: [String]
    let sources: [(String, String)]
}

enum ConsoleCatalog {
    static func action(_ title: String, _ path: String, _ result: String) -> ConsoleAction {
        ConsoleAction(title: title, path: path, result: result)
    }
    static let guides: [ConsoleGuide] = [
        ConsoleGuide(id: "pm5", title: "Concept2 · PM5", forMachines: "RowErg, SkiErg, BikeErg équipés d’un PM5. Identifie d’abord la console sur la machine.", actions: [
            action("Vérifier les piles", "Menu principal → More Options → Utilities → Battery", "Le niveau des deux piles D est affiché en pourcentage."),
            action("Version, modèle de moniteur", "Menu principal → More Options → Utilities → More Utilities → Product ID", "Relève la version du micrologiciel et le type de machine affichés ; ne confonds pas ce numéro avec l’étiquette du châssis."),
            action("Compteur de mètres", "Menu principal → More Options → Utilities → More Utilities → Product ID → More information", "Les mètres cumulés s’affichent en bas ; ce compteur peut être réinitialisé ou lié à un moniteur remplacé."),
            action("Résistance / drag factor", "Menu principal → More Options → Display Drag Factor → effectuer quelques mouvements", "Note la valeur affichée. Elle dépend entre autres de l’état du volant et du réglage du volet."),
            action("Étalonnage BikeErg uniquement", "Menu principal → More Options → Utilities → Calibration Utilities", "Suis les instructions à l’écran du BikeErg ; ce parcours ne concerne pas le rameur ni le SkiErg.")
        ], notes: ["Les libellés anglais correspondent à la notice Concept2 ; la langue du moniteur peut être différente.", "La photo de l’étiquette et la référence des pièces sont conservées sur la fiche de chaque machine."], sources: [
            ("Guide officiel PM5", "https://www.concept2.com/support/monitors/pm5/how-to-use"),
            ("Maintenance et étalonnage BikeErg", "https://www.concept2.com/support/bikeerg/maintenance")
        ]),
        ConsoleGuide(id: "pm4", title: "Concept2 · PM4", forMachines: "Anciennes machines Concept2 équipées d’un PM4. Le PM4 peut avoir un pack rechargeable ou des piles D.", actions: [
            action("État de la batterie", "Menu principal → More Options → Utilities → Battery", "Avec piles D : pourcentage ; avec pack rechargeable : indication qualitative telle que Low ou Very Full."),
            action("Identification et version", "Menu principal → More Options → Utilities → More Utilities → Product ID", "Note la version affichée pour identifier le moniteur et sa compatibilité.")
        ], notes: ["La batterie rechargeable PM4 et les piles D ne donnent pas le même affichage. Vérifie le type de boîtier avant de conclure qu’une valeur manque."], sources: [
            ("Guide officiel PM4", "https://www.concept2.com/support/monitors/pm4/how-to-use")
        ]),
        ConsoleGuide(id: "pm3", title: "Concept2 · PM3", forMachines: "Rameurs et SkiErg plus anciens dont la console porte la mention PM3.", actions: [
            action("Compteur de mètres", "Menu principal → More Options → Utilities → Product ID → More information", "Les mètres cumulés s’affichent ; un changement de console ou une réinitialisation peut rendre cette valeur trompeuse."),
            action("Résistance / drag factor", "Menu principal → More Options → Display Drag Factor → tirer quelques fois", "Relève la valeur indiquée sur le moniteur."),
            action("Contrôle des piles", "Identifier le PM3 et ouvrir son guide officiel ci-dessous → Battery Information", "La version du micrologiciel peut modifier l’organisation des menus. Ne pas appliquer les instructions du PM5 sans vérifier.")
        ], notes: ["Les moniteurs anciens peuvent afficher d’autres menus selon leur version logicielle."], sources: [
            ("Guide officiel PM3", "https://www.concept2.com/support/monitors/pm3/how-to-use")
        ]),
        ConsoleGuide(id: "rogue-m2", title: "Rogue · console M2", forMachines: "Echo Rower, Echo SKI et Echo Bike uniquement lorsque la console porte l’indication M2.", actions: [
            action("Niveau des piles", "Main Menu → More Options → Information → Battery", "Le pourcentage de batterie restant s’affiche."),
            action("Version, matériel et numéro du moniteur", "Main Menu → More Options → Information → Product ID", "Note le modèle, les versions firmware, BLE et matériel, et le numéro de la console."),
            action("Résistance : rameur / ski seulement", "Main Menu → More Options → Drag Factor → tirer quelques fois", "La valeur s’affiche après quelques tractions. Cette fonction n’est pas disponible pour l’Echo Bike."),
            action("Diagnostic : rameur / ski", "Main Menu → More Options → Health Check → suivre l’écran → Select", "Test diagnostique prévu par Rogue ; conserver le résultat pour leur support."),
            action("Réglage date et heure", "Main Menu → More Options → Utilities → Date and Time", "Régler avec Up / Down et Select, puis valider avec OK.")
        ], notes: ["Le moniteur M2 du rameur et du ski utilise un générateur et deux piles D de secours. L’Echo Bike M2 fonctionne avec deux piles D.", "La console Echo Bike V2/V3 peut être d’une autre génération : vérifie physiquement la version avant d’utiliser ces menus."], sources: [
            ("Guide officiel Rogue M2", "https://www.roguefitness.com/fr/rogue-m2-monitor-user-guide")
        ]),
        ConsoleGuide(id: "rogue-legacy", title: "Rogue · Echo Bike V2/V3, autre console", forMachines: "Echo Bike V2 et V3 sans identification M2 ; la console peut varier suivant la génération et les mises à niveau.", actions: [
            action("Identifier la console", "Lire l’étiquette du boîtier et photographier sa face avant", "Note la génération exacte avant toute recherche de menu ou de pièce."),
            action("Accès aux piles", "Consulter la notice de montage de la génération identifiée → compartiment à l’arrière de la console", "Contrôler l’état des piles selon la notice ; aucun chemin vers un pourcentage n’est affirmé pour ces consoles.")
        ], notes: ["La fiche M2 ne s’applique pas automatiquement aux consoles antérieures. Vérifie la version et les boutons présents."], sources: [
            ("Notice officielle Echo Bike V3", "https://assets.roguefitness.com/instructions/IP0895/IP0895_CUST_INSTR_V2"),
            ("Catalogue Rogue des pièces Echo Bike", "https://www.roguefitness.com/fr/replacement-parts/echo-bike")
        ]),
        ConsoleGuide(id: "assault", title: "Assault Fitness · consoles par modèle", forMachines: "AssaultBike Classic, Pro X, Elite, AssaultRower et AssaultRunner : les consoles diffèrent.", actions: [
            action("Identifier le modèle", "Photographier l’étiquette du châssis et la face avant de la console", "Associer les commandes et pièces à la version exacte figurant sur la notice."),
            action("Piles et diagnostic", "Ouvrir le manuel de la version exacte ci-dessous → chapitre Console / Batteries", "Suivre les commandes et le compartiment montrés par le fabricant. Aucune séquence unique de pourcentage n’est confirmée pour toute la gamme.")
        ], notes: ["Les notices et vues éclatées sont séparées par Classic, Pro X, Elite, Rower et Runner sur le portail officiel du distributeur européen."], sources: [
            ("Notices Assault par modèle et vues éclatées", "https://assaultfitness.de/gb/content/13-manuals"),
            ("Pièces Assault par modèle", "https://assaultfitness.de/gb/43-spare-parts")
        ])
    ]
}

struct ConsoleGuideView: View {
    let guide: ConsoleGuide
    var body: some View {
        List {
            Section("Appareils compatibles") { Text(guide.forMachines) }
            Section("Commandes et relevés") {
                ForEach(guide.actions) { action in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(action.title).font(.headline)
                        Text(action.path).font(.subheadline.bold()).foregroundStyle(GymStyle.orange)
                        Text(action.result).font(.subheadline).foregroundStyle(.secondary)
                    }.padding(.vertical, 7)
                }
            }
            Section("Précisions") {
                ForEach(guide.notes, id: \.self) { Text($0).font(.subheadline) }
            }
            Section("Notices constructeur") {
                ForEach(guide.sources.indices, id: \.self) { index in
                    if let url = URL(string: guide.sources[index].1) {
                        Link(destination: url) { Label(guide.sources[index].0, systemImage: "arrow.up.right.square") }
                    }
                }
            }
        }
        .navigationTitle(guide.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EquipmentList: View {
    @State private var search = ""
    private var filtered: [Equipment] {
        search.isEmpty ? Catalog.equipment : Catalog.equipment.filter {
            $0.name.localizedCaseInsensitiveContains(search) || $0.brand.localizedCaseInsensitiveContains(search)
        }
    }
    var body: some View {
        List {
            Section {
                Label("Fiches d'entretien et suivi personnel, sans connexion.", systemImage: "checkmark.shield")
                    .font(.subheadline)
                NavigationLink { ErgoMaintenanceHomeView() } label: {
                    Label("Entretien ergos · vidéos", systemImage: "play.rectangle.on.rectangle.fill")
                }
                NavigationLink { SparePartsView() } label: {
                    Label("Pièces détachées · catalogues et références", systemImage: "shippingbox.fill")
                }
                NavigationLink { HistoryView() } label: {
                    Label("Historique technique", systemImage: "clock.arrow.circlepath")
                }
            }
            Section("Consoles · piles et diagnostics") {
                ForEach(ConsoleCatalog.guides) { guide in
                    NavigationLink { ConsoleGuideView(guide: guide) } label: {
                        Label(guide.title, systemImage: "display")
                    }
                }
            }
            ForEach(filtered) { equipment in
                NavigationLink(value: equipment.id) {
                    HStack(spacing: 14) {
                        Image(systemName: equipment.symbol).font(.title2).frame(width: 42, height: 42)
                            .foregroundStyle(.white).background(GymStyle.orange.gradient, in: RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(equipment.name).font(.headline)
                            Text(equipment.brand).font(.caption).foregroundStyle(.secondary)
                            Text(equipment.summary).font(.caption).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 5)
                }
            }
        }
        .navigationTitle("GymRénov")
        .scrollContentBackground(.hidden)
        .background(GymBackdrop())
        .searchable(text: $search, prompt: "Barre, rameur, SkiErg…")
        .navigationDestination(for: String.self) { id in
            if let equipment = Catalog.equipment.first(where: { $0.id == id }) { EquipmentDetail(equipment: equipment) }
        }
    }
}

struct EquipmentDetail: View {
    let equipment: Equipment
    var body: some View {
        List {
            if let references = Catalog.equipmentPhotos[equipment.id] {
                Section("Photos des modèles") {
                    ForEach(references) { reference in ManufacturerPhoto(reference: reference) }
                }
            }
            Section {
                Label(equipment.summary, systemImage: equipment.symbol)
                    .font(.subheadline)
            }
            if let tools = Catalog.tools[equipment.id] {
                Section("Outillage à préparer") {
                    ForEach(tools, id: \.self) { tool in
                        Label(tool, systemImage: "wrench.and.screwdriver")
                            .font(.subheadline)
                    }
                }
            }
            Section("Procédures") {
                ForEach(equipment.procedures) { procedure in
                    NavigationLink {
                        ProcedureView(equipment: equipment, procedure: procedure)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(procedure.title).font(.headline)
                            Text(procedure.frequency).font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                }
            }
        }
        .navigationTitle(equipment.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

@MainActor
final class ManufacturerPhotoLoader: ObservableObject {
    @Published var photo: UIImage?
    private var provider: LPMetadataProvider?

    func fetch(_ url: URL) {
        provider?.cancel()
        photo = nil
        let request = LPMetadataProvider()
        provider = request
        request.startFetchingMetadata(for: url) { [weak self] metadata, _ in
            guard let image = metadata?.imageProvider else { return }
            _ = image.loadObject(ofClass: UIImage.self) { object, _ in
                Task { @MainActor [weak self] in self?.photo = object as? UIImage }
            }
        }
    }
}

struct ManufacturerPhoto: View {
    let reference: ProductReference
    @StateObject private var loader = ManufacturerPhotoLoader()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let url = reference.photoURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 165)
                    case .empty:
                        ProgressView("Chargement de la photo…").frame(maxWidth: .infinity).frame(height: 100)
                    case .failure:
                        if let fallback = loader.photo {
                            Image(uiImage: fallback)
                                .resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 165)
                        } else {
                            Label("Photo indisponible · ouvrir la fiche fabricant", systemImage: "photo")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    @unknown default:
                        EmptyView()
                    }
                }
                .accessibilityLabel("Photo fabricant : \(reference.title)")
            } else if let photo = loader.photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 165)
                    .accessibilityLabel("Photo fabricant : \(reference.title)")
            } else {
                Label("Aperçu indisponible · voir la photo du fabricant", systemImage: "photo")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Link(destination: reference.url) {
                Label(reference.title, systemImage: "arrow.up.right.square")
                    .font(.subheadline)
            }
        }
        .padding(.vertical, 6)
        .task(id: reference.url) { loader.fetch(reference.url) }
    }
}

struct ProcedureView: View {
    @EnvironmentObject private var store: MaintenanceStore
    let equipment: Equipment
    let procedure: Procedure
    @State private var checked: Set<String> = []
    @State private var note = ""
    @State private var saved = false

    var body: some View {
        Form {
            Section {
                Text(procedure.frequency).foregroundStyle(.secondary)
                Label(procedure.caution, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).font(.subheadline)
            }
            Section("Étapes · \(checked.count)/\(procedure.steps.count)") {
                ForEach(procedure.steps) { step in
                    Button {
                        if !checked.insert(step.id).inserted { checked.remove(step.id) }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: checked.contains(step.id) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(checked.contains(step.id) ? Color.green : Color.secondary)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(step.title).font(.headline).foregroundStyle(.primary)
                                Text(step.detail).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }.padding(.vertical, 5)
                    }.buttonStyle(.plain)
                }
            }
            Section("Notice officielle") {
                if let url = URL(string: procedure.source) {
                    Link(destination: url) { Label("Ouvrir la procédure du fabricant", systemImage: "arrow.up.right.square") }
                }
            }
            Section("Compte rendu") {
                TextField("Note (référence, état, pièce à commander…)", text: $note, axis: .vertical)
                    .lineLimit(2...5)
                Button("Enregistrer l'entretien") {
                    store.add(equipment: equipment.name, procedure: procedure.title, note: note)
                    saved = true
                }
                .disabled(checked.count != procedure.steps.count || saved)
                if saved { Label("Entretien enregistré", systemImage: "checkmark.seal.fill").foregroundStyle(.green) }
            }
        }
        .navigationTitle(procedure.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SupplyList: View {
    var body: some View {
        List {
            Section {
                Text("Liens vers produits ou notices. Vérifie disponibilité, livraison en France et compatibilité avant achat.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(Array(Set(Catalog.supplies.map(\.category))).sorted(), id: \.self) { category in
                Section(category) {
                    ForEach(Catalog.supplies.filter { $0.category == category }) { supply in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(supply.name).font(.headline)
                            if let photo = Catalog.supplyPhotos[supply.id] {
                                ManufacturerPhoto(reference: photo)
                            }
                            Text(supply.usage).font(.subheadline)
                            Text(supply.note).font(.caption).foregroundStyle(.secondary)
                            if let url = URL(string: supply.url) {
                                Link(destination: url) { Label("Voir le produit ou la notice", systemImage: "arrow.up.right.square") }
                                    .font(.subheadline)
                            }
                        }.padding(.vertical, 5)
                    }
                }
            }
        }
        .navigationTitle("Matériel & produits")
        .scrollContentBackground(.hidden)
        .background(GymBackdrop())
    }
}

struct HistoryView: View {
    @EnvironmentObject private var store: MaintenanceStore
    var body: some View {
        List {
            if store.records.isEmpty {
                ContentUnavailableView("Aucun entretien", systemImage: "clock", description: Text("Coche toutes les étapes d'une procédure pour l'enregistrer ici."))
            } else {
                ForEach(store.records) { record in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.equipment).font(.headline)
                        Text(record.procedure).font(.subheadline)
                        Text(record.date, format: .dateTime.day().month().year().hour().minute())
                            .font(.caption).foregroundStyle(.secondary)
                        if !record.note.isEmpty { Text(record.note).font(.caption) }
                    }.padding(.vertical, 4)
                }.onDelete(perform: store.remove)
            }
        }.navigationTitle("Historique")
    }
}
