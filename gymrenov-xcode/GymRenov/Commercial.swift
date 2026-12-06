import SwiftUI
import CoreImage.CIFilterBuiltins

struct BusinessCardView: View {
    @AppStorage("business.brandName") private var brand = "GymRénov"
    @AppStorage("card.name") private var person = "Frédéric Nutin"
    @AppStorage("card.phone") private var phone = "06 77 46 72 21"
    @AppStorage("card.email") private var email = "gymrenov@gmail.com"
    @AppStorage("card.instagram") private var instagram = "@GYMRENOV"
    @AppStorage("card.city") private var city = "59285 Arneke"
    @State private var cardFile: BackupFile?

    private func escaped(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
    private var vcard: String {
        let handle = instagram.trimmingCharacters(in: CharacterSet(charactersIn: "@ "))
        let url = handle.isEmpty ? "" : "https://www.instagram.com/\(handle)/"
        return ["BEGIN:VCARD", "VERSION:3.0", "FN:\(escaped(person))",
                "ORG:\(escaped(brand))", "TEL;TYPE=CELL:\(phone.filter { $0.isNumber || $0 == "+" })",
                "EMAIL;TYPE=WORK:\(escaped(email))", "ADR;TYPE=WORK:;;;\(escaped(city));;;",
                "URL:\(url)", "NOTE:Instagram \(escaped(instagram))", "END:VCARD", ""].joined(separator: "\r\n")
    }
    private var qr: UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(vcard.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output.transformed(by: CGAffineTransform(scaleX: 9, y: 9)),
                                                 from: output.extent.applying(CGAffineTransform(scaleX: 9, y: 9))) else { return nil }
        return UIImage(cgImage: cg)
    }
    var body: some View {
        Form {
            Section("Carte à montrer sur ton téléphone") {
                VStack(spacing: 12) {
                    Image("GymRenovLogo").resizable().scaledToFit().frame(maxHeight: 100)
                    if let qr { Image(uiImage: qr).interpolation(.none).resizable().scaledToFit()
                        .frame(width: 245, height: 245).padding(14).background(.white) }
                    Text(person).font(.headline)
                    Text("\(phone) · \(email)").font(.caption)
                    Text("Instagram \(instagram) · \(city)").font(.caption)
                }
                .frame(maxWidth: .infinity)
                .foregroundStyle(GymStyle.ink)
                .padding().background(.white, in: RoundedRectangle(cornerRadius: 16))
                Text("Le QR code contient la fiche contact : après le scan, iPhone et Android peuvent proposer son ajout aux contacts.")
                    .font(.caption).foregroundStyle(.secondary)
                Button { shareCard() } label: { Label("Partager la fiche contact (.vcf)", systemImage: "square.and.arrow.up") }
                Button { shareQR() } label: { Label("Partager l’image du QR code", systemImage: "qrcode") }
            }
            Section("Modifier les coordonnées avant partage") {
                TextField("Nom", text: $person)
                TextField("Téléphone", text: $phone).keyboardType(.phonePad)
                TextField("Email", text: $email).keyboardType(.emailAddress)
                TextField("Instagram", text: $instagram)
                TextField("Ville et code postal", text: $city)
            }
        }
        .navigationTitle("Ma carte GymRenov")
        .sheet(item: $cardFile) { file in ActivitySheet(items: [file.url]) }
    }
    private func shareCard() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("GymRenov-contact.vcf")
        guard (try? Data(vcard.utf8).write(to: file, options: .atomic)) != nil else { return }
        cardFile = BackupFile(url: file)
    }
    private func shareQR() {
        guard let image = qr, let data = image.pngData() else { return }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("GymRenov-QR-contact.png")
        guard (try? data.write(to: file, options: .atomic)) != nil else { return }
        cardFile = BackupFile(url: file)
    }
}

struct TariffItem: Identifiable, Codable {
    var id = UUID()
    var group: String
    var equipment: String
    var service: String
    var unit: String
    var laborHT: Double
    var partsHT: Double = 0
    var note: String = ""
}

