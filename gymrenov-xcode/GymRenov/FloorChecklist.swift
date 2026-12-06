import SwiftUI
import UIKit
import PDFKit
import Vision
import UniformTypeIdentifiers

private struct FloorTask: Identifiable {
    let id: String
    let title: String
}

private struct FloorTaskSection: Identifiable {
    let id: String
    let title: String
    let tasks: [FloorTask]
}

enum FloorChecklistPeriod: String, CaseIterable, Identifiable, Codable, Equatable {
    case ergosEveryFewWeeks
    case monthly
    case monthOne
    case monthTwo
    case monthThree

    var id: String { rawValue }
    var title: String {
        switch self {
        case .ergosEveryFewWeeks: return "Nettoyage des ergomètres · toutes les 2 à 4 semaines"
        case .monthly: return "Tour mensuel · zones oubliées et 4 ergomètres"
        case .monthOne: return "Mois 1 · barres, disques, rig et racks"
        case .monthTwo: return "Mois 2 · dumbbells, kettlebells et ballons"
        case .monthThree: return "Mois 3 · accessoires, boxes, tapis et traîneaux"
        }
    }
    var shortTitle: String {
        switch self {
        case .ergosEveryFewWeeks: return "Ergomètres (2 à 4 semaines)"
        case .monthly: return "Tour mensuel + 4 ergomètres"
        case .monthOne: return "Mois 1 - Barres / rig / racks"
        case .monthTwo: return "Mois 2 - Poids / ballons"
        case .monthThree: return "Mois 3 - Accessoires / tapis"
        }
    }
}

struct FloorChecklistLine: Codable, Identifiable {
    var id: String
    var title: String
    var done: Bool
}

struct FloorChecklistReport: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var facilityID: String? = nil
    var facilityName: String
    var period: FloorChecklistPeriod
    var lines: [FloorChecklistLine]
    var ergoNumbers: String
    var duration: String
    var notes: String

    var completedCount: Int { lines.filter(\.done).count }
    var progress: String { "\(completedCount) / \(lines.count) tâches cochées" }
    var summary: String {
        var text = "Compte rendu d’entretien du floor - GymRenov\n"
        text += "Date : \(date.formatted(date: .long, time: .shortened))\n"
        text += "Client : \(facilityName.isEmpty ? "À renseigner" : facilityName)\n"
        text += "Période : \(period.shortTitle)\n"
        if !ergoNumbers.isEmpty { text += "Ergomètres concernés : \(ergoNumbers)\n" }
        text += "Avancement : \(progress)\n\n"
        text += "Tâches réalisées\n"
        let done = lines.filter(\.done)
        text += done.isEmpty ? "Aucune tâche cochée.\n" : done.map { "• \($0.title)" }.joined(separator: "\n") + "\n"
        let pending = lines.filter { !$0.done }
        if !pending.isEmpty {
            text += "\nNon cochées / à terminer\n"
            text += pending.map { "• \($0.title)" }.joined(separator: "\n") + "\n"
        }
        if !duration.isEmpty { text += "\nDurée : \(duration)\n" }
        if !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { text += "\nAnomalies / remarques\n\(notes)\n" }
        text += "\nMatériel dangereux sorti du floor immédiatement. Aucun achat sans validation d’Antoine."
        return text
    }
}

struct ClientSuppliedChecklist: Codable, Identifiable {
    var id = UUID()
    var facilityID: String
    var title: String
    var sourceFileName: String
    var createdAt = Date()
    var period: FloorChecklistPeriod? = nil
    var tasks: [ClientSuppliedChecklistTask]
    var draftNotes = ""
}

struct ClientSuppliedChecklistTask: Codable, Identifiable {
    var id = UUID()
    var title: String
    var done = false
}

struct ClientSuppliedChecklistReport: Codable, Identifiable {
    var id = UUID()
    var facilityID: String
    var facilityName: String
    var checklistTitle: String
    var sourceFileName: String
    var date: Date
    var period: FloorChecklistPeriod? = nil
    var tasks: [FloorChecklistLine]
    var notes: String

    var summary: String {
        let done = tasks.filter(\.done)
        let pending = tasks.filter { !$0.done }
        var text = "Compte rendu · \(checklistTitle)\nClient : \(facilityName)\nDate : \(date.formatted(date: .long, time: .shortened))\n"
        if let period { text += "Période : \(period.shortTitle)\n" }
        text += "Avancement : \(done.count) / \(tasks.count) tâches cochées\n\nTâches réalisées\n"
        text += done.isEmpty ? "Aucune tâche cochée.\n" : done.map { "• \($0.title)" }.joined(separator: "\n") + "\n"
        if !pending.isEmpty { text += "\nNon cochées / à terminer\n" + pending.map { "• \($0.title)" }.joined(separator: "\n") + "\n" }
        if !notes.isEmpty { text += "\nAnomalies / remarques\n\(notes)\n" }
        if !sourceFileName.isEmpty { text += "\nListe fournie par le client : \(sourceFileName)" }
        return text
    }
}

fileprivate struct FloorChecklistDraft: Codable {
    var date = Date()
    var facilityID = ""
    var period: FloorChecklistPeriod = .ergosEveryFewWeeks
    var checkedIDs: Set<String> = []
    var ergoNumbers = ""
    var duration = ""
    var notes = ""
}

