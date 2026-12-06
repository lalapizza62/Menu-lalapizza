import SwiftUI

// MARK: - Pièces détachées : catalogues, schémas éclatés, références connues et pièces notées
//
// Les prix sont ceux affichés le 24 novembre 2026, hors livraison : ils changent, à vérifier avant commande.

struct PartShop: Identifiable {
    let title: String
    let address: String
    let priceNote: String
    var id: String { address }
    var url: URL? { URL(string: address) }
}

struct KnownPart: Identifiable {
    let id: String
    let name: String
    let reference: String
    let specs: String
    let check: String
    let shops: [PartShop]
}

struct SparePartsGroup: Identifiable {
    let id: String
    let title: String
    let brand: String
    let symbol: String
    let catalogs: [MachineDocument]
    let schematics: [MachineDocument]
    let highlights: String
    let known: [KnownPart]
    let note: String
}

enum SparePartsCatalog {
    private static func doc(_ title: String, _ url: String) -> MachineDocument { MachineDocument(title: title, address: url) }

    static let concept2Screw = KnownPart(
        id: "c2-1276",
        name: "Vis longue inox de la cage de roue (maintient les deux coques)",
        reference: "1276",
        specs: "Filetage 10-24 UNC, longueur 76,2 mm sous tête. Ce n’est pas du M5, même si le diamètre est proche.",
        check: "Mesure la vis : environ 7,6 cm sous la tête.",
        shops: [
            PartShop(title: "Fit Services Team · kit 4 vis + 4 écrous (rameurs D1, D2 et E)",
                     address: "https://www.fitservicesteam.com/kit-4-vis-et-ecrous-pour-cage-pour-modele-d-et-e-cpt-kitviscage.html",
                     priceNote: "2,50 € affichés le 24/11/2026, hors livraison"),
            PartShop(title: "Incept Sport · vis 1276 à l’unité (rameurs D/E et SkiErg)",
                     address: "https://www.incept-sport.fr/shop/1276-vis-de-cage-de-roue-modele-d-e-skierg-4170",
                     priceNote: "0,40 € affiché le 24/11/2026, hors livraison ; écrou 327 à demander séparément")
        ])

    static let concept2Nut = KnownPart(
        id: "c2-327",
        name: "Écrou inox assorti à la vis 1276",
        reference: "327",
        specs: "Filetage 10-24 UNC.",
        check: "Fourni dans le kit Fit Services Team ; chez Incept, à demander avec la vis.",
        shops: [])