enum TariffCatalog {
    private static let key = "gymrenov.tariffs.v1"
    private static let versionKey = "gymrenov.tariffs.modelCleaning.v5"
    // Prix de départ internes, distincts par modèle ; ils restent librement modifiables.
    private static let cleaningHT: [String: Double] = [
        "c2-rowerg": 17, "c2-rowerg-tall": 19, "c2-model-d": 17, "c2-model-e": 19,
        "rogue-rower": 20, "assault-rower-pro": 19, "assault-rower-elite": 21,
        "c2-ski-2": 18, "c2-ski-1": 20, "rogue-echo-ski": 22,
        "c2-bike": 15, "rogue-echo-3": 18, "rogue-echo-2": 20,
        "assault-classic": 18, "assault-prox": 19, "assault-elite": 21,
        "assault-runner-classic": 24, "assault-runner-pro": 26, "assault-runner-elite": 28,
        "c2-strength": 20
    ]
    private static let deepHT: [String: Double] = [
        "c2-rowerg": 49, "c2-rowerg-tall": 53, "c2-model-d": 49, "c2-model-e": 53,
        "rogue-rower": 55, "assault-rower-pro": 55, "assault-rower-elite": 60,
        "c2-ski-2": 52, "c2-ski-1": 58, "rogue-echo-ski": 60,
        "c2-bike": 45, "rogue-echo-3": 50, "rogue-echo-2": 55,
        "assault-classic": 50, "assault-prox": 55, "assault-elite": 60,
        "assault-runner-classic": 65, "assault-runner-pro": 70, "assault-runner-elite": 75,
        "c2-strength": 55
    ]
    private static func strengthCleaningHT(_ type: String) -> Double {
        if type == "Tapis de course" { return 24 }
        if type == "Vélo cardio" { return 16 }
        if type == "Elliptique" { return 20 }
        return 30
    }
    static func load() -> [TariffItem] {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([TariffItem].self, from: data) {
            guard !UserDefaults.standard.bool(forKey: versionKey) else { return saved }
            var updated = saved
            for index in updated.indices {
                let item = updated[index]
                if let model = ErgCatalog.models.first(where: { $0.label == item.equipment }) {
                    if item.service == "Nettoyage extérieur et désinfection" && item.laborHT == 24 {
                        updated[index].laborHT = cleaningHT[model.id] ?? 24
                    } else if item.service == "Démontage et nettoyage approfondi" && item.laborHT == 75 {
                        updated[index].laborHT = deepHT[model.id] ?? 75
                    }
                } else if StrengthMachineCatalog.types.contains(item.equipment),
                          item.service == "Nettoyage et désinfection" && item.laborHT == 30 {
                    updated[index].laborHT = strengthCleaningHT(item.equipment)
                } else if item.group == "Barres et poids", item.service == "Nettoyage et brossage" {
                    let revised: [String: (Double, Double)] = [
                        "Barre olympique": (18, 14), "Barre de force": (18, 14),
                        "Barre technique": (15, 12), "Barre trap / hexagonale": (20, 16)
                    ]
                    if let pair = revised[item.equipment], item.laborHT == pair.0 { updated[index].laborHT = pair.1 }
                } else if item.group == "Barres et poids",
                          item.service == "Démontage, nettoyage, lubrification des manchons" {
                    let revised: [String: (Double, Double)] = [
                        "Barre olympique": (38, 32), "Barre de force": (38, 32),
                        "Barre technique": (30, 25), "Barre trap / hexagonale": (42, 35)
                    ]
                    if let pair = revised[item.equipment], item.laborHT == pair.0 { updated[index].laborHT = pair.1 }
                } else if item.group == "Autres équipements", item.service == "Nettoyage et contrôle" {
                    if item.equipment == "Wall balls" && item.laborHT == 8 { updated[index].laborHT = 5 }
                    if item.equipment == "Rig et rack" && (item.laborHT == 35 || item.laborHT == 25) {
                        updated[index].equipment = "Rig collectif"
                        updated[index].service = "Nettoyage sur devis"
                        updated[index].laborHT = 0
                        updated[index].note = "Prix à fixer selon la taille et le nombre de postes."
                    }
                }
            }
            if saved.contains(where: { $0.equipment == "Rig et rack" && $0.group == "Autres équipements" }) &&
               !updated.contains(where: { $0.equipment == "Rack individuel" && $0.service == "Nettoyage et contrôle" }) {
                updated.append(TariffItem(group: "Autres équipements", equipment: "Rack individuel",
                                          service: "Nettoyage et contrôle", unit: "rack", laborHT: 12))
            }
            save(updated)
            UserDefaults.standard.set(true, forKey: versionKey)
            return updated
        }
        return starters
    }
    static func save(_ items: [TariffItem]) {
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: key) }
    }
    static var starters: [TariffItem] {
        var rows: [TariffItem] = []
        func add(_ group: String, _ equipment: String, _ service: String, _ labor: Double, _ unit: String = "appareil", _ note: String = "") {
            rows.append(TariffItem(group: group, equipment: equipment, service: service,
                                   unit: unit, laborHT: labor, note: note))
        }
        // Propositions internes en euros HT, à ajuster après chronométrage et chiffrage des frais.
        for model in ErgCatalog.models {
            let name = model.label
            let group = "Ergos · \(model.family)"
            add(group, name, "Contrôle visuel et diagnostic", 22)
            add(group, name, "Nettoyage extérieur et désinfection", cleaningHT[model.id] ?? 24)
            add(group, name, "Entretien courant et contrôle des fixations", 42)
            add(group, name, "Démontage et nettoyage approfondi", deepHT[model.id] ?? 75)
            for part in ErgParts.names(for: model.model).uniqued() {
                add("Pièces · \(model.family)", name, "Remplacer : \(part)", 0, "intervention", "Main-d’œuvre et prix de pièce à chiffrer selon référence exacte.")
            }
        }
        for machine in StrengthMachineCatalog.types {
            add("Musculation", machine, "Contrôle et diagnostic", 25)
            add("Musculation", machine, "Nettoyage et désinfection", strengthCleaningHT(machine))
            add("Musculation", machine, "Entretien mécanique courant", 55)
            for part in StrengthMachineCatalog.names(for: machine).uniqued() {
                add("Pièces · musculation", machine, "Remplacer : \(part)", 0, "intervention", "Pièce sur devis après contrôle de la référence.")
            }
        }
        for (name, clean, maintain) in [("Barre olympique", 14.0, 32.0), ("Barre de force", 14.0, 32.0),
                                         ("Barre technique", 12.0, 25.0), ("Barre trap / hexagonale", 16.0, 35.0)] {
            add("Barres et poids", name, "Nettoyage et brossage", clean)
            add("Barres et poids", name, "Démontage, nettoyage, lubrification des manchons", maintain)
            for part in ["Roulement", "Bague", "Circlip", "Rondelle", "Manchon"] {
                add("Pièces · barres", name, "Remplacer : \(part)", 0, "intervention", "Confirmer la compatibilité constructeur ; pièce et main-d’œuvre sur devis.")
            }
        }
        for (name, price, unit) in [("Disques bumper", 5.0, "disque"), ("Haltères", 6.0, "haltère"),
                                    ("Kettlebells", 6.0, "unité"), ("Wall balls", 5.0, "ballon"),
                                    ("Dalles caoutchouc", 6.0, "m²"), ("Piste de sled", 9.0, "m²"),
                                    ("Rack individuel", 12.0, "rack")] {
            add("Autres équipements", name, "Nettoyage et contrôle", price, unit)
        }
        add("Autres équipements", "Rig collectif", "Nettoyage sur devis", 0, "structure",
            "Prix à fixer selon la taille et le nombre de postes.")
        add("Frais", "Déplacement", "Forfait local à définir", 0, "visite", "Renseigner la distance et le temps de trajet.")
        add("Frais", "Main-d’œuvre", "Réparation non standard", 60, "heure", "Hors pièces et déplacement ; estimation à confirmer.")
        return rows
    }
}