enum FloorChecklistPersistence {
    private static let reportsKey = "gymrenov.floorChecklist.reports.v1"
    private static let clientListsKey = "gymrenov.clientSuppliedChecklists.v1"
    private static let clientReportsKey = "gymrenov.clientSuppliedChecklistReports.v1"
    static func loadReports() -> [FloorChecklistReport] {
        guard let data = UserDefaults.standard.data(forKey: reportsKey),
              let reports = try? JSONDecoder().decode([FloorChecklistReport].self, from: data) else { return [] }
        return reports
    }
    static func saveReports(_ reports: [FloorChecklistReport]) {
        guard let data = try? JSONEncoder().encode(reports) else { return }
        UserDefaults.standard.set(data, forKey: reportsKey)
    }
    static func loadClientLists() -> [ClientSuppliedChecklist] {
        guard let data = UserDefaults.standard.data(forKey: clientListsKey),
              let lists = try? JSONDecoder().decode([ClientSuppliedChecklist].self, from: data) else { return [] }
        return lists
    }
    static func saveClientLists(_ lists: [ClientSuppliedChecklist]) {
        guard let data = try? JSONEncoder().encode(lists) else { return }
        UserDefaults.standard.set(data, forKey: clientListsKey)
    }
    static func loadClientReports() -> [ClientSuppliedChecklistReport] {
        guard let data = UserDefaults.standard.data(forKey: clientReportsKey),
              let reports = try? JSONDecoder().decode([ClientSuppliedChecklistReport].self, from: data) else { return [] }
        return reports
    }
    static func saveClientReports(_ reports: [ClientSuppliedChecklistReport]) {
        guard let data = try? JSONEncoder().encode(reports) else { return }
        UserDefaults.standard.set(data, forKey: clientReportsKey)
    }
    static func deleteClientData(facilityID: UUID) {
        let id = facilityID.uuidString
        saveReports(loadReports().filter { $0.facilityID != id })
        saveClientLists(loadClientLists().filter { $0.facilityID != id })
        saveClientReports(loadClientReports().filter { $0.facilityID != id })
        for period in FloorChecklistPeriod.allCases {
            UserDefaults.standard.removeObject(forKey: draftKey(facilityID: id, period: period))
        }
    }
    fileprivate static func loadDraft(facilityID: String, period: FloorChecklistPeriod) -> FloorChecklistDraft? {
        let key = draftKey(facilityID: facilityID, period: period)
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(FloorChecklistDraft.self, from: data)
    }
    fileprivate static func saveDraft(_ draft: FloorChecklistDraft) {
        guard let data = try? JSONEncoder().encode(draft) else { return }
        UserDefaults.standard.set(data, forKey: draftKey(facilityID: draft.facilityID, period: draft.period))
    }
    fileprivate static func draftKey(facilityID: String, period: FloorChecklistPeriod) -> String {
        "gymrenov.floorChecklist.draft.v2.\(facilityID.isEmpty ? "sans-client" : facilityID).\(period.rawValue)"
    }
}

@MainActor
private final class FloorChecklistStore: ObservableObject {
    @Published var draft: FloorChecklistDraft { didSet { FloorChecklistPersistence.saveDraft(draft) } }
    @Published private(set) var reports: [FloorChecklistReport] = []

    init(facilityID: UUID? = nil) {
        let clientID = facilityID?.uuidString ?? ""
        draft = FloorChecklistPersistence.loadDraft(facilityID: clientID, period: .ergosEveryFewWeeks)
            ?? FloorChecklistDraft(facilityID: clientID)
        reports = FloorChecklistPersistence.loadReports()
    }

    func selectFacility(_ facilityID: String) {
        guard facilityID != draft.facilityID else { return }
        let period = draft.period
        draft = FloorChecklistPersistence.loadDraft(facilityID: facilityID, period: period)
            ?? FloorChecklistDraft(facilityID: facilityID, period: period)
    }

    func selectPeriod(_ period: FloorChecklistPeriod) {
        guard period != draft.period else { return }
        let facilityID = draft.facilityID
        draft = FloorChecklistPersistence.loadDraft(facilityID: facilityID, period: period)
            ?? FloorChecklistDraft(facilityID: facilityID, period: period)
    }

    func update(_ change: (inout FloorChecklistDraft) -> Void) {
        var value = draft
        change(&value)
        draft = value
    }

    func toggle(_ id: String) {
        update { value in
            if value.checkedIDs.contains(id) { value.checkedIDs.remove(id) }
            else { value.checkedIDs.insert(id) }
        }
    }

    func saveReport(facilityName: String, sections: [FloorTaskSection]) {
        let allLines = sections.flatMap(\.tasks).map { task in
            FloorChecklistLine(id: task.id, title: task.title, done: draft.checkedIDs.contains(task.id))
        }
        let report = FloorChecklistReport(date: draft.date, facilityID: draft.facilityID, facilityName: facilityName,
                                          period: draft.period, lines: allLines,
                                          ergoNumbers: draft.ergoNumbers, duration: draft.duration,
                                          notes: draft.notes)
        reports.insert(report, at: 0)
        if reports.count > 2000 { reports = Array(reports.prefix(2000)) }
        FloorChecklistPersistence.saveReports(reports)
    }

}

