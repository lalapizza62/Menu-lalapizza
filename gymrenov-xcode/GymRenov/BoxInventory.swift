import SwiftUI
import UIKit

enum BoxInventorySection: String, Codable, CaseIterable, Identifiable {
    case barbells = "Barres d’haltérophilie"
    case wallBalls = "Wall balls"
    case plates = "Disques et poids"
    case structures = "Racks, armatures et cibles"
    var id: String { rawValue }
}

struct BoxInventoryCheck: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var done = false
    var note = ""
}

struct BoxInventoryLine: Codable, Identifiable, Equatable {
    var id: String
    var section: BoxInventorySection
    var title: String
    var quantity = 0
    var defective = 0
    var defectDetails = ""
    var checks: [BoxInventoryCheck]
}

struct FacilityBoxInventory: Codable, Identifiable, Equatable {
    var facilityID: UUID
    var updatedAt = Date()
    var lines: [BoxInventoryLine]
    var id: UUID { facilityID }

    static func starter(facilityID: UUID) -> FacilityBoxInventory {
        let barChecks = ["Nettoyage de la barre et de la molette", "Désinfection compatible avec le revêtement", "Molette : usure, rouille et arêtes", "Barre : déformation ou fissure visible", "Rotation libre des manchons", "Jeu axial/radial anormal", "Joints, bagues et embouts en place", "Colliers compatibles et verrouillage", "Séchage et rangement sans charge"]
        let wallBallChecks = ["Enveloppe : coupures, trous ou abrasion", "Coutures et surpiqûres intactes", "Pas de fuite de rembourrage", "Forme et équilibre conservés", "Poids et étiquette lisibles", "Nettoyage et désinfection compatibles"]
        let plateChecks = ["Caoutchouc : fissures, déchirures ou déformation", "Insert central : jeu, déplacement ou décollement", "Alésage : usure, bavure ou déformation", "Montage sur manchon : ajustement et jeu anormal", "Poids et marquage lisibles", "Nettoyage, séchage et rangement"]
        let rackChecks = ["Ancrages au sol ou au mur serrés", "Montants, traverses et soudures sans fissure visible", "Visserie et goupilles de sécurité présentes", "J-cups / supports de barre verrouillés et garnitures intactes", "Barres de traction : fixation, rotation et surface de prise vérifiées", "Stabilité de l’armature testée sans charge", "Nettoyage et désinfection des zones de contact"]
        let targetChecks = ["Cible et plaque sans fissure, jeu ou déformation", "Bras/support solidement fixé à l’armature", "Boulons, écrous et verrouillage resserrés/vérifiés", "Stabilité testée sans lancer de ballon", "Hauteur et position contrôlées", "Nettoyage et désinfection de la zone de contact"]
        func makeLine(_ section: BoxInventorySection, _ title: String, _ checks: [String]) -> BoxInventoryLine {
            let id = "\(section.rawValue)|\(title)"
            return BoxInventoryLine(id: id, section: section, title: title,
                                    checks: checks.map { BoxInventoryCheck(id: "\(id)|\($0)", title: $0) })
        }
        var lines = [
            makeLine(.barbells, "Barre d’haltérophilie · 15 kg", barChecks),
            makeLine(.barbells, "Barre d’haltérophilie · 20 kg", barChecks)
        ]
        // Tailles proposées par différents fabricants : gammes kg et modèles vendus en livres.
        let balls = ["2 kg", "3 kg", "4 kg", "4 lb (1,8 kg)", "5 kg", "6 kg", "6 lb (2,7 kg)", "7 kg", "8 lb (3,6 kg)", "9 kg", "10 lb (4,5 kg)", "12 lb (5,4 kg)", "12 kg", "14 lb (6,3 kg)", "16 lb (7,3 kg)", "16 kg", "18 lb (8,2 kg)", "20 lb (9,1 kg)", "25 lb (11,3 kg)", "30 lb (13,6 kg)"]
        lines += balls.map { makeLine(.wallBalls, "Wall ball · \($0)", wallBallChecks) }
        let plates = ["0,5 kg", "1 kg", "1,5 kg", "2 kg", "2,5 kg", "5 kg", "10 kg", "15 kg", "20 kg", "25 kg"]
        lines += plates.map { makeLine(.plates, "Disque · \($0)", plateChecks) }
        lines += [
            makeLine(.structures, "Rack à squat / station", rackChecks),
            makeLine(.structures, "Rig / armature de CrossFit", rackChecks),
            makeLine(.structures, "Barres de traction suspendues", rackChecks),
            makeLine(.structures, "Cible(s) de wall ball", targetChecks)
        ]
        return FacilityBoxInventory(facilityID: facilityID, lines: lines)
    }
}