    static let groups: [SparePartsGroup] = [
        SparePartsGroup(
            id: "c2-rower", title: "Rameur Concept2 (RowErg / Model D, E et anciens)", brand: "Concept2", symbol: "figure.rower",
            catalogs: [doc("Incept Sport · chercher et commander les pièces (RowErg / Model D noir)", "https://www.incept-sport.fr/rameur-d-noir"),
                       doc("Boutique officielle Concept2 Europe · pièces (prix en euros)", "https://shop-nl.concept2.com/gb/53-parts")],
            schematics: [doc("Schéma éclaté RowErg Standard · PDF", "https://www.incept-sport.fr/documents/content/FrrPrSNrSgy98_tXPYTrgQob3?download=0"),
                         doc("Schémas des rameurs C, D1, D2, E, Dynamic, Standard et Tall", "https://www.incept-sport.fr/documents/1jiwVlcyRvW2C8wc2hZ5mgoad")],
            highlights: "Vis et écrous de cage, chaîne, poignée, siège et galets, sangles et cale-pieds, rail, cordon de rappel, pignon, console.",
            known: [concept2Screw, concept2Nut],
            note: "Vérifie le modèle (D, E, Dynamic…) et l’année de fabrication avant de commander : les pièces changent selon la génération."),
        SparePartsGroup(
            id: "c2-ski", title: "SkiErg Concept2 (V1 et V2)", brand: "Concept2", symbol: "figure.skiing.downhill",
            catalogs: [doc("Incept Sport · pièces détachées SkiErg V2", "https://www.incept-sport.fr/pieces-detachees-skierg-v2"),
                       doc("Boutique officielle Concept2 Europe · pièces", "https://shop-nl.concept2.com/gb/53-parts")],
            schematics: [doc("Schéma et liste des références SkiErg V2 · PDF officiel", "https://cms.concept2.com/sites/default/files/pdf/us/skierg/skierg2_master_schematic.pdf"),
                         doc("Schémas SkiErg V1 et V2", "https://www.incept-sport.fr/documents/b8f6D-3vSRWlxFyvFFm33Aob8"),
                         doc("Plateforme du SkiErg V2 · schéma et pièces du socle", "https://cms.concept2.com/sites/default/files/pdf/us/skierg/skierg2_schematic_floorstand.pdf"),
                         doc("Schéma SkiErg avec nomenclature (vis 1276 / écrou 327)", "https://www.concept.se/storage/ma/55d870b812264e8a9a5069d75453be33/c9f4dbf51d94477dba5d0157df299263/pdf/D718DD2B862DA0971E2B20A79B7318D91895F0DA/SkiErg_Schematic.pdf")],
            highlights: "Poignées, cordes de poignée, cordons élastiques internes, poulies, vis de cage, socle et plateforme, console.",
            known: [concept2Screw, concept2Nut],
            note: "Le PDF officiel du SkiErg V2 comprend la nomenclature complète. V1 et V2 n’ont pas les mêmes pièces."),
        SparePartsGroup(
            id: "c2-bike", title: "BikeErg Concept2", brand: "Concept2", symbol: "bicycle",
            catalogs: [doc("Incept Sport · pièces détachées BikeErg", "https://www.incept-sport.fr/pieces-detachees-bikeerg"),
                       doc("Boutique officielle Concept2 Europe · pièces", "https://shop-nl.concept2.com/gb/53-parts")],
            schematics: [doc("Schéma éclaté BikeErg · PDF", "https://www.incept-sport.fr/documents/content/NlXEerDkRQ-0hH5ScJJHBQoa4?download=0")],
            highlights: "Pédales, manivelles, selle et tige de selle, guidon, courroie, cage de roue, visserie, console.",
            known: [],
            note: "Repère le numéro « PN » sur le schéma, puis cherche ce numéro seul dans la recherche Incept."),
        SparePartsGroup(
            id: "c2-strength", title: "StrengthErg Concept2", brand: "Concept2", symbol: "dumbbell",
            catalogs: [doc("Boutique officielle Concept2 Europe · pièces (choisir le StrengthErg)", "https://shop-nl.concept2.com/gb/53-parts")],
            schematics: [doc("Notices et schémas StrengthErg", "https://www.concept2.com/support/strengtherg")],
            highlights: "Sangle, poignée, visserie et console selon le schéma du fabricant.",
            known: [],
            note: "Pas encore de catalogue français identifié : passe par la boutique Concept2 Europe ou demande à Incept."),
        SparePartsGroup(
            id: "rogue-echo-bike", title: "Rogue Echo Bike", brand: "Rogue", symbol: "bicycle",
            catalogs: [doc("Catalogue officiel Rogue France · pièces Echo Bike", "https://www.roguefitness.com/fr/replacement-parts/echo-bike")],
            schematics: [doc("Notice de montage Echo Bike V3 · vue des pièces", "https://assets.roguefitness.com/instructions/IP0895/IP0895_CUST_INSTR_V2")],
            highlights: "Courroie, pédales, manivelles, biellettes, axe, selle, tige et bagues de selle, roulettes, console, visserie.",
            known: [],
            note: "Confirme la version (V2 ou V3) avant de choisir les références : les pièces ne sont pas toutes compatibles."),
        SparePartsGroup(
            id: "rogue-echo-rower", title: "Rogue Echo Rower", brand: "Rogue", symbol: "figure.rower",
            catalogs: [doc("Catalogue officiel Rogue France · pièces Echo Rower", "https://www.roguefitness.com/fr/replacement-parts/echo-rower")],
            schematics: [doc("Fiche et notice Echo Rower", "https://www.roguefitness.com/fr/rogue-echo-rower-eu")],
            highlights: "Kit de rail, chaîne, axe principal, repose-pieds, siège et galets, console.",
            known: [],
            note: "Prix et stock différents selon le site Rogue du pays."),
        SparePartsGroup(
            id: "rogue-echo-ski", title: "Rogue Echo SKI", brand: "Rogue", symbol: "figure.skiing.downhill",
            catalogs: [doc("Catalogue officiel Rogue · pièces Echo SKI", "https://www.roguefitness.com/fr/en/replacement-parts/echo-ski")],
            schematics: [doc("Fiche et notice Echo SKI", "https://www.roguefitness.com/fr/rogue-echo-ski-eu")],
            highlights: "Volant, cadre du socle, console M2 SKI, poignées et cordes, visserie.",
            known: [],
            note: "Page Rogue en anglais sur le site français."),
        SparePartsGroup(
            id: "assault-runner", title: "AssaultRunner (Pro, Classic, Elite)", brand: "Assault Fitness", symbol: "figure.run",
            catalogs: [doc("Catalogue des pièces AssaultRunner", "https://assaultfitness.de/gb/44-spareparts")],
            schematics: [doc("Notices et vues éclatées Assault · choisir le modèle", "https://assaultfitness.de/gb/content/13-manuals")],
            highlights: "Rouleau avant, galets de guidage, carters, console, capteur et câbles, roulettes, pieds, kit de visserie.",
            known: [],
            note: "Vérifie Classic, Pro ou Elite sur l’étiquette avant de commander."),
        SparePartsGroup(
            id: "assault-bike", title: "AssaultBike (Classic, Pro X, Elite)", brand: "Assault Fitness", symbol: "bicycle",
            catalogs: [doc("Catalogue des pièces Assault Europe", "https://assaultfitness.de/gb/44-spareparts"),
                       doc("Pièces et accessoires AssaultBike · site officiel (prix en dollars)", "https://www.assaultfitness.com/collections/airbikes-parts-accessories")],
            schematics: [doc("Notices et vues éclatées Assault · choisir le modèle", "https://assaultfitness.de/gb/content/13-manuals")],
            highlights: "Chaîne ou courroie selon la version, pédales, manivelles, bras, selle, ventilateur, console, visserie.",
            known: [],
            note: "Classic (chaîne) et Pro X / Elite n’ont pas la même transmission : confirme le modèle."),
        SparePartsGroup(
            id: "assault-rower", title: "AssaultRower (Pro, Elite)", brand: "Assault Fitness", symbol: "figure.rower",
            catalogs: [doc("Catalogue des pièces Assault Europe", "https://assaultfitness.de/gb/44-spareparts")],
            schematics: [doc("Notices et vues éclatées Assault · choisir le modèle", "https://assaultfitness.de/gb/content/13-manuals")],
            highlights: "Selon le schéma du modèle : siège, rail, sangles, poignée, console.",
            known: [],
            note: "Peu de revendeurs européens identifiés : demande la référence au fabricant si elle n’est pas listée."),
        SparePartsGroup(
            id: "bars", title: "Barres d’haltérophilie", brand: "Rogue", symbol: "dumbbell.fill",
            catalogs: [doc("Composants et kits de barres Rogue", "https://www.roguefitness.com/fr/weightlifting-bars-plates/barbells/barbell-components")],
            schematics: [doc("Guide Rogue : démonter une barre (circlips)", "https://guides.roguefitness.com/Guide/How+to+Disassemble+a+Barbell/17")],
            highlights: "Kits de circlips, rondelles et cales pour certains modèles. Les bagues, roulements et manchons dépendent de la barre.",
            known: [
                KnownPart(id: "rogue-ohio-kit", name: "Ohio Bar 20 kg · kit de fixations", reference: "Ohio Bar Hardware Kit",
                          specs: "Circlips et rondelles pour les Ohio Bar achetées depuis 2015. Ne comprend ni roulements ni manchons.",
                          check: "Contrôle la pastille au bout de la barre (marque, modèle).",
                          shops: [PartShop(title: "Rogue France · Ohio Bar Hardware Kit", address: "https://www.roguefitness.com/fr/ohio-bar-hardware-kit", priceNote: "Prix sur la page Rogue")]),
                KnownPart(id: "rogue-bella-kit", name: "Bella Bar 15 kg · kit de fixations", reference: "Bella Bar Hardware Kit",
                          specs: "Circlips et rondelles. Ne comprend ni roulements ni manchons.",
                          check: "Contrôle la pastille au bout de la barre (marque, modèle).",
                          shops: [PartShop(title: "Rogue France · Bella Bar Hardware Kit", address: "https://www.roguefitness.com/fr/bella-bar-hardware-kit", priceNote: "Prix sur la page Rogue")])
            ],
            note: "Pour compléter la liste des barres d’une box : photographie la pastille au bout de chaque barre (marque et modèle), puis ajoute la barre dans « Mes pièces notées ».")
    ]