private enum FloorChecklistCatalog {
    private static func task(_ id: String, _ title: String) -> FloorTask { FloorTask(id: id, title: title) }
    static let everyVisit: [FloorTask] = [
        task("outside_courses", "Intervenir hors des cours, sur le créneau convenu avec Antoine."),
        task("put_back", "Remettre chaque objet à sa place et laisser le floor prêt à l’emploi."),
        task("followup", "Compléter le suivi : date, tâches, numéros des ergomètres et anomalies."),
        task("tell_antoine", "Signaler tout problème à Antoine avec une photo, le jour même.")
    ]
    static let ergoCleaning: [FloorTask] = [
        task("erg_contacts", "Essuyer poignées, guidons, sièges, selles, cale-pieds et sangles."),
        task("erg_rails", "Nettoyer le rail de chaque rameur sur toute sa longueur."),
        task("erg_screens", "Dépoussiérer les écrans au chiffon à peine humide, sans pulvériser dessus."),
        task("erg_grills", "Aspirer les grilles et la poussière autour du volant ou de la turbine."),
        task("erg_floor", "Nettoyer le sol sous et autour de chaque ergomètre.")
    ]
    static let forgottenZones: [FloorTask] = [
        task("high_webs", "En hauteur : toiles, angles, luminaires, poutres, dessus du rig et des racks."),
        task("high_fixtures", "Nettoyer rebords, encadrements, rail de porte, aérations, ventilateurs, enceintes, écrans et tableaux."),
        task("floor_edges", "Nettoyer les coins, plinthes, pieds des racks et pieds du rig."),
        task("floor_storage", "Nettoyer dessous et arrière des rangements : barres, dumbbells, kettlebells, disques et wall balls."),
        task("floor_move", "Déplacer les ergomètres, boxes et bancs de la zone de stockage ; aspirer puis remettre en place."),
        task("floor_chalk", "Nettoyer derrière les seaux de magnésie et autour de l’accueil côté floor."),
        task("floor_month", "Déplacer tout objet resté au même endroit depuis un mois et nettoyer dessous.")
    ]
    static let ergoMaintenance: [FloorTask] = [
        task("maint_casing", "Ouvrir le carter uniquement si la notice le prévoit ; aspirer la poussière intérieure."),
        task("maint_chain", "Nettoyer et huiler légèrement la chaîne, ou vérifier l’usure et la tension de la courroie / corde."),
        task("maint_screws", "Vérifier la visserie : pieds, pédales, manivelles, guidon, selle et support d’écran."),
        task("maint_wear", "Contrôler roulettes de siège, élastique de rappel, sangles de pieds et poignées."),
        task("maint_test", "Tester quelques mouvements : bruit, à-coups, allumage et comptage de l’écran."),
        task("maint_battery", "Vérifier les piles de l’écran et remplacer si besoin."),
        task("maint_manual", "Suivre la notice d’entretien du fabricant pour le modèle exact."),
        task("maint_all_clean", "Faire aussi le nettoyage courant de toutes les zones de contact, rails et grilles.")
    ]
    static let monthOne: [FloorTask] = [
        task("m1_bars", "Brosser le moletage des barres à la brosse nylon ; essuyer et passer un chiffon très légèrement huilé."),
        task("m1_plates", "Essuyer les disques et colliers, puis aspirer les supports de rangement."),
        task("m1_rig", "Brosser la magnésie des barres de traction ; essuyer les montants et les J-cups."),
        task("m1_check_sleeves", "Contrôler rotation des manchons, barre tordue ou points de rouille."),
        task("m1_check_plates", "Contrôler disques fendus ou gondolés et colliers qui ne serrent plus."),
        task("m1_check_rig", "Contrôler visserie desserrée et protections de J-cups usées.")
    ]
    static let monthTwo: [FloorTask] = [
        task("m2_dumbbells", "Brosser les poignées des dumbbells, essuyer les têtes et nettoyer l’étagère."),
        task("m2_kettlebells", "Brosser les poignées des kettlebells, essuyer et nettoyer l’étagère."),
        task("m2_balls", "Essuyer wall balls, med balls et sandbags au chiffon humide avec un produit doux."),
        task("m2_check_dumbbells", "Contrôler les têtes de dumbbells qui tournent ou prennent du jeu."),
        task("m2_check_kettlebells", "Repérer rouille et éclats de peinture coupants."),
        task("m2_check_balls", "Repérer coutures qui lâchent et fuites de remplissage.")
    ]
    static let monthThree: [FloorTask] = [
        task("m3_rings", "Essuyer, démêler et ranger anneaux, sangles et cordes."),
        task("m3_boxes", "Essuyer et désinfecter les surfaces en contact avec la peau."),
        task("m3_small", "Trier, essuyer et ranger cordes à sauter, élastiques et petit matériel."),
        task("m3_sleds", "Essuyer les traîneaux et aspirer leur piste ou zone de stockage."),
        task("m3_check_rings", "Contrôler sangles effilochées, boucles, mousquetons et usure des cordes."),
        task("m3_check_boxes", "Contrôler stabilité des boxes et bancs, vis et revêtements."),
        task("m3_check_small", "Sortir immédiatement les élastiques craquelés ; repérer les câbles abîmés."),
        task("m3_check_sleds", "Contrôler patins, sangles et harnais des traîneaux.")
    ]

    static func sections(for period: FloorChecklistPeriod) -> [FloorTaskSection] {
        var result = [FloorTaskSection(id: "general", title: "À chaque passage", tasks: everyVisit)]
        switch period {
        case .ergosEveryFewWeeks:
            result.append(FloorTaskSection(id: "ergoclean", title: "Toutes les 2 à 4 semaines · tous les ergomètres", tasks: ergoCleaning))
        case .monthly:
            result.append(FloorTaskSection(id: "zones", title: "Chaque mois · zones oubliées", tasks: forgottenZones))
            result.append(FloorTaskSection(id: "ergomaint", title: "Chaque mois · entretien complet des 4 ergomètres suivants", tasks: ergoMaintenance))
        case .monthOne:
            result += [FloorTaskSection(id: "zones", title: "Chaque mois · zones oubliées", tasks: forgottenZones),
                       FloorTaskSection(id: "ergomaint", title: "Chaque mois · entretien complet des 4 ergomètres suivants", tasks: ergoMaintenance),
                       FloorTaskSection(id: "month1", title: "Mois 1 · barres, disques, colliers, rig et racks", tasks: monthOne)]
        case .monthTwo:
            result += [FloorTaskSection(id: "zones", title: "Chaque mois · zones oubliées", tasks: forgottenZones),
                       FloorTaskSection(id: "ergomaint", title: "Chaque mois · entretien complet des 4 ergomètres suivants", tasks: ergoMaintenance),
                       FloorTaskSection(id: "month2", title: "Mois 2 · dumbbells, kettlebells, wall balls, med balls et sandbags", tasks: monthTwo)]
        case .monthThree:
            result += [FloorTaskSection(id: "zones", title: "Chaque mois · zones oubliées", tasks: forgottenZones),
                       FloorTaskSection(id: "ergomaint", title: "Chaque mois · entretien complet des 4 ergomètres suivants", tasks: ergoMaintenance),
                       FloorTaskSection(id: "month3", title: "Mois 3 · accessoires, boxes, bancs, tapis, petit matériel et traîneaux", tasks: monthThree)]
        }
        return result
    }
}