enum BoxInventoryStorage {
    private static let key = "gymrenov.boxInventory.v1"
    static func loadAll() -> [FacilityBoxInventory] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([FacilityBoxInventory].self, from: data)) ?? []
    }
    static func load(facilityID: UUID) -> FacilityBoxInventory? {
        loadAll().first { $0.facilityID == facilityID }
    }
    static func save(_ inventory: FacilityBoxInventory) {
        var all = loadAll()
        if let index = all.firstIndex(where: { $0.facilityID == inventory.facilityID }) { all[index] = inventory }
        else { all.append(inventory) }
        saveAll(all)
    }
    static func saveAll(_ inventories: [FacilityBoxInventory]) {
        if let data = try? JSONEncoder().encode(inventories) { UserDefaults.standard.set(data, forKey: key) }
    }
    static func delete(facilityID: UUID) { saveAll(loadAll().filter { $0.facilityID != facilityID }) }
}

struct FacilityBoxInventoryView: View {
    @EnvironmentObject private var business: BusinessStore
    let facilityID: UUID
    @State private var inventory: FacilityBoxInventory
    @State private var newBallWeight = ""
    @State private var showingAddBall = false
    @State private var shareURL: URL?
    @State private var errorMessage: String?

    init(facilityID: UUID) {
        self.facilityID = facilityID
        _inventory = State(initialValue: BoxInventoryStorage.load(facilityID: facilityID) ?? .starter(facilityID: facilityID))
    }