    /// Groupes correspondant à une machine de la fiche client.
    static func groups(brand: String, model: String, category: WorkCategory) -> [SparePartsGroup] {
        let b = brand.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let m = model.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let text = b + " " + m
        func pick(_ id: String) -> [SparePartsGroup] { groups.filter { $0.id == id } }
        if category == .bar || m.contains("ohio") || m.contains("bella") || m.contains("barre") { return pick("bars") }
        if b.contains("concept") || m.contains("rowerg") || m.contains("skierg") || m.contains("bikeerg") {
            if m.contains("strength") { return pick("c2-strength") }
            if m.contains("ski") { return pick("c2-ski") }
            if m.contains("bike") { return pick("c2-bike") }
            return pick("c2-rower")
        }
        if text.contains("rogue") || m.contains("echo") {
            if m.contains("rower") { return pick("rogue-echo-rower") }
            if m.contains("ski") { return pick("rogue-echo-ski") }
            if m.contains("bike") || m.contains("echo") { return pick("rogue-echo-bike") }
        }
        if text.contains("assault") {
            if m.contains("runner") { return pick("assault-runner") }
            if m.contains("rower") { return pick("assault-rower") }
            return pick("assault-bike")
        }
        return []
    }
}

// MARK: - Pièces notées par l'utilisateur (sauvegardées et incluses dans l'export JSON)

struct CustomSparePart: Codable, Identifiable, Equatable {
    var id = UUID()
    var machine = ""
    var name = ""
    var reference = ""
    var supplier = ""
    var link = ""
    var price = ""
    var notes = ""
}

enum SparePartsStorage {
    private static let key = "gymrenov.spareparts.custom.v1"
    static func load() -> [CustomSparePart] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([CustomSparePart].self, from: data)) ?? []
    }
    static func save(_ parts: [CustomSparePart]) {
        if let data = try? JSONEncoder().encode(parts) { UserDefaults.standard.set(data, forKey: key) }
    }
}

// MARK: - Écrans

struct SparePartsView: View {
    @State private var search = ""
    @State private var custom = SparePartsStorage.load()
    @State private var editing: CustomSparePart?

    private func matches(_ text: String) -> Bool { search.isEmpty || text.localizedCaseInsensitiveContains(search) }
    private var groups: [SparePartsGroup] {
        SparePartsCatalog.groups.filter { group in
            matches(group.title) || matches(group.brand) || matches(group.highlights)
                || group.known.contains { matches($0.name) || matches($0.reference) }
        }
    }
    private var knownHits: [KnownPart] {
        guard !search.isEmpty else { return [] }
        var seen = Set<String>()
        return SparePartsCatalog.groups.flatMap(\.known).filter { part in
            (matches(part.reference) || matches(part.name)) && seen.insert(part.id).inserted
        }
    }
    private struct GuideHit { let key: String; let group: SparePartsGroup; let guide: PartGuide }
    private var guideHits: [GuideHit] {
        guard !search.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        return SparePartsCatalog.groups.flatMap { group in
            group.guides(matching: search).map { GuideHit(key: group.id + "/" + $0.id, group: group, guide: $0) }
        }
    }
    private var customShown: [CustomSparePart] {
        custom.filter { matches($0.machine) || matches($0.name) || matches($0.reference) || matches($0.supplier) || matches($0.notes) }
    }

    var body: some View {
        List {
            if !knownHits.isEmpty {
                Section("Références trouvées") {
                    ForEach(knownHits) { KnownPartRow(part: $0) }
                }
            }
            if !guideHits.isEmpty {
                Section("Pièces correspondantes · tous les ergos") {
                    ForEach(guideHits, id: \.key) { hit in
                        PartGuideRow(guide: hit.guide, group: hit.group, showGroup: true)
                    }
                }
            }
            Section {
                ForEach(groups) { group in
                    NavigationLink { SparePartsGroupView(group: group, custom: $custom) } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(group.title).font(.headline)
                                Text(group.highlights).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                        } icon: { Image(systemName: group.symbol).foregroundStyle(GymStyle.orange) }
                    }
                }
            } header: { Text("Catalogues et schémas par matériel") }
            Section {
                if customShown.isEmpty {
                    Text("Note ici une pièce trouvée : machine, référence, fournisseur, lien et prix. Elle est incluse dans la sauvegarde JSON.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(customShown) { part in
                    Button { editing = part } label: { CustomPartRow(part: part) }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Supprimer", role: .destructive) { remove(part) }
                        }
                }
                Button { editing = CustomSparePart() } label: { Label("Noter une pièce", systemImage: "plus.circle.fill") }
            } header: { Text("Mes pièces notées · \(custom.count)") }
            Section {
                Label("Ouvre le schéma éclaté du bon modèle.", systemImage: "1.circle")
                Label("Repère le numéro « PN » de la pièce sur le schéma.", systemImage: "2.circle")
                Label("Cherche ce numéro seul chez Incept ou dans le catalogue du fabricant (ex. 1276 pour la vis de cage).", systemImage: "3.circle")
                Label("Vérifie le modèle et l’année de fabrication, et mesure la pièce si possible, avant de commander.", systemImage: "4.circle")
            } header: { Text("Comment retrouver une pièce") } footer: {
                Text("Prix relevés le 24 novembre 2026, hors livraison : ils peuvent changer. Les liens ouvrent Safari.")
            }
        }
        .navigationTitle("Pièces détachées")
        .searchable(text: $search, prompt: "Pièce (ex. chaîne), référence (1276) ou machine")
        .sheet(item: $editing) { part in
            CustomSparePartEditor(part: part) { saved in save(saved) } onDelete: { remove(part) }
        }
        .onAppear { custom = SparePartsStorage.load() }
    }

    private func save(_ part: CustomSparePart) {
        if let index = custom.firstIndex(where: { $0.id == part.id }) { custom[index] = part } else { custom.append(part) }
        SparePartsStorage.save(custom)
    }
    private func remove(_ part: CustomSparePart) {
        custom.removeAll { $0.id == part.id }
        SparePartsStorage.save(custom)
    }
}