private struct FloorShareFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct FloorChecklistView: View {
    @EnvironmentObject private var business: BusinessStore
    @StateObject private var store: FloorChecklistStore
    @State private var shareFile: FloorShareFile?
    @State private var shareText: String?
    @State private var showSavedAlert = false

    init(facilityID: UUID? = nil) {
        _store = StateObject(wrappedValue: FloorChecklistStore(facilityID: facilityID))
    }

    private var selectedFacility: Facility? {
        business.facilities.first { $0.id.uuidString == store.draft.facilityID }
    }
    private var sections: [FloorTaskSection] { FloorChecklistCatalog.sections(for: store.draft.period) }
    private var allTasks: [FloorTask] { sections.flatMap(\.tasks) }
    private var currentReport: FloorChecklistReport {
        FloorChecklistReport(date: store.draft.date,
                             facilityID: store.draft.facilityID,
                             facilityName: selectedFacility?.name ?? "",
                             period: store.draft.period,
                             lines: allTasks.map { FloorChecklistLine(id: $0.id, title: $0.title, done: store.draft.checkedIDs.contains($0.id)) },
                             ergoNumbers: store.draft.ergoNumbers,
                             duration: store.draft.duration,
                             notes: store.draft.notes)
    }

    var body: some View {
        List {
            Section {
                Picker("Période", selection: Binding(get: { store.draft.period }, set: { store.selectPeriod($0) })) {
                    ForEach(FloorChecklistPeriod.allCases) { period in Text(period.title).tag(period) }
                }
                Picker("Box / salle", selection: Binding(get: { store.draft.facilityID }, set: { store.selectFacility($0) })) {
                    Text("Choisir un client").tag("")
                    ForEach(business.facilities.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) { facility in
                        Text(facility.name).tag(facility.id.uuidString)
                    }
                }
                DatePicker("Date du passage", selection: Binding(get: { store.draft.date }, set: { value in
                    store.update { $0.date = value }
                }), displayedComponents: [.date, .hourAndMinute])
                if store.draft.period != .ergosEveryFewWeeks {
                    TextField("Numéros des 4 ergomètres", text: Binding(get: { store.draft.ergoNumbers }, set: { value in
                        store.update { $0.ergoNumbers = value }
                    }))
                }
                TextField("Durée (ex. 2 h 30)", text: Binding(get: { store.draft.duration }, set: { value in
                    store.update { $0.duration = value }
                }))
            } header: { Text("Détails de l’intervention") }

            Section {
                HStack {
                    Label("Avancement", systemImage: "checkmark.circle.fill")
                    Spacer()
                    Text("\(store.draft.checkedIDs.intersection(Set(allTasks.map(\.id))).count) / \(allTasks.count)")
                        .foregroundStyle(GymStyle.orange).fontWeight(.bold)
                }
            }

            ForEach(sections) { section in
                Section(section.title) {
                    ForEach(section.tasks) { task in
                        Toggle(isOn: Binding(get: { store.draft.checkedIDs.contains(task.id) }, set: { _ in store.toggle(task.id) })) {
                            Text(task.title).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }
                        .tint(GymStyle.orange)
                    }
                }
            }

            Section("Anomalies et remarques") {
                TextEditor(text: Binding(get: { store.draft.notes }, set: { value in
                    store.update { $0.notes = value }
                }))
                .frame(minHeight: 100)
                .overlay(alignment: .topLeading) {
                    if store.draft.notes.isEmpty { Text("Pièce à commander, panne, action à suivre…").foregroundStyle(.secondary).padding(.top, 8).padding(.leading, 5).allowsHitTesting(false) }
                }
            }

            Section {
                Button {
                    store.saveReport(facilityName: selectedFacility?.name ?? "", sections: sections)
                    store.update { value in
                        value.checkedIDs = []
                        value.ergoNumbers = ""
                        value.duration = ""
                        value.notes = ""
                        value.date = .now
                    }
                    showSavedAlert = true
                } label: {
                    Label("Enregistrer le compte rendu", systemImage: "tray.and.arrow.down.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(GymStyle.orange)
                Button { shareText = currentReport.summary } label: {
                    Label("Partager le texte · WhatsApp, SMS…", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                }
                Button {
                    if let url = try? FloorReportPDF.make(currentReport) { shareFile = FloorShareFile(url: url) }
                } label: {
                    Label("Partager le compte rendu en PDF", systemImage: "doc.richtext").frame(maxWidth: .infinity)
                }
            } footer: {
                Text("Les cases cochées sont enregistrées automatiquement sur cet iPhone. Le partage iOS permet de choisir WhatsApp, Messages, Mail ou une autre app installée.")
            }

            if !clientReports.isEmpty {
                Section("Comptes rendus enregistrés") {
                    ForEach(clientReports) { report in
                        NavigationLink { FloorReportDetailView(report: report) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(report.facilityName.isEmpty ? "Client à renseigner" : report.facilityName).font(.headline)
                                Text(report.period.shortTitle).font(.subheadline)
                                Text("\(report.date.formatted(date: .abbreviated, time: .shortened)) · \(report.progress)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }.padding(.vertical, 3)
                        }
                    }
                }
            }
        }
        .navigationTitle("Suivi du floor")
        .scrollContentBackground(.hidden)
        .background(GymBackdrop())
        .sheet(item: $shareFile) { file in ActivitySheet(items: [file.url]) }
        .sheet(isPresented: Binding(get: { shareText != nil }, set: { if !$0 { shareText = nil } })) {
            if let shareText { ActivitySheet(items: [shareText]) }
        }
        .alert("Compte rendu enregistré", isPresented: $showSavedAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Tu peux le retrouver dans la liste en bas, puis le partager en texte ou en PDF.")
        }
    }

    private var clientReports: [FloorChecklistReport] {
        store.reports.filter {
            $0.facilityID == store.draft.facilityID ||
            ($0.facilityID == nil && selectedFacility != nil && $0.facilityName == selectedFacility?.name)
        }
    }
}

struct FloorReportDetailView: View {
    let report: FloorChecklistReport
    @State private var shareFile: FloorShareFile?
    @State private var shareText = false

    var body: some View {
        List {
            Section("Intervention") {
                LabeledContent("Client", value: report.facilityName.isEmpty ? "À renseigner" : report.facilityName)
                LabeledContent("Période", value: report.period.shortTitle)
                LabeledContent("Date", value: report.date.formatted(date: .long, time: .shortened))
                LabeledContent("Tâches cochées", value: report.progress)
                if !report.ergoNumbers.isEmpty { LabeledContent("Ergomètres", value: report.ergoNumbers) }
                if !report.duration.isEmpty { LabeledContent("Durée", value: report.duration) }
            }
            Section("Tâches réalisées") {
                let completed = report.lines.filter(\.done)
                if completed.isEmpty { Text("Aucune tâche cochée.").foregroundStyle(.secondary) }
                ForEach(completed) { line in Label(line.title, systemImage: "checkmark.circle.fill").font(.subheadline).foregroundStyle(.green) }
            }
            Section("Non cochées / à terminer") {
                let pending = report.lines.filter { !$0.done }
                if pending.isEmpty { Text("Toutes les tâches prévues sont cochées.").foregroundStyle(.green) }
                ForEach(pending) { line in Label(line.title, systemImage: "circle").font(.subheadline).foregroundStyle(.secondary) }
            }
            if !report.notes.isEmpty { Section("Anomalies et remarques") { Text(report.notes) } }
            Section {
                Button { shareText = true } label: { Label("Partager le texte · WhatsApp, SMS…", systemImage: "square.and.arrow.up") }
                Button { if let url = try? FloorReportPDF.make(report) { shareFile = FloorShareFile(url: url) } } label: {
                    Label("Partager en PDF", systemImage: "doc.richtext")
                }
            }
        }
        .navigationTitle("Compte rendu")
        .sheet(item: $shareFile) { file in ActivitySheet(items: [file.url]) }
        .sheet(isPresented: $shareText) { ActivitySheet(items: [report.summary]) }
    }
}

private enum FloorReportPDF {
    static func make(_ report: FloorChecklistReport) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let safeClient = report.facilityName.isEmpty ? "Client" : report.facilityName
        let name = "Compte-rendu-floor-\(safeClient.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: " ", with: "-"))"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name).appendingPathExtension("pdf")
        let titleAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 19), .foregroundColor: UIColor(red: 0.09, green: 0.20, blue: 0.30, alpha: 1)]
        let headingAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 12), .foregroundColor: UIColor(red: 0.09, green: 0.20, blue: 0.30, alpha: 1)]
        let bodyAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 9.5), .foregroundColor: UIColor.darkGray]
        let smallAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 8), .foregroundColor: UIColor.gray]
        try renderer.writePDF(to: url) { context in
            var y: CGFloat = 42
            func startPage() {
                context.beginPage()
                y = 42
                ("GYMRENOV · COMPTE RENDU D’ENTRETIEN" as NSString).draw(at: CGPoint(x: 40, y: 20), withAttributes: smallAttributes)
            }
            func draw(_ value: String, attrs: [NSAttributedString.Key: Any], indent: CGFloat = 0, gap: CGFloat = 4) {
                let width = page.width - 80 - indent
                let font = attrs[.font] as? UIFont ?? UIFont.systemFont(ofSize: 9.5)
                let words = value.split(separator: " ").map(String.init)
                var line = ""
                var rows: [String] = []
                for word in words {
                    let candidate = line.isEmpty ? word : line + " " + word
                    if (candidate as NSString).size(withAttributes: [.font: font]).width > width, !line.isEmpty {
                        rows.append(line); line = word
                    } else { line = candidate }
                }
                if !line.isEmpty { rows.append(line) }
                let lineHeight = font.lineHeight + 1
                for row in rows {
                    if y + lineHeight > page.height - 38 { startPage() }
                    (row as NSString).draw(at: CGPoint(x: 40 + indent, y: y), withAttributes: attrs)
                    y += lineHeight
                }
                y += gap
            }
            startPage()
            draw("Compte rendu d’entretien du floor", attrs: titleAttributes, gap: 10)
            draw("Client : \(safeClient)", attrs: bodyAttributes)
            draw("Date : \(report.date.formatted(date: .long, time: .shortened))", attrs: bodyAttributes)
            draw("Période : \(report.period.shortTitle)", attrs: bodyAttributes)
            if !report.ergoNumbers.isEmpty { draw("Ergomètres concernés : \(report.ergoNumbers)", attrs: bodyAttributes) }
            if !report.duration.isEmpty { draw("Durée : \(report.duration)", attrs: bodyAttributes) }
            draw("Avancement : \(report.progress)", attrs: headingAttributes, gap: 8)
            draw("Tâches réalisées", attrs: headingAttributes, gap: 3)
            let done = report.lines.filter(\.done)
            if done.isEmpty { draw("Aucune tâche cochée.", attrs: bodyAttributes, indent: 8) }
            for line in done { draw("✓  \(line.title)", attrs: bodyAttributes, indent: 8, gap: 2) }
            let pending = report.lines.filter { !$0.done }
            if !pending.isEmpty {
                draw("Non cochées / à terminer", attrs: headingAttributes, gap: 3)
                for line in pending { draw("○  \(line.title)", attrs: smallAttributes, indent: 8, gap: 2) }
            }
            if !report.notes.isEmpty {
                draw("Anomalies et remarques", attrs: headingAttributes, gap: 3)
                draw(report.notes, attrs: bodyAttributes, indent: 8)
            }
            draw("Tout matériel dangereux doit être sorti du floor immédiatement. Aucun achat de pièce ou de produit sans validation d’Antoine.", attrs: smallAttributes, gap: 0)
        }
        return url
    }
}