struct TariffListView: View {
    @State private var items = TariffCatalog.load()
    @State private var search = ""
    @State private var selectedFamily = "Tous"
    @State private var selected: TariffItem?
    @State private var adding = false
    @State private var pendingDelete: TariffItem?
    @State private var confirmDelete = false
    private let families = ["Tous", "Rameurs", "SkiErg", "Vélos", "Barres", "Musculation", "Autres", "Pièces"]
    private func belongs(_ item: TariffItem, to family: String) -> Bool {
        switch family {
        case "Tous": return true
        case "Rameurs", "SkiErg", "Vélos": return item.group.contains(family)
        case "Barres": return item.group.contains("barres") || item.group == "Barres et poids"
        case "Musculation": return item.group == "Musculation"
        case "Pièces": return item.group.hasPrefix("Pièces")
        default: return item.group == "Autres équipements" || item.group == "Frais" || item.group.contains("Tapis")
        }
    }
    private var matches: [TariffItem] {
        items.filter {
            belongs($0, to: selectedFamily) && (search.isEmpty ||
            "\($0.group) \($0.equipment) \($0.service)".localizedStandardContains(search))
        }
    }
    private var groups: [String] { Array(Set(matches.map(\.group))).sorted() }
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Tarifs de nettoyage et d’entretien").font(.headline)
                    Text("Prix en euros HT, modifiables pour chaque intervention.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(families, id: \.self) { family in
                            Button(family) { selectedFamily = family }
                                .buttonStyle(.bordered)
                                .tint(selectedFamily == family ? GymStyle.orange : .secondary)
                        }
                    }
                }
                Text("\(matches.count) tarifs affichés · toucher une ligne pour modifier ou supprimer")
                    .font(.caption).foregroundStyle(.secondary)
                NavigationLink { QuoteComposerView() } label: {
                    Label("Préparer un prix pour un client en €", systemImage: "doc.text.fill")
                        .foregroundStyle(GymStyle.orange)
                }
            }
            ForEach(groups, id: \.self) { group in
                Section(group) {
                    ForEach(matches.filter { $0.group == group }) { item in
                        Button { selected = item } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.equipment).font(.headline)
                                Text(item.service).font(.subheadline)
                                if item.laborHT == 0 && item.partsHT == 0 {
                                    Text("Sur devis · renseigner le prix avant envoi")
                                        .font(.caption).foregroundStyle(.secondary)
                                } else {
                                    Text("\(item.laborHT + item.partsHT, format: .currency(code: "EUR")) HT / \(item.unit)")
                                        .font(.subheadline.bold()).foregroundStyle(GymStyle.orange)
                                    if item.partsHT > 0 {
                                        Text("Main-d’œuvre \(item.laborHT, format: .currency(code: "EUR")) · pièce \(item.partsHT, format: .currency(code: "EUR"))")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { pendingDelete = item; confirmDelete = true } label: {
                                Label("Supprimer", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Grille tarifaire")
        .onAppear { items = TariffCatalog.load() }
        .searchable(text: $search, prompt: "Ergo, pièce, barre, prestation…")
        .toolbar { Button { adding = true } label: { Label("Ajouter un tarif", systemImage: "plus") } }
        .sheet(item: $selected) { item in
            TariffEditor(item: item, onSave: { update($0) }, onDelete: {
                items.removeAll { $0.id == item.id }
                TariffCatalog.save(items)
                selected = nil
            })
        }
        .sheet(isPresented: $adding) {
            TariffEditor(item: TariffItem(group: "Personnalisé", equipment: "", service: "", unit: "appareil", laborHT: 0),
                         onSave: { update($0) })
        }
        .confirmationDialog("Supprimer définitivement ce tarif de la grille ?", isPresented: $confirmDelete) {
            Button("Supprimer le tarif", role: .destructive) {
                if let pendingDelete { items.removeAll { $0.id == pendingDelete.id }; TariffCatalog.save(items) }
                pendingDelete = nil
            }
            Button("Annuler", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("Les propositions PDF déjà partagées ne sont pas modifiées.")
        }
    }
    private func update(_ item: TariffItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = item }
        else { items.append(item) }
        TariffCatalog.save(items)
    }
}

struct TariffEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var item: TariffItem
    let onSave: (TariffItem) -> Void
    var onDelete: (() -> Void)? = nil
    @State private var confirmDelete = false
    init(item: TariffItem, onSave: @escaping (TariffItem) -> Void, onDelete: (() -> Void)? = nil) {
        _item = State(initialValue: item)
        self.onSave = onSave
        self.onDelete = onDelete
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Intervention") {
                    TextField("Famille", text: $item.group)
                    TextField("Machine ou équipement", text: $item.equipment)
                    TextField("Prestation ou pièce", text: $item.service)
                    TextField("Unité : appareil, m², heure…", text: $item.unit)
                }
                Section("Montants hors taxes en euros") {
                    TextField("Main-d’œuvre HT", value: $item.laborHT, format: .number)
                        .keyboardType(.decimalPad)
                    TextField("Prix de la pièce HT", value: $item.partsHT, format: .number)
                        .keyboardType(.decimalPad)
                    Text("0 € pour une pièce signifie : à chiffrer, et non pièce gratuite.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Notes") { TextField("Référence, temps, conditions…", text: $item.note, axis: .vertical) }
                if onDelete != nil {
                    Section {
                        Button("Supprimer ce tarif", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle("Modifier un tarif")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { onSave(item); dismiss() }
                        .disabled(item.equipment.isEmpty || item.service.isEmpty || item.laborHT < 0 || item.partsHT < 0)
                }
            }
            .confirmationDialog("Supprimer ce tarif de la grille ?", isPresented: $confirmDelete) {
                Button("Supprimer", role: .destructive) { onDelete?(); dismiss() }
            }
        }
    }
}