struct SparePartsGroupView: View {
    let group: SparePartsGroup
    @Binding var custom: [CustomSparePart]
    @State private var editing: CustomSparePart?
    @State private var query = ""

    private var results: [PartGuide] { group.guides(matching: query) }

    private var mine: [CustomSparePart] { custom.filter { $0.machine == group.title } }

    var body: some View {
        List {
            Section {
                ForEach(results) { guide in PartGuideRow(guide: guide, group: group) }
                if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                    if results.isEmpty {
                        PartSearchFallback(query: query, group: group)
                    } else if let url = group.searchURL(for: query) {
                        Link(destination: url) { Label("Chercher « \(query) » chez \(group.searchSite)", systemImage: "magnifyingglass") }
                    }
                }
            } header: {
                Text(query.isEmpty ? "Pièces de ce matériel · touche une pièce" : "Résultats pour « \(query) »")
            } footer: {
                Text("Tape le nom d’une pièce dans la barre de recherche (ex. chaîne, pédale, siège) : l’explication et les liens s’affichent.")
            }
            Section {
                Text(group.highlights).font(.subheadline)
                Text(group.note).font(.caption).foregroundStyle(GymStyle.orange)
            } header: { Text("Pièces disponibles notamment") }
            Section("Catalogues pour commander") {
                ForEach(group.catalogs) { linkRow($0, symbol: "cart") }
            }
            Section("Schémas et vues éclatées") {
                ForEach(group.schematics) { linkRow($0, symbol: "doc.richtext") }
            }
            if !group.known.isEmpty {
                Section("Références connues") {
                    ForEach(group.known) { KnownPartRow(part: $0) }
                }
            }
            Section {
                ForEach(mine) { part in
                    Button { editing = part } label: { CustomPartRow(part: part) }
                        .buttonStyle(.plain)
                        .swipeActions { Button("Supprimer", role: .destructive) { remove(part) } }
                }
                Button { editing = CustomSparePart(machine: group.title) } label: {
                    Label("Noter une pièce pour ce matériel", systemImage: "plus.circle.fill")
                }
            } header: { Text("Mes pièces notées") }
        }
        .navigationTitle(group.title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Nom de la pièce (ex. chaîne, pédale)")
        .sheet(item: $editing) { part in
            CustomSparePartEditor(part: part) { saved in
                if let index = custom.firstIndex(where: { $0.id == saved.id }) { custom[index] = saved } else { custom.append(saved) }
                SparePartsStorage.save(custom)
            } onDelete: { remove(part) }
        }
    }

    private func remove(_ part: CustomSparePart) {
        custom.removeAll { $0.id == part.id }
        SparePartsStorage.save(custom)
    }

    @ViewBuilder private func linkRow(_ document: MachineDocument, symbol: String) -> some View {
        if let url = document.url {
            Link(destination: url) { Label(document.title, systemImage: symbol) }
        }
    }
}

struct KnownPartRow: View {
    let part: KnownPart
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(part.name).font(.subheadline.bold())
                Spacer()
                Text("Réf. \(part.reference)").font(.caption.bold().monospacedDigit())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(GymStyle.orange.opacity(0.2), in: Capsule())
                    .foregroundStyle(GymStyle.orange)
                    .textSelection(.enabled)
            }
            Text(part.specs).font(.caption)
            if !part.check.isEmpty {
                Label(part.check, systemImage: "ruler").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(part.shops) { shop in
                if let url = shop.url {
                    Link(destination: url) {
                        VStack(alignment: .leading, spacing: 1) {
                            Label(shop.title, systemImage: "cart").font(.caption)
                            Text(shop.priceNote).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 3)
    }
}

struct CustomPartRow: View {
    let part: CustomSparePart
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(part.name.isEmpty ? "Pièce sans nom" : part.name).font(.subheadline.bold())
                Spacer()
                if !part.reference.isEmpty { Text("Réf. \(part.reference)").font(.caption.bold().monospacedDigit()).foregroundStyle(GymStyle.orange) }
            }
            Text([part.machine, part.supplier, part.price].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.caption).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

struct CustomSparePartEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var part: CustomSparePart
    let onSave: (CustomSparePart) -> Void
    let onDelete: () -> Void
    @State private var confirmDelete = false

    init(part: CustomSparePart, onSave: @escaping (CustomSparePart) -> Void, onDelete: @escaping () -> Void) {
        _part = State(initialValue: part)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Pièce") {
                    Picker("Matériel", selection: $part.machine) {
                        Text("Autre / non précisé").tag("")
                        ForEach(SparePartsCatalog.groups) { Text($0.title).tag($0.title) }
                        if !part.machine.isEmpty && !SparePartsCatalog.groups.contains(where: { $0.title == part.machine }) {
                            Text(part.machine).tag(part.machine)
                        }
                    }
                    TextField("Nom de la pièce (ex. courroie, pédale gauche…)", text: $part.name)
                    TextField("Référence / numéro PN", text: $part.reference).textInputAutocapitalization(.characters)
                }
                Section("Où l’acheter") {
                    TextField("Fournisseur", text: $part.supplier)
                    TextField("Lien (https://…)", text: $part.link)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Prix relevé (ex. 12,90 € TTC le 24/11)", text: $part.price)
                    if let url = URL(string: part.link), url.scheme == "https" {
                        Link(destination: url) { Label("Ouvrir le lien", systemImage: "safari") }
                    }
                }
                Section("Notes") {
                    TextField("Dimensions, compatibilité, client concerné…", text: $part.notes, axis: .vertical)
                }
                Section {
                    Button("Supprimer cette pièce", role: .destructive) { confirmDelete = true }
                }
            }
            .navigationTitle("Pièce notée")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { onSave(part); dismiss() }
                        .disabled(part.name.trimmingCharacters(in: .whitespaces).isEmpty && part.reference.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("Supprimer cette pièce notée ?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { onDelete(); dismiss() }
            }
        }
    }
}