struct ClientSuppliedChecklistsView: View {
    @EnvironmentObject private var business: BusinessStore
    let facilityID: UUID
    @State private var lists = FloorChecklistPersistence.loadClientLists()
    @State private var reports = FloorChecklistPersistence.loadClientReports()
    @State private var addingList = false

    private var facilityKey: String { facilityID.uuidString }
    private var facilityName: String { business.facility(facilityID)?.name ?? "Box ou salle" }
    private var clientLists: [ClientSuppliedChecklist] { lists.filter { $0.facilityID == facilityKey } }
    private var clientReports: [ClientSuppliedChecklistReport] { reports.filter { $0.facilityID == facilityKey } }

    var body: some View {
        List {
            Section {
                Button { addingList = true } label: {
                    Label("Ajouter un tableau ou une liste", systemImage: "plus.circle.fill")
                        .font(.headline).foregroundStyle(GymStyle.orange)
                }
                Text("Choisis un PDF, un fichier CSV, un texte ou une photo reçue du client. GymRenov extrait les lignes et les transforme en cases à cocher liées à cette fiche.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: { Text(facilityName) }

            Section("Listes de tâches") {
                if clientLists.isEmpty {
                    ContentUnavailableView("Aucune liste ajoutée", systemImage: "checklist", description: Text("Ajoute le tableau ou le document envoyé par cette salle."))
                }
                ForEach(clientLists) { checklist in
                    NavigationLink { ClientSuppliedChecklistRunView(checklistID: checklist.id, facilityID: facilityID) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(checklist.title).font(.headline)
                            Text("\(checklist.tasks.count) tâches · \(checklist.period?.shortTitle ?? "Période non définie")")
                                .font(.caption).foregroundStyle(.secondary)
                            Text("Source : \(checklist.sourceFileName)").font(.caption2).foregroundStyle(.secondary)
                        }.padding(.vertical, 3)
                    }
                    .swipeActions {
                        Button("Supprimer", role: .destructive) { deleteChecklist(checklist.id) }
                    }
                }
            }

            if !clientReports.isEmpty {
                Section("Comptes rendus envoyés / enregistrés") {
                    ForEach(clientReports) { report in
                        NavigationLink { ClientSuppliedChecklistReportView(report: report) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(report.checklistTitle).font(.headline)
                                Text("\(report.date.formatted(date: .abbreviated, time: .shortened)) · \(report.tasks.filter(\.done).count)/\(report.tasks.count) tâches")
                                    .font(.caption).foregroundStyle(.secondary)
                            }.padding(.vertical, 3)
                        }
                    }
                }
            }
        }
        .navigationTitle("Listes du client")
        .sheet(isPresented: $addingList) {
            ClientChecklistImportView(facilityID: facilityKey, facilityName: facilityName) { checklist in
                lists.insert(checklist, at: 0)
                FloorChecklistPersistence.saveClientLists(lists)
            }
        }
        .onAppear(perform: refresh)
    }