    private var facilityName: String { business.facility(facilityID)?.name ?? "Box ou salle" }
    private var ergos: [ClientAsset] {
        business.assets.filter { $0.facilityID == facilityID && $0.category == .erg }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var totalItems: Int { ergos.reduce(0) { $0 + $1.quantity } + inventory.lines.reduce(0) { $0 + $1.quantity } }
    private var totalDefective: Int {
        inventory.lines.reduce(0) { $0 + $1.defective } + ergos.filter { $0.condition == .faulty || $0.condition == .repair }.reduce(0) { $0 + $1.quantity }
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Établissement", value: facilityName)
                LabeledContent("Matériels recensés", value: "\(totalItems)")
                LabeledContent("Défectueux déclarés", value: "\(totalDefective)")
                Text("Les ergomètres enregistrés sur la fiche de cette salle apparaissent ici automatiquement avec leur modèle, numéro de série et contrôles. Ajoute ou modifie les appareils depuis la fiche client. Les autres matériels sont comptés par poids et quantité.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Ergomètres · suivi individuel · \(ergos.count)") {
                if ergos.isEmpty {
                    Text("Aucun ergo enregistré sur cette fiche client. Les appareils ajoutés à la fiche apparaîtront ici automatiquement.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(ergos) { asset in
                    NavigationLink { AssetDetailView(assetID: asset.id) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(asset.name.isEmpty ? asset.model : asset.name).font(.headline)
                            Text([asset.brand, asset.model].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(.secondary)
                            Text("N° de série : \(asset.serial.isEmpty ? "à renseigner" : asset.serial) · \(asset.condition?.rawValue ?? "à contrôler")")
                                .font(.caption).foregroundStyle(asset.condition?.color ?? Color.gray)
                            let flagged = (asset.components ?? []).filter { $0.state == .watch || $0.state == .faulty || $0.state == .replace }
                            if !flagged.isEmpty {
                                Text("Contrôles à reprendre : " + flagged.map { $0.name }.joined(separator: ", "))
                                    .font(.caption2).foregroundStyle(.orange).lineLimit(2)
                            }
                        }
                    }
                }
            }

            ForEach(BoxInventorySection.allCases) { section in
                Section {
                    ForEach(inventory.lines.indices.filter { inventory.lines[$0].section == section }, id: \.self) { index in
                        BoxInventoryLineEditor(line: $inventory.lines[index])
                    }
                    if section == .wallBalls {
                        Button { showingAddBall = true } label: { Label("Ajouter un autre poids de wall ball", systemImage: "plus.circle") }
                    }
                } header: { Text("\(section.rawValue) · \(count(for: section))") }
            }

            Section("Export à transmettre") {
                Button {
                    do { shareURL = try InventoryPDF.create(facilityName: facilityName, ergos: ergos, inventory: inventory) }
                    catch { errorMessage = "Impossible de créer le PDF : \(error.localizedDescription)" }
                } label: { Label("Créer et partager l’inventaire PDF", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.borderedProminent).tint(GymStyle.orange)
                Text("Le PDF récapitule les quantités recensées, les unités sans défaut déclaré, les défectueux, leurs détails et les contrôles cochés. Le menu de partage de l’iPhone ou de l’iPad permet de l’imprimer ou de le transmettre par Mail, WhatsApp et les apps disponibles.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Repères de contrôle fabricants") {
                Link("Concept2 · entretien du RowErg", destination: URL(string: "https://www.concept2.com/support/indoor-rowers/rowerg/maintenance")!)
                Link("Concept2 · entretien du SkiErg", destination: URL(string: "https://www.concept2.com/support/skierg/skierg2/maintenance")!)
                Link("Concept2 · entretien du BikeErg", destination: URL(string: "https://www.concept2.com/support/bikeerg/maintenance")!)
                Link("Eleiko · entretien des barres et disques", destination: URL(string: "https://eleiko.com/fr-fr/stories/caring-for-your-eleiko-bar")!)
                Link("Rogue · poids disponibles des wall balls", destination: URL(string: "https://www.roguefitness.com/fr/rogue-kg-medicine-balls")!)
            }
        }
        .navigationTitle("Inventaire détaillé")
        .onChange(of: inventory) { _, value in BoxInventoryStorage.save(value) }
        .onAppear { BoxInventoryStorage.save(inventory) }
        .sheet(isPresented: Binding(get: { shareURL != nil }, set: { if !$0 { shareURL = nil } })) {
            if let shareURL { ActivitySheet(items: [shareURL]) }
        }
        .alert("Inventaire", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
        .sheet(isPresented: $showingAddBall) {
            NavigationStack {
                Form {
                    Section("Nouveau poids") {
                        TextField("Ex. 13 kg ou 28 lb", text: $newBallWeight)
                            .textInputAutocapitalization(.never)
                        Text("La nouvelle ligne sera enregistrée dans l’inventaire de cette box.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Ajouter un wall ball")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuler") { newBallWeight = ""; showingAddBall = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Ajouter") { addBallWeight(); showingAddBall = false }
                            .disabled(newBallWeight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }

    private func count(for section: BoxInventorySection) -> Int {
        inventory.lines.filter { $0.section == section }.reduce(0) { $0 + $1.quantity }
    }

    private func addBallWeight() {
        let weight = newBallWeight.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !weight.isEmpty else { return }
        let title = "Wall ball · \(weight)"
        let id = "\(BoxInventorySection.wallBalls.rawValue)|\(title)"
        guard !inventory.lines.contains(where: { $0.id == id }) else { newBallWeight = ""; return }
        let checks = ["Enveloppe : coupures, trous ou abrasion", "Coutures et surpiqûres intactes", "Pas de fuite de rembourrage", "Forme et équilibre conservés", "Poids et étiquette lisibles", "Nettoyage et désinfection compatibles"]
        inventory.lines.append(BoxInventoryLine(id: id, section: .wallBalls, title: title,
                                                checks: checks.map { BoxInventoryCheck(id: "\(id)|\($0)", title: $0) }))
        newBallWeight = ""
    }
}

private struct BoxInventoryLineEditor: View {
    @Binding var line: BoxInventoryLine
    var body: some View {
        DisclosureGroup {
            Stepper("Quantité présente : \(line.quantity)", value: $line.quantity, in: 0...1000)
            Stepper("Défectueux : \(line.defective)", value: $line.defective, in: 0...max(0, line.quantity))
            LabeledContent("En état / sans défaut déclaré", value: "\(max(0, line.quantity - line.defective))")
            if line.defective > 0 {
                TextField("Décrire les défauts observés", text: $line.defectDetails, axis: .vertical)
                    .lineLimit(2...5)
            }
            ForEach($line.checks) { $check in
                VStack(alignment: .leading, spacing: 5) {
                    Toggle(check.title, isOn: $check.done).tint(GymStyle.orange)
                    if check.done {
                        TextField("Observation facultative", text: $check.note, axis: .vertical).lineLimit(1...3)
                    }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(line.title).font(.subheadline.bold())
                Text("\(line.quantity) présents · \(line.defective) défectueux · \(max(0, line.quantity - line.defective)) sans défaut déclaré")
                    .font(.caption).foregroundStyle(line.defective > 0 ? Color.orange : Color.gray)
                if !line.defectDetails.isEmpty { Text(line.defectDetails).font(.caption2).foregroundStyle(.secondary).lineLimit(2) }
            }
        }
        .onChange(of: line.quantity) { _, value in
            if line.defective > value { line.defective = value }
        }
    }
}

private struct InventoryPDFRow {
    var equipment: String
    var quantity: String
    var ok: String
    var watch: String
    var defective: String
    var details: String
}

private enum InventoryPDF {
    static func create(facilityName: String, ergos: [ClientAsset], inventory: FacilityBoxInventory) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 842, height: 595)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        var y: CGFloat = 32
        var context: UIGraphicsPDFRendererContext?
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("GymRenov-Inventaire-\(UUID().uuidString).pdf")
        let rows = makeRows(ergos: ergos, inventory: inventory)
        let headers = InventoryPDFRow(equipment: "Matériel / modèle / série", quantity: "Qté", ok: "OK", watch: "À surveiller", defective: "Défectueux", details: "Défauts, contrôles et actions réalisées")
        try renderer.writePDF(to: url) { pdf in
            context = pdf
            pdf.beginPage()
            y = 32
            draw("INVENTAIRE MATÉRIEL · GYMRENOV", x: 32, width: 778, font: .boldSystemFont(ofSize: 17), color: UIColor.systemOrange)
            draw(facilityName, x: 32, width: 778, font: .boldSystemFont(ofSize: 15), color: .black)
            draw("Édité le \(Date.now.formatted(date: .long, time: .shortened))", x: 32, width: 778, font: .systemFont(ofSize: 9), color: .darkGray)
            draw("Les quantités OK sont celles sans défaut déclaré. Les contrôles notés FAIT sont attribués à la fiche du matériel ; suivre la notice du fabricant.", x: 32, width: 778, font: .systemFont(ofSize: 8), color: .darkGray)
            drawTableRow(headers, header: true)
            var lastSection = ""
            for row in rows {
                let section = row.equipment.components(separatedBy: "\n").first ?? ""
                if section.hasPrefix("# ") {
                    if section != lastSection { draw(section, x: 32, width: 778, font: .boldSystemFont(ofSize: 10), color: UIColor.systemOrange); lastSection = section }
                } else { drawTableRow(row, header: false) }
            }
            draw("Bilan : \(rows.filter { !$0.equipment.hasPrefix("# ") }.reduce(0) { $0 + (Int($1.defective) ?? 0) }) unité(s) défectueuse(s) déclarée(s).", x: 32, width: 778, font: .boldSystemFont(ofSize: 9), color: .black)
        }
        func draw(_ text: String, x: CGFloat, width: CGFloat, font: UIFont, color: UIColor) {
            let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
            let rect = (text as NSString).boundingRect(with: CGSize(width: width, height: 400), options: options,
                                                       attributes: [.font: font], context: nil).integral
            if y + rect.height > page.height - 30 { context?.beginPage(); y = 30 }
            (text as NSString).draw(in: CGRect(x: x, y: y, width: width, height: rect.height),
                                    withAttributes: [.font: font, .foregroundColor: color])
            y += rect.height + 5
        }

        func drawTableRow(_ row: InventoryPDFRow, header: Bool) {
            let values = [row.equipment, row.quantity, row.ok, row.watch, row.defective, row.details]
            let widths: [CGFloat] = [180, 40, 40, 80, 80, 358]
            let font = header ? UIFont.boldSystemFont(ofSize: 8) : UIFont.systemFont(ofSize: 8)
            let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
            let heights = zip(values, widths).map { text, width in
                (text as NSString).boundingRect(with: CGSize(width: width - 5, height: 500), options: options,
                                                attributes: [.font: font], context: nil).height
            }
            let rowHeight = max(22, heights.max() ?? 10) + 8
            if y + rowHeight > page.height - 30 { context?.beginPage(); y = 30 }
            let colors = header ? UIColor(white: 0.9, alpha: 1) : UIColor(white: 0.96, alpha: 1)
            let rowRect = CGRect(x: 32, y: y, width: 778, height: rowHeight)
            colors.setFill(); UIRectFill(rowRect)
            var x: CGFloat = 32
            for (value, width) in zip(values, widths) {
                (value as NSString).draw(in: CGRect(x: x + 2, y: y + 3, width: width - 5, height: rowHeight - 4),
                                         withAttributes: [.font: font, .foregroundColor: UIColor.black])
                x += width
            }
            y += rowHeight + 1
        }

        func makeRows(ergos: [ClientAsset], inventory: FacilityBoxInventory) -> [InventoryPDFRow] {
            var result = [InventoryPDFRow(equipment: "# ERGOMÈTRES · FICHES INDIVIDUELLES", quantity: "", ok: "", watch: "", defective: "", details: "")]
            for asset in ergos {
                let components = asset.components ?? ErgParts.initial(model: asset.model)
                let maintenanceTasks = asset.maintenanceTasks ?? ErgMaintenanceCatalog.tasks(model: asset.model, brand: asset.brand)
                let problem = components.filter { $0.state == .watch || $0.state == .faulty || $0.state == .replace }
                let serial = asset.serial.isEmpty ? "non renseigné" : asset.serial
                let equipment = "\(asset.name) · \(asset.brand) \(asset.model)\nN° série : \(serial)"
                let summary = [asset.conditionNote,
                               asset.replacementPart.map { "Pièce à remplacer : \($0)" },
                               problem.isEmpty ? nil : "Points à reprendre : \(problem.map(\.name).joined(separator: ", "))",
                               asset.maintenanceUpdatedAt.map { "Actions renseignées le \($0.formatted(date: .abbreviated, time: .shortened))" }]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                result.append(InventoryPDFRow(equipment: equipment, quantity: "\(asset.quantity)",
                                              ok: asset.condition == .ok ? "\(asset.quantity)" : "0",
                                              watch: asset.condition == .watch ? "\(asset.quantity)" : "0",
                                              defective: asset.condition == .faulty || asset.condition == .repair ? "\(asset.quantity)" : "0",
                                              details: summary.isEmpty ? "État : \(asset.condition?.rawValue ?? "à contrôler")" : summary))
                for task in maintenanceTasks.sorted(by: { $0.priority == $1.priority ? $0.title < $1.title : $0.priority == .principal }) {
                    let status = task.done ? "FAIT" : "À FAIRE"
                    let note = task.note.isEmpty ? "" : " · \(task.note)"
                    result.append(InventoryPDFRow(equipment: "↳ \(asset.name) · série \(serial)", quantity: "", ok: "", watch: "", defective: "",
                                                  details: "\(status) · \(task.priority.rawValue) · \(task.title)\(note)"))
                }
                for component in components {
                    let note = component.note.isEmpty ? "" : " · \(component.note)"
                    result.append(InventoryPDFRow(equipment: "↳ \(asset.name) · série \(serial)", quantity: "", ok: "", watch: "", defective: "",
                                                  details: "PIÈCE · \(component.name) · \(component.state.rawValue)\(note)"))
                }
            }
            for section in BoxInventorySection.allCases {
                result.append(InventoryPDFRow(equipment: "# \(section.rawValue.uppercased())", quantity: "", ok: "", watch: "", defective: "", details: ""))
                for line in inventory.lines.filter({ $0.section == section }) {
                    let checked = line.checks.filter(\.done).map { $0.title + ($0.note.isEmpty ? "" : ": \($0.note)") }.joined(separator: "; ")
                    let details = [line.defectDetails.isEmpty ? nil : "Défauts : \(line.defectDetails)", checked.isEmpty ? nil : "Contrôles faits : \(checked)"]
                        .compactMap { $0 }.joined(separator: " · ")
                    result.append(InventoryPDFRow(equipment: line.title, quantity: "\(line.quantity)",
                                                  ok: "\(max(0, line.quantity - line.defective))", watch: "—",
                                                  defective: "\(line.defective)", details: details.isEmpty ? "—" : details))
                }
            }
            return result
        }
        return url
    }
}