/// Bloc « Pièces détachées » affiché dans l'onglet Documents d'une machine.
struct SparePartsSection: View {
    let brand: String
    let model: String
    let category: WorkCategory
    @State private var custom = SparePartsStorage.load()

    private var groups: [SparePartsGroup] { SparePartsCatalog.groups(brand: brand, model: model, category: category) }

    var body: some View {
        Section {
            if groups.isEmpty {
                Text("Aucun catalogue associé à ce modèle. Ouvre la rubrique Pièces détachées pour chercher ou noter une pièce.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(groups) { group in
                ForEach(group.catalogs) { document in
                    if let url = document.url { Link(destination: url) { Label(document.title, systemImage: "cart") } }
                }
                ForEach(group.schematics) { document in
                    if let url = document.url { Link(destination: url) { Label(document.title, systemImage: "doc.richtext") } }
                }
                ForEach(group.known) { KnownPartRow(part: $0) }
                NavigationLink { SparePartsGroupView(group: group, custom: $custom) } label: {
                    Label("Chercher une pièce (chaîne, pédale…) et mes pièces notées", systemImage: "magnifyingglass")
                }
            }
            NavigationLink { SparePartsView() } label: { Label("Rubrique Pièces détachées", systemImage: "shippingbox") }
        } header: { Text("Pièces détachées") } footer: {
            Text("Vérifie la génération exacte de la machine avant de commander.")
        }
        .onAppear { custom = SparePartsStorage.load() }
    }
}

// MARK: - Recherche d'une pièce par son nom, ergo par ergo

struct PartGuide: Identifiable {
    let name: String
    let keywords: [String]
    let explanation: String
    let check: String
    var knownID: String? = nil
    var id: String { name }
}

extension SparePartsGroup {
    /// Site du fournisseur principal pour la recherche d'une pièce.
    var searchSite: String {
        switch brand {
        case "Concept2": return "incept-sport.fr"
        case "Rogue": return "roguefitness.com"
        default: return "assaultfitness.de"
        }
    }
    /// Nom court du matériel ajouté à la recherche.
    var searchModel: String {
        switch id {
        case "c2-rower": return "rameur Concept2"
        case "c2-ski": return "SkiErg"
        case "c2-bike": return "BikeErg"
        case "c2-strength": return "StrengthErg"
        case "rogue-echo-bike": return "Echo Bike"
        case "rogue-echo-rower": return "Echo Rower"
        case "rogue-echo-ski": return "Echo SKI"
        case "assault-runner": return "AssaultRunner"
        case "assault-bike": return "AssaultBike"
        case "assault-rower": return "AssaultRower"
        default: return "barre haltérophilie"
        }
    }
    var guides: [PartGuide] { PartGuides.all[id] ?? [] }

    /// Recherche web limitée au site du fournisseur.
    func searchURL(for part: String) -> URL? {
        var components = URLComponents(string: "https://www.google.com/search")
        components?.queryItems = [URLQueryItem(name: "q", value: "site:\(searchSite) \(part) \(searchModel)")]
        return components?.url
    }

    /// Fiches de pièces correspondant au texte tapé (sans tenir compte des accents ni des majuscules).
    func guides(matching query: String) -> [PartGuide] {
        let q = PartGuides.fold(query)
        if q.isEmpty { return guides }
        var result: [PartGuide] = []
        for guide in guides {
            var words: [String] = [guide.name] + guide.keywords
            if let knownID = guide.knownID, let part = known.first(where: { $0.id == knownID }) { words.append(part.reference) }
            for word in words {
                let w = PartGuides.fold(word)
                if w.contains(q) || (q.count >= 4 && q.contains(w)) {
                    result.append(guide)
                    break
                }
            }
        }
        return result
    }
}

enum PartGuides {
    static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func g(_ name: String, _ keywords: [String], _ explanation: String, _ check: String, known: String? = nil) -> PartGuide {
        PartGuide(name: name, keywords: keywords, explanation: explanation, check: check, knownID: known)
    }

    private static let consoleConcept2 = g("Moniteur PM5 / PM3 / PM4", ["console", "écran", "moniteur", "pm5", "pm4", "pm3", "compteur"],
        "Le moniteur affiche la distance, la cadence et les watts. Il est alimenté par deux piles R20 (taille D) sur le PM5. Un écran qui ne s’allume plus vient souvent des piles ou du câble capteur avant d’être une panne du moniteur.",
        "Change d’abord les piles et vérifie le câble capteur. Relève la version du moniteur (PM3, PM4, PM5) au dos avant de commander.")
    private static let sensorConcept2 = g("Câble et capteur du moniteur", ["capteur", "câble", "cable", "fil", "sensor"],
        "Le capteur lit la rotation du volant et l’envoie au moniteur par un câble. Si le moniteur s’allume mais n’affiche rien pendant l’effort, le câble est souvent débranché ou abîmé.",
        "Vérifie les deux prises du câble et l’état de la gaine avant de remplacer le capteur.")
    private static let cageScrew = g("Vis et écrou de la cage de roue", ["vis", "écrou", "ecrou", "boulon", "1276", "327", "tige", "cage", "coque"],
        "Vis longue inox qui traverse et maintient les deux coques de la cage de roue, avec son écrou inox. Référence vis 1276 (10-24 UNC, 76,2 mm sous tête) et écrou 327. Ce n’est pas du M5.",
        "Mesure la vis : environ 7,6 cm sous la tête.", known: "c2-1276")