    private func refresh() {
        lists = FloorChecklistPersistence.loadClientLists()
        reports = FloorChecklistPersistence.loadClientReports()
    }

    private func deleteChecklist(_ id: UUID) {
        lists.removeAll { $0.id == id }
        FloorChecklistPersistence.saveClientLists(lists)
    }
}

private struct ClientChecklistImportView: View {
    @Environment(\.dismiss) private var dismiss
    let facilityID: String
    let facilityName: String
    let onSave: (ClientSuppliedChecklist) -> Void
    @State private var title = ""
    @State private var period: FloorChecklistPeriod = .ergosEveryFewWeeks
    @State private var sourceFileName = ""
    @State private var tasks: [ClientSuppliedChecklistTask] = []
    @State private var newTask = ""
    @State private var selectingFile = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Box / salle concernée") {
                    LabeledContent("Client", value: facilityName)
                    TextField("Nom de la liste", text: $title)
                    Picker("Période", selection: $period) {
                        ForEach(FloorChecklistPeriod.allCases) { option in Text(option.title).tag(option) }
                    }
                }
                Section("Importer le document") {
                    Button { selectingFile = true } label: {
                        Label(sourceFileName.isEmpty ? "Choisir un tableau, PDF, texte ou photo" : "Remplacer le document", systemImage: "doc.badge.plus")
                    }
                    if !sourceFileName.isEmpty { LabeledContent("Fichier", value: sourceFileName) }
                Text("Enregistre d’abord la pièce jointe dans Fichiers. Pour Excel, exporte le tableau en CSV ou PDF avant de le choisir. Les photos et les PDF scannés sont lus par reconnaissance de texte.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Aperçu - \(tasks.count) tâches") {
                    if tasks.isEmpty {
                        Text("Choisis un document pour extraire les lignes, ou ajoute des tâches manuellement.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach($tasks) { task in
                        HStack {
                            TextField("Tâche à cocher", text: task.title).font(.subheadline)
                            Spacer(minLength: 8)
                            Button(role: .destructive) { tasks.removeAll { $0.id == task.wrappedValue.id } } label: {
                                Image(systemName: "minus.circle.fill")
                            }.buttonStyle(.borderless)
                        }
                    }
                    HStack {
                        TextField("Ajouter une tâche", text: $newTask)
                        Button("Ajouter") { addManualTask() }
                            .disabled(newTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                Section {
                    Text("Vérifie l’aperçu avant l’ajout. Chaque ligne enregistrée deviendra une case à cocher dans la fiche de cette salle.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ajouter une liste")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter à la box") { save() }
                        .disabled(tasks.isEmpty || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .fileImporter(isPresented: $selectingFile,
                          allowedContentTypes: [.pdf, .commaSeparatedText, .plainText, .image, .spreadsheet]) { result in
                importFile(result)
            }
            .alert("Import impossible", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK") { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
    }

    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            sourceFileName = url.lastPathComponent
            if title.isEmpty { title = url.deletingPathExtension().lastPathComponent }
            let imported = try ClientChecklistDocumentParser.tasks(from: url)
            tasks = imported.map { ClientSuppliedChecklistTask(title: $0) }
            if tasks.isEmpty { errorMessage = "Aucune tâche n’a été reconnue. Essaie un PDF plus lisible, une photo nette ou un CSV." }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func addManualTask() {
        let value = newTask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        tasks.append(ClientSuppliedChecklistTask(title: value))
        newTask = ""
    }

    private func save() {
        let checklist = ClientSuppliedChecklist(facilityID: facilityID,
                                                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                                sourceFileName: sourceFileName.isEmpty ? "Ajout manuel" : sourceFileName,
                                                period: period,
                                                tasks: tasks)
        onSave(checklist)
        dismiss()
    }
}

private enum ClientChecklistDocumentParser {
    static func tasks(from url: URL) throws -> [String] {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let ext = url.pathExtension.lowercased()
        let text: String
        if ext == "pdf" {
            guard let document = PDFDocument(url: url) else { throw parseError("Le PDF ne peut pas être ouvert.") }
            text = (0..<document.pageCount).compactMap { index -> String? in
                guard let page = document.page(at: index) else { return nil }
                if let pageText = page.string, !pageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return pageText }
                guard let image = page.thumbnail(of: CGSize(width: 1600, height: 2200), for: .mediaBox).cgImage else { return nil }
                return recognizeText(in: image)
            }.joined(separator: "\n")
        } else if ["txt", "csv", "tsv"].contains(ext) {
            let data = try Data(contentsOf: url)
            guard let decoded = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                throw parseError("Le fichier texte n’a pas pu être lu.")
            }
            text = decoded
        } else if ["jpg", "jpeg", "png", "heic", "tif", "tiff", "bmp"].contains(ext) {
            guard let image = UIImage(contentsOfFile: url.path)?.cgImage else { throw parseError("La photo ne peut pas être ouverte.") }
            text = recognizeText(in: image)
        } else {
            throw parseError("Ce format n’est pas lisible directement. Pour un fichier Excel, exporte-le en CSV ou en PDF, puis importe-le ici.")
        }
        let extracted = extractRows(text, csv: ["csv", "tsv"].contains(ext))
        guard !extracted.isEmpty else { throw parseError("Aucune tâche n’a été extraite. Vérifie que le document contient du texte lisible ou essaie une photo plus nette.") }
        return extracted
    }

    private static func extractRows(_ text: String, csv: Bool) -> [String] {
        let rawRows = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.allSatisfy({ "-|_=•·".contains($0) }) }
        let separatorRows = rawRows.map { row -> [String] in
            if row.contains("\t") { return row.components(separatedBy: "\t") }
            if row.contains("|") { return row.components(separatedBy: "|") }
            if row.contains(";") { return row.components(separatedBy: ";") }
            if csv && row.contains(",") { return splitCSV(row) }
            let spacedColumns = row.replacingOccurrences(of: "\\s{2,}", with: "\u{001F}", options: .regularExpression)
            if spacedColumns.contains("\u{001F}") { return spacedColumns.components(separatedBy: "\u{001F}") }
            return [row]
        }
        let headerTerms = ["tache", "action", "operation", "à faire", "prestation", "contrôle", "entretien", "élément"]
        let headerIndex = separatorRows.firstIndex { row in
            row.contains { cell in
                let normalized = cell.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                return headerTerms.contains { normalized.contains($0) }
            }
        }
        var taskColumn: Int?
        if let headerIndex {
            taskColumn = separatorRows[headerIndex].firstIndex { cell in
                let normalized = cell.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                return ["tache", "action", "operation", "à faire", "prestation", "entretien"].contains { normalized.contains($0) }
            }
        }
        var output: [String] = []
        var seen = Set<String>()
        for (index, row) in separatorRows.enumerated() {
            if index == headerIndex { continue }
            var value: String
            if row.count > 1 {
                let validColumn = taskColumn.flatMap { $0 < row.count ? $0 : nil }
                value = row[validColumn ?? row.firstIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ?? 0]
            } else { value = row.first ?? "" }
            value = value.trimmingCharacters(in: .whitespacesAndNewlines)
            value = value.replacingOccurrences(of: "^[•●▪︎*\\-–—]+\\s*", with: "", options: .regularExpression)
            value = value.replacingOccurrences(of: "^\\d+[.)]\\s*", with: "", options: .regularExpression)
            guard value.count >= 3 else { continue }
            let key = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            if seen.insert(key).inserted { output.append(value) }
        }
        return output
    }

    private static func parseError(_ message: String) -> NSError {
        NSError(domain: "GymRenov.ChecklistImport", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static func recognizeText(in image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["fr-FR", "en-US"]
        do { try VNImageRequestHandler(cgImage: image).perform([request]) }
        catch { return "" }
        return (request.results ?? []).sorted { $0.boundingBox.midY > $1.boundingBox.midY }
            .compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    private static func splitCSV(_ row: String) -> [String] {
        let characters = Array(row)
        var cells: [String] = []
        var cell = ""
        var insideQuotes = false
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character == "\"" {
                if insideQuotes, index + 1 < characters.count, characters[index + 1] == "\"" {
                    cell.append("\"")
                    index += 1
                } else { insideQuotes.toggle() }
            } else if character == "," && !insideQuotes {
                cells.append(cell)
                cell = ""
            } else { cell.append(character) }
            index += 1
        }
        cells.append(cell)
        return cells
    }
}

private struct ClientSuppliedChecklistRunView: View {
    @EnvironmentObject private var business: BusinessStore
    let checklistID: UUID
    let facilityID: UUID
    @State private var checklist: ClientSuppliedChecklist?
    @State private var shareText: String?
    @State private var showSavedAlert = false

    var body: some View {
        List {
            if let checklist {
                Section("Liste reçue") {
                    LabeledContent("Box / salle", value: business.facility(facilityID)?.name ?? "Client")
                    LabeledContent("Document d’origine", value: checklist.sourceFileName)
                    if let period = checklist.period { LabeledContent("Période", value: period.shortTitle) }
                    HStack {
                        Text("Avancement")
                        Spacer()
                        Text("\(checklist.tasks.filter(\.done).count) / \(checklist.tasks.count)")
                            .fontWeight(.bold).foregroundStyle(GymStyle.orange)
                    }
                }
                Section(checklist.title) {
                    ForEach(checklist.tasks) { task in
                        Toggle(isOn: Binding(get: { taskDone(task.id) }, set: { setTask(task.id, done: $0) })) {
                            Text(task.title).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        }.tint(GymStyle.orange)
                    }
                }
                Section("Anomalies et remarques") {
                    TextEditor(text: Binding(get: { checklist.draftNotes }, set: { newValue in
                        updateChecklist { $0.draftNotes = newValue }
                    }))
                        .frame(minHeight: 90)
                }
                Section {
                    Button {
                        saveReport()
                    } label: { Label("Enregistrer ce compte rendu", systemImage: "tray.and.arrow.down.fill") }
                        .buttonStyle(.borderedProminent).tint(GymStyle.orange)
                    Button { shareText = makeSummary(checklist) } label: {
                        Label("Partager · WhatsApp, SMS…", systemImage: "square.and.arrow.up")
                    }
                } footer: {
                    Text("Chaque liste est conservée pour cette box ou cette salle. Après l’enregistrement, les cases sont réinitialisées pour le prochain passage.")
                }
            } else { ProgressView("Chargement de la liste…") }
        }
        .navigationTitle(checklist?.title ?? "Checklist client")
        .onAppear(perform: loadChecklist)
        .sheet(isPresented: Binding(get: { shareText != nil }, set: { if !$0 { shareText = nil } })) {
            if let shareText { ActivitySheet(items: [shareText]) }
        }
        .alert("Compte rendu enregistré", isPresented: $showSavedAlert) {
            Button("OK", role: .cancel) { }
        } message: { Text("Tu le retrouveras dans l’historique de cette box ou salle.") }
    }

    private func loadChecklist() {
        checklist = FloorChecklistPersistence.loadClientLists().first { $0.id == checklistID }
    }
    private func taskDone(_ id: UUID) -> Bool {
        checklist?.tasks.first { $0.id == id }?.done ?? false
    }
    private func setTask(_ id: UUID, done: Bool) {
        updateChecklist { value in
            if let index = value.tasks.firstIndex(where: { $0.id == id }) { value.tasks[index].done = done }
        }
    }
    private func updateChecklist(_ change: (inout ClientSuppliedChecklist) -> Void) {
        guard var value = checklist else { return }
        change(&value)
        var all = FloorChecklistPersistence.loadClientLists()
        guard let index = all.firstIndex(where: { $0.id == checklistID }) else { return }
        all[index] = value
        FloorChecklistPersistence.saveClientLists(all)
        checklist = value
    }
    private func makeSummary(_ value: ClientSuppliedChecklist) -> String {
        let name = business.facility(facilityID)?.name ?? "Box ou salle"
        let lines = value.tasks.map { FloorChecklistLine(id: $0.id.uuidString, title: $0.title, done: $0.done) }
        let report = ClientSuppliedChecklistReport(facilityID: value.facilityID, facilityName: name,
                                                   checklistTitle: value.title, sourceFileName: value.sourceFileName,
                                                   date: .now, period: value.period, tasks: lines, notes: value.draftNotes)
        return report.summary
    }
    private func saveReport() {
        guard let value = checklist else { return }
        let name = business.facility(facilityID)?.name ?? "Box ou salle"
        let report = ClientSuppliedChecklistReport(facilityID: value.facilityID, facilityName: name,
                                                   checklistTitle: value.title, sourceFileName: value.sourceFileName,
                                                   date: .now, period: value.period,
                                                   tasks: value.tasks.map { FloorChecklistLine(id: $0.id.uuidString, title: $0.title, done: $0.done) },
                                                   notes: value.draftNotes)
        var reports = FloorChecklistPersistence.loadClientReports()
        reports.insert(report, at: 0)
        FloorChecklistPersistence.saveClientReports(reports)
        updateChecklist { current in
            current.tasks = current.tasks.map { ClientSuppliedChecklistTask(id: $0.id, title: $0.title, done: false) }
            current.draftNotes = ""
        }
        showSavedAlert = true
    }
}

private struct ClientSuppliedChecklistReportView: View {
    let report: ClientSuppliedChecklistReport
    @State private var sharing = false
    var body: some View {
        List {
            Section("Compte rendu") {
                LabeledContent("Client", value: report.facilityName)
                LabeledContent("Liste", value: report.checklistTitle)
                LabeledContent("Date", value: report.date.formatted(date: .long, time: .shortened))
                if let period = report.period { LabeledContent("Période", value: period.shortTitle) }
                LabeledContent("Tâches réalisées", value: "\(report.tasks.filter(\.done).count) / \(report.tasks.count)")
            }
            Section("Tâches réalisées") {
                ForEach(report.tasks.filter(\.done)) { task in Label(task.title, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
            }
            Section("Non cochées / à terminer") {
                ForEach(report.tasks.filter { !$0.done }) { task in Label(task.title, systemImage: "circle").foregroundStyle(.secondary) }
            }
            if !report.notes.isEmpty { Section("Remarques") { Text(report.notes) } }
            Section { Button { sharing = true } label: { Label("Partager · WhatsApp, SMS…", systemImage: "square.and.arrow.up") } }
        }
        .navigationTitle("Compte rendu")
        .sheet(isPresented: $sharing) { ActivitySheet(items: [report.summary]) }
    }
}