    static let all: [String: [PartGuide]] = [
        "c2-rower": [
            g("Chaîne", ["chaine", "chain"],
              "Chaîne qui relie la poignée au pignon et entraîne le volant. Elle s’huile environ toutes les 50 heures d’utilisation, sur un essuie-tout, jamais avec un solvant.",
              "À remplacer si des maillons restent raides, si elle est rouillée ou si elle saute. Vérifie le modèle (D, E ou ancien C) : la longueur change."),
            g("Poignée", ["poignee", "handle", "manche"],
              "Poignée ergonomique reliée à la chaîne par une attache. L’attache et sa goupille s’usent avec le temps.",
              "Contrôle l’attache chaîne-poignée et le jeu avant de commander la poignée entière."),
            g("Siège et roues du siège", ["siege", "selle", "roue", "galet", "roulette siege", "seat"],
              "Siège qui coulisse sur le rail grâce à des roues (galets) et des roulements. Un siège bruyant ou qui accroche vient souvent des roues usées ou sales.",
              "Nettoie le rail et les roues avant de remplacer. Compte le nombre de roues (dessus et dessous)."),
            g("Rail (monorail)", ["rail", "monorail", "glissiere", "poutre"],
              "Rail en aluminium sur lequel roule le siège. Il se nettoie à l’eau savonneuse ou au produit à vitres, sans abrasif.",
              "Une rayure profonde ou une butée cassée peut justifier la pièce ; vérifie la version standard ou pieds hauts (Tall)."),
            g("Cale-pieds et sangles", ["cale pied", "cale-pied", "repose pied", "repose-pied", "sangle", "strap", "talonnette", "pied"],
              "Repose-pieds réglables avec leurs sangles et les talonnettes. Les sangles se déchirent ou le velcro s’use.",
              "Note le côté (gauche / droit) et le modèle du repose-pieds."),
            g("Cordon de rappel (élastique)", ["cordon", "elastique", "rappel", "shock cord", "corde"],
              "Cordon élastique interne qui ramène la poignée vers la machine. Si la poignée ne revient plus ou revient mollement, le cordon est détendu ou cassé.",
              "Le remplacement demande d’ouvrir le rameur : suis la notice du modèle."),
            g("Pignon et embrayage", ["pignon", "embrayage", "roue libre", "sprocket", "clutch", "patine", "glisse"],
              "Pignon entraîné par la chaîne, avec un embrayage (roue libre) qui fait tourner le volant. Si la chaîne tire mais que le volant patine, c’est souvent l’embrayage.",
              "Vérifie d’abord la chaîne et sa tension. Référence selon le modèle sur le schéma."),
            g("Volant et levier de résistance (damper)", ["volant", "ventilateur", "roue", "damper", "levier", "resistance", "registre", "flywheel"],
              "Volant à air protégé par la cage, avec le levier de réglage de la résistance (1 à 10). La poussière dans la cage modifie la sensation de résistance.",
              "Aspire la cage avant de conclure à une pièce défectueuse."),
            cageScrew,
            consoleConcept2,
            sensorConcept2,
            g("Bras du moniteur", ["bras", "support moniteur", "arm"],
              "Bras qui porte le moniteur et fait passer le câble capteur.",
              "Vérifie la version du bras selon le moniteur (PM5 ou plus ancien)."),
            g("Pieds et roulettes de transport", ["pied", "roulette", "patin", "roue transport", "pied avant", "pied arriere"],
              "Pieds avant et arrière, patins réglables et roulettes pour déplacer la machine.",
              "Précise standard ou pieds hauts (Tall).")
        ],
        "c2-ski": [
            g("Poignées", ["poignee", "handle"],
              "Poignées au bout des cordes. Elles s’usent ou se fendent avec les chocs.",
              "Commande la paire si les deux sont usées."),
            g("Cordes de poignée", ["corde", "cordon", "sangle", "cable", "rope"],
              "Cordes qui relient les poignées au mécanisme. Une usure localisée ou un effilochage impose le remplacement avant reprise.",
              "Inspecte-les toutes les 50 h environ (500 000 m). Ne confonds pas avec les cordons élastiques internes."),
            g("Cordons élastiques (bungee)", ["elastique", "bungee", "rappel", "cordon"],
              "Cordons élastiques internes qui font remonter les poignées. Accessibles en retirant les 8 vis du cache inférieur droit (SkiErg 2).",
              "Inspection à deux personnes ; référence différente de celle des cordes de poignée."),
            g("Poulies", ["poulie", "galet", "pulley"],
              "Poulies qui guident les cordes. Une poulie bruyante ou bloquée use la corde.",
              "Repère la position de la poulie sur le schéma (haut ou bas)."),
            g("Volant et résistance", ["volant", "ventilateur", "damper", "levier", "resistance"],
              "Volant à air avec levier de résistance, comme sur le rameur.",
              "Aspire la cage avant de commander."),
            cageScrew,
            g("Plateforme / socle", ["plateforme", "socle", "stand", "pied", "base"],
              "Socle au sol (plateforme du SkiErg 2) qui porte la colonne. Le schéma du socle liste ses pièces.",
              "Distingue fixation murale et plateforme."),
            consoleConcept2,
            sensorConcept2
        ],
        "c2-bike": [
            g("Pédales", ["pedale", "pedal", "cale pied", "sangle"],
              "Pédales avec cale-pieds et sangles, vissées dans les manivelles (filetage gauche et droit différents).",
              "Clé à pédale de 15 mm. Note le côté avant de commander."),
            g("Manivelles", ["manivelle", "crank", "bras"],
              "Bras qui portent les pédales. Un claquement à chaque tour vient souvent d’une manivelle desserrée.",
              "Contrôle le serrage (clé Allen 6 mm) avant de remplacer."),
            g("Selle et tige de selle", ["selle", "siege", "tige", "seat"],
              "Selle et tige réglable en hauteur avec son blocage.",
              "Ne serre pas trop le tube de selle. Précise le modèle de selle."),
            g("Guidon", ["guidon", "poignee", "handlebar"],
              "Guidon réglable et ses poignées en mousse.",
              "Vérifie le réglage et la visserie avant de commander."),
            g("Courroie", ["courroie", "belt", "transmission"],
              "Courroie qui transmet l’effort au volant. Un patinage ou un bruit de frottement peut venir d’elle.",
              "Remplacement selon la notice : ouverture du carter."),
            g("Volant et résistance", ["volant", "ventilateur", "damper", "levier", "resistance"],
              "Volant à air avec levier de résistance.",
              "Aspire la cage et vérifie la calibration sur le moniteur."),
            consoleConcept2,
            sensorConcept2,
            g("Pieds et roulettes", ["pied", "roulette", "patin"],
              "Pieds stabilisateurs, patins réglables et roulettes de transport.",
              "Note avant ou arrière.")
        ],
        "c2-strength": [
            g("Sangle", ["sangle", "corde", "strap"], "Sangle qui relie la poignée au mécanisme.", "Remplacer dès qu’elle s’effiloche."),
            g("Poignée", ["poignee", "handle"], "Poignée de traction.", "Vérifie l’attache."),
            consoleConcept2
        ],
        "rogue-echo-bike": [
            g("Courroie", ["courroie", "belt", "transmission"],
              "Courroie d’entraînement (Echo Bike à courroie, pas de chaîne à huiler). Bruit ou patinage = courroie à contrôler.",
              "Ne mets jamais d’huile de chaîne dessus. Confirme V2 ou V3."),
            g("Pédales", ["pedale", "pedal"], "Pédales vissées sur les manivelles, gauche et droite.", "Note le côté."),
            g("Manivelles", ["manivelle", "crank"], "Manivelles qui portent les pédales.", "Contrôle le serrage d’abord."),
            g("Biellettes et bras", ["biellette", "bras", "levier", "poignee", "arm"],
              "Bras mobiles (poignées) et biellettes qui les relient aux manivelles. Un jeu ou un claquement vient souvent des biellettes.",
              "Vérifie la visserie et les bagues avant de changer le bras."),
            g("Axe", ["axe", "axle", "arbre"], "Axe central du pédalier.", "Référence selon la version."),
            g("Selle", ["selle", "siege", "seat"], "Selle réglable.", "Précise la version."),
            g("Tige et bagues de selle", ["tige", "bague", "chariot", "seat post"], "Tige de selle et ses bagues de guidage.", "Un jeu dans la selle vient souvent des bagues."),
            g("Roulettes", ["roulette", "roue", "transport"], "Roulettes de transport à l’avant.", ""),
            g("Console", ["console", "ecran", "moniteur", "compteur"], "Console de l’Echo Bike.", "Change d’abord les piles ; confirme la version de console."),
            g("Ventilateur et cage", ["ventilateur", "volant", "cage", "fan"], "Ventilateur qui crée la résistance, protégé par une cage.", "Aspire la poussière sans toucher les pièces en mouvement."),
            g("Visserie", ["vis", "ecrou", "boulon", "visserie"], "Vis, écrous et rondelles du cadre.", "Note l’emplacement sur le schéma.")
        ],
        "rogue-echo-rower": [
            g("Rail", ["rail", "glissiere", "kit rail"], "Rail et son kit de remplacement.", ""),
            g("Chaîne", ["chaine", "chain"], "Chaîne d’entraînement.", "Vérifie l’état avant commande."),
            g("Axe principal", ["axe", "axle"], "Axe principal du mécanisme.", ""),
            g("Repose-pieds", ["repose pied", "cale pied", "sangle", "pied"], "Repose-pieds et sangles (vendus par paire).", ""),
            g("Siège et galets", ["siege", "selle", "galet", "roue"], "Siège et ses galets de roulement.", ""),
            g("Console", ["console", "ecran", "moniteur"], "Console de l’Echo Rower.", "Change d’abord les piles.")
        ],
        "rogue-echo-ski": [
            g("Volant", ["volant", "ventilateur", "flywheel"], "Volant de résistance.", ""),
            g("Socle (stand)", ["socle", "stand", "pied", "plateforme", "cadre"], "Cadre de support au sol.", ""),
            g("Console M2 SKI", ["console", "ecran", "moniteur", "m2"], "Console M2 SKI.", "Change d’abord les piles."),
            g("Poignées et cordes", ["poignee", "corde", "cordon", "sangle"], "Poignées et cordes de traction.", ""),
            g("Visserie", ["vis", "ecrou", "boulon"], "Visserie du cadre.", "")
        ],
        "assault-runner": [
            g("Rouleau avant", ["rouleau", "roller", "tambour", "axe avant"],
              "Rouleau à l’avant du tapis sur lequel tournent les lattes. Bruit ou à-coups = rouleau ou roulements à contrôler.",
              "Confirme Classic, Pro ou Elite."),
            g("Galets de guidage et roulements", ["galet", "roulement", "bearing", "guide", "roue"],
              "Galets latéraux et roulements qui guident le tapis à lattes.",
              "Compte les galets à remplacer."),
            g("Lattes du tapis", ["latte", "tapis", "slat", "bande"], "Lattes qui forment la surface de course.", "Précise le nombre et le modèle."),
            g("Carters", ["carter", "capot", "cache", "protection"], "Capots de protection latéraux et avant.", "Note gauche / droite."),
            g("Console", ["console", "ecran", "moniteur", "compteur"], "Console de l’AssaultRunner.", "Change d’abord les piles."),
            g("Capteur et câbles", ["capteur", "cable", "fil", "sensor"], "Capteur de vitesse et câbles vers la console.", "Vérifie les connexions avant de remplacer."),
            g("Roulettes et pieds", ["roulette", "pied", "patin", "roue transport"], "Roulettes de transport et pieds de calage.", ""),
            g("Kit de visserie", ["vis", "visserie", "ecrou", "boulon"], "Visserie de montage.", "")
        ],
        "assault-bike": [
            g("Chaîne / courroie", ["chaine", "courroie", "transmission", "belt", "chain"],
              "Transmission de l’AssaultBike : chaîne sur la Classic, autre système selon la Pro X ou l’Elite.",
              "Identifie la version avant de commander ; lubrifiant selon la notice."),
            g("Pédales", ["pedale", "pedal"], "Pédales gauche et droite.", "Note le côté."),
            g("Manivelles", ["manivelle", "crank"], "Manivelles et leur visserie.", "Contrôle le serrage d’abord."),
            g("Bras et poignées", ["bras", "poignee", "levier", "biellette"], "Bras mobiles et leurs liaisons.", "Vérifie les bagues et la visserie."),
            g("Selle", ["selle", "siege", "tige"], "Selle et tige de selle.", ""),
            g("Ventilateur", ["ventilateur", "volant", "fan", "cage"], "Ventilateur de résistance et sa cage.", "Aspire la poussière."),
            g("Console", ["console", "ecran", "moniteur", "compteur"], "Console Assault.", "Change d’abord les piles."),
            g("Capteur", ["capteur", "cable", "sensor"], "Capteur et câble vers la console.", ""),
            g("Visserie", ["vis", "ecrou", "boulon", "visserie"], "Visserie du cadre.", "")
        ],
        "assault-rower": [
            g("Siège", ["siege", "selle", "galet"], "Siège et galets.", ""),
            g("Rail", ["rail", "glissiere"], "Rail du siège.", ""),
            g("Sangle / poignée", ["sangle", "poignee", "corde"], "Sangle de traction et poignée.", ""),
            g("Console", ["console", "ecran", "moniteur"], "Console de l’AssaultRower.", "Change d’abord les piles.")
        ],
        "bars": [
            g("Circlips", ["circlip", "clip", "anneau", "jonc"],
              "Anneau d’arrêt qui retient le manchon sur l’axe (barres Rogue à circlips).",
              "Vérifie que la barre correspond au guide Rogue à circlips. Kits Ohio et Bella disponibles."),
            g("Rondelles et cales", ["rondelle", "cale", "shim", "washer"],
              "Rondelles pleines, demi-rondelles et cales fines entre le manchon et l’axe. Le nombre de cales règle le jeu.",
              "Note le nombre exact de cales au démontage."),
            g("Bagues", ["bague", "bushing", "coussinet"],
              "Bagues sur lesquelles tourne le manchon. Elles dépendent du modèle de barre et ne sont pas dans les kits de fixation.",
              "Photographie la pastille au bout de la barre pour identifier le modèle."),
            g("Roulements", ["roulement", "bearing", "aiguille"],
              "Roulements des barres à roulements (rotation plus libre). Non compris dans les kits de fixation.",
              "Demande la référence au fabricant avec le modèle exact."),
            g("Manchons", ["manchon", "sleeve", "embout"],
              "Manchons qui reçoivent les disques. Ils dépendent de la barre.",
              "Modèle exact obligatoire."),
            g("Pastille d’extrémité", ["pastille", "cache", "bouchon", "end cap", "logo"],
              "Pastille au bout du manchon, qui porte souvent la marque et le modèle.",
              "C’est elle qui permet d’identifier la barre.")
        ]
    ]
}

/// Résultat de recherche : explication de la pièce et liens directs.
struct PartGuideRow: View {
    let guide: PartGuide
    let group: SparePartsGroup
    var showGroup = false
    @State private var expanded = false

    private var known: KnownPart? { guide.knownID.flatMap { id in group.known.first { $0.id == id } } }

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 8) {
                Text(guide.explanation).font(.subheadline)
                if !guide.check.isEmpty {
                    Label(guide.check, systemImage: "checkmark.shield").font(.caption).foregroundStyle(GymStyle.orange)
                }
                if let known { KnownPartRow(part: known) }
                if let url = group.searchURL(for: guide.name) {
                    Link(destination: url) { Label("Chercher « \(guide.name) » chez \(group.searchSite)", systemImage: "magnifyingglass") }
                        .buttonStyle(.borderless)
                }
                if let catalog = group.catalogs.first, let url = catalog.url {
                    Link(destination: url) { Label(catalog.title, systemImage: "cart") }.buttonStyle(.borderless)
                }
                if let schematic = group.schematics.first, let url = schematic.url {
                    Link(destination: url) { Label("Trouver le numéro PN sur le schéma", systemImage: "doc.richtext") }.buttonStyle(.borderless)
                }
            }
            .padding(.vertical, 4)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(guide.name).font(.subheadline.bold())
                if showGroup { Text(group.title).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}

/// Aucune fiche ne correspond : liens de recherche avec le texte tapé.
struct PartSearchFallback: View {
    let query: String
    let group: SparePartsGroup
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("« \(query) » n’a pas de fiche pour \(group.title). Cherche le numéro PN de la pièce sur le schéma, puis lance la recherche du numéro ou du nom chez le fournisseur.")
                .font(.caption).foregroundStyle(.secondary)
            if let url = group.searchURL(for: query) {
                Link(destination: url) { Label("Chercher « \(query) » chez \(group.searchSite)", systemImage: "magnifyingglass") }
                    .buttonStyle(.borderless)
            }
            if let schematic = group.schematics.first, let url = schematic.url {
                Link(destination: url) { Label(schematic.title, systemImage: "doc.richtext") }.buttonStyle(.borderless)
            }
            if let catalog = group.catalogs.first, let url = catalog.url {
                Link(destination: url) { Label(catalog.title, systemImage: "cart") }.buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 4)
    }
}
