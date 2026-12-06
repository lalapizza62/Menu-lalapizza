import SwiftUI

// MARK: - Prestation de nettoyage de vitres (onglet Vitres de la fiche client)
//
// Un seul compte Qonto émet tous les devis : les mentions légales (raison sociale, SIRET)
// restent celles du compte. Le nom de la société de vitres est donc ajouté dans l'en-tête,
// en bas du devis et, au choix, devant chaque ligne de prestation.

enum WindowsFrequency: String, Codable, CaseIterable, Identifiable {
    case once = "Ponctuel"
    case monthly = "Mensuel"
    case bimonthly = "Tous les 2 mois"
    case quarterly = "Trimestriel"
    case biannual = "Semestriel"
    var id: String { rawValue }
}

struct WindowsBilling: Codable, Equatable {
    var options: [BoxOption] = WindowsBilling.defaultOptions
    var freeLines: [FreeLine] = []
    var frequency: WindowsFrequency = .once
    var travel: Double?
    var discountPercent: Double = 0
    var note = ""
    var quoteID: String?
    var quoteNumber: String?
    var quoteURL: String?

    /// Prix de départ HT, à ajuster selon ton propre barème.
    static let defaultOptions: [BoxOption] = [
        BoxOption(id: "int", label: "Nettoyage des vitres intérieures", unit: .squareMeter, price: 2.5),
        BoxOption(id: "ext", label: "Nettoyage des vitres extérieures (accessibles du sol)", unit: .squareMeter, price: 3),
        BoxOption(id: "hauteur", label: "Vitres en hauteur (perche à eau pure)", unit: .squareMeter, price: 4),
        BoxOption(id: "baies", label: "Baies vitrées et portes vitrées", unit: .piece, price: 6),
        BoxOption(id: "vitrine", label: "Vitrine / devanture", unit: .flat, price: 25),
        BoxOption(id: "miroirs", label: "Miroirs de la salle", unit: .squareMeter, price: 3),
        BoxOption(id: "cadres", label: "Encadrements, rebords et appuis de fenêtre", unit: .flat, price: 15),
        BoxOption(id: "verriere", label: "Verrière / fenêtres de toit", unit: .piece, price: 12)
    ]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        options = try c.decodeIfPresent([BoxOption].self, forKey: .options) ?? WindowsBilling.defaultOptions
        freeLines = try c.decodeIfPresent([FreeLine].self, forKey: .freeLines) ?? []
        frequency = try c.decodeIfPresent(WindowsFrequency.self, forKey: .frequency) ?? .once
        travel = try c.decodeIfPresent(Double.self, forKey: .travel)
        discountPercent = try c.decodeIfPresent(Double.self, forKey: .discountPercent) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        quoteID = try c.decodeIfPresent(String.self, forKey: .quoteID)
        quoteNumber = try c.decodeIfPresent(String.self, forKey: .quoteNumber)
        quoteURL = try c.decodeIfPresent(String.self, forKey: .quoteURL)
        for option in WindowsBilling.defaultOptions where !options.contains(where: { $0.id == option.id }) { options.append(option) }
    }

    private enum CodingKeys: String, CodingKey {
        case options, freeLines, frequency, travel, discountPercent, note, quoteID, quoteNumber, quoteURL
    }

    /// Charge les lignes d'un devis vitres lu dans Qonto (le nom de la société en tête de ligne est retiré).
    mutating func loadFromQonto(_ detail: QontoQuoteDetail, company: String) {
        resetContent()
        options = options.map { var option = $0; option.enabled = false; return option }
        let prefix = company.trimmingCharacters(in: .whitespacesAndNewlines) + " · "
        freeLines = detail.items.map { item in
            var title = item.title
            if prefix.count > 3, title.hasPrefix(prefix) { title = String(title.dropFirst(prefix.count)) }
            return FreeLine(label: title, quantity: item.quantity, price: item.netUnitPrice,
                            detail: item.detail.isEmpty ? nil : item.detail)
        }
        if detail.discountType == "percentage", let value = detail.discountValue, value > 0 {
            discountPercent = value > 1 ? value : BillingCalculator.round2(value * 100)
        }
    }

    /// Contenu vierge, sans toucher au devis Qonto en cours.
    mutating func resetContent() {
        options = WindowsBilling.defaultOptions
        freeLines = []
        frequency = .once
        travel = nil
        discountPercent = 0
        note = ""
    }
}

enum WindowsCalculator {
    static let defaultCompany = "Fred et Vitres"

    static func compute(_ windows: WindowsBilling, company: String, prefix: Bool, vatRate: Double) -> BillingTotals {
        let name = company.trimmingCharacters(in: .whitespacesAndNewlines)
        func title(_ text: String) -> String { prefix && !name.isEmpty ? "\(name) · \(text)" : text }
        let perVisit = windows.frequency == .once ? "" : "À chaque passage (\(windows.frequency.rawValue.lowercased()))."
        var totals = BillingTotals()
        var lines: [BillingLine] = []

        for option in windows.options where option.enabled {
            guard let price = option.price else { totals.issues.append("\(option.label) : prix manquant"); continue }
            let quantity = option.unit == .flat ? 1 : option.quantity
            guard quantity > 0 || price == 0 else {
                totals.issues.append("\(option.label) : \(option.unit == .squareMeter ? "surface" : "nombre") manquant")
                continue
            }
            if price == 0 {
                lines.append(BillingLine(title: title(option.label), detail: "Inclus, sans supplément.", quantity: 1, unitHT: 0, unit: "unit", source: .windowOption(option.id)))
                continue
            }
            lines.append(BillingLine(title: title(option.unit == .squareMeter ? "\(option.label) (m²)" : option.label),
                                     detail: perVisit, quantity: quantity, unitHT: price,
                                     unit: option.unit == .squareMeter ? "square_meter" : "unit",
                                     source: .windowOption(option.id)))
        }
        for line in windows.freeLines where !line.label.trimmingCharacters(in: .whitespaces).isEmpty && line.quantity > 0 && line.price >= 0 {
            let note = line.detail?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            lines.append(BillingLine(title: title(line.label), detail: !note.isEmpty ? note : line.price == 0 ? "Inclus, sans supplément." : perVisit,
                                     quantity: line.quantity, unitHT: line.price, unit: "unit", source: .free(line.id)))
        }
        if !lines.isEmpty, let travel = windows.travel, travel > 0 {
            lines.append(BillingLine(title: title("Déplacement"), detail: "Frais de déplacement.", quantity: 1,
                                     unitHT: BillingCalculator.round2(travel), unit: "unit", source: .travel))
        }

        totals.lines = lines
        totals.subtotal = BillingCalculator.round2(lines.reduce(0) { $0 + $1.total })
        if windows.discountPercent > 0 && totals.subtotal > 0 {
            let percent = min(windows.discountPercent, 100)
            totals.discount = BillingCalculator.round2(totals.subtotal * percent / 100)
            totals.discountLabel = "Remise commerciale (−\(percent.formatted(.number.precision(.fractionLength(0...2)))) %)"
        }
        totals.ht = BillingCalculator.round2(totals.subtotal - totals.discount)
        totals.vat = BillingCalculator.round2(totals.ht * vatRate)
        totals.ttc = BillingCalculator.round2(totals.ht + totals.vat)
        return totals
    }

    static func header(_ windows: WindowsBilling, company: String) -> String {
        let name = company.trimmingCharacters(in: .whitespacesAndNewlines)
        var text = "Prestation de nettoyage de vitres" + (name.isEmpty ? "." : " réalisée par \(name).")
        if windows.frequency != .once { text += " Passage \(windows.frequency.rawValue.lowercased()), montants indiqués par passage." }
        let note = windows.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { text += " " + note }
        return text
    }

    static func footer(company: String, mention: String) -> String {
        [company, mention].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func terms(_ windows: WindowsBilling, vatRate: Double) -> String {
        var text = "Surfaces mesurées ou estimées lors de la visite ; une surface différente sur place est rechiffrée avant intervention. Accès aux vitres à prévoir par le client. Devis valable 30 jours."
        if windows.frequency != .once { text += " Facturation à chaque passage." }
        if vatRate == 0 { text += " TVA non applicable, art. 293 B du CGI." }
        return text
    }
}

// MARK: - Écran Vitres

struct WindowsBillingView: View {
    @EnvironmentObject private var business: BusinessStore
    @AppStorage("billing.vatRate") private var vatRate = 0.2
    @AppStorage("windows.companyName") private var company = WindowsCalculator.defaultCompany
    @AppStorage("windows.prefixLines") private var prefixLines = true
    @AppStorage("windows.footerMention") private var footerMention = ""
    let facilityID: UUID
    @ObservedObject var model: BillingModel
    @State private var busy = false
    @State private var message: String?
    @State private var messageIsError = false
    @State private var searching = false
    @State private var creatingClient = false
    @State private var confirmDeleteQuote = false
    @State private var confirmNewQuote = false
    @State private var invoiceToDelete: InvoiceRef?
    @State private var quoteToOpen: QontoQuoteSummary?
    @State private var serviceDate = Date()
    @State private var sendTo = ""

    private var windows: WindowsBilling {
        get { model.billing.windows }
        nonmutating set { model.billing.windows = newValue }
    }
    private var facility: Facility? { business.facility(facilityID) }
    private var totals: BillingTotals { WindowsCalculator.compute(windows, company: company, prefix: prefixLines, vatRate: vatRate) }
    private var invoices: [InvoiceRef] { model.billing.invoices.filter { $0.source == "vitres" } }
    private var pastQuotes: [QuoteRef] { model.billing.pastQuotes.filter { $0.source == "vitres" } }

    var body: some View {
        Form {
            companySection
            frequencySection
            optionsSection
            customSection
            travelSection
            summarySection
            qontoSection
            invoiceSection
            pastQuotesSection
        }
        .onAppear { if sendTo.isEmpty { sendTo = facility?.email ?? "" } }
        .sheet(isPresented: $searching) {
            QontoClientSearchSheet(initialName: facility?.name ?? "") { client in
                model.billing.qontoClientID = client.id
                model.billing.qontoClientName = client.name
                if sendTo.isEmpty { sendTo = client.email }
                show("Client lié à Qonto.")
            }
        }
        .sheet(isPresented: $creatingClient) {
            QontoClientCreateSheet(facility: facility) { id, name in
                model.billing.qontoClientID = id
                model.billing.qontoClientName = name
                show("Client enregistré dans Qonto.")
            }
        }
        .confirmationDialog("Supprimer définitivement ce devis vitres dans Qonto ?", isPresented: $confirmDeleteQuote, titleVisibility: .visible) {
            Button("Supprimer le devis", role: .destructive) { Task { await deleteQuote() } }
        }
        .confirmationDialog("Nouveau devis vitres", isPresented: $confirmNewQuote, titleVisibility: .visible) {
            Button("Nouveau devis vierge") { startNewQuote(blank: true) }
            Button("Nouveau devis en partant de celui-ci") { startNewQuote(blank: false) }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(windows.quoteID == nil ? "Le contenu actuel sera remplacé." : "Le devis \(windows.quoteNumber ?? "") reste dans Qonto et dans « Devis vitres précédents ».")
        }
        .confirmationDialog("Supprimer ce brouillon de facture dans Qonto ?", isPresented: Binding(get: { invoiceToDelete != nil }, set: { if !$0 { invoiceToDelete = nil } }), titleVisibility: .visible) {
            Button("Supprimer le brouillon", role: .destructive) { if let invoice = invoiceToDelete { Task { await deleteInvoice(invoice) } } }
        }
        .confirmationDialog("Ouvrir ce devis vitres pour le modifier ?", isPresented: Binding(get: { quoteToOpen != nil }, set: { if !$0 { quoteToOpen = nil } }), titleVisibility: .visible, presenting: quoteToOpen) { quote in
            Button("Ouvrir le devis \(quote.number)") { Task { await open(quote) } }
            Button("Annuler", role: .cancel) {}
        } message: { quote in
            Text(quote.isEditable
                 ? "Ses lignes remplacent le contenu actuel de l’onglet. Après tes changements, « Mettre à jour le devis » corrige ce même devis dans Qonto."
                 : "Ce devis est \(quote.statusLabel.lowercased()) dans Qonto : Qonto interdit de le modifier. Son contenu est chargé pour créer un nouveau devis corrigé.")
        }
    }

    // MARK: Sections

    private var companySection: some View {
        Section {
            TextField("Nom de la société (ex. : Fred et Vitres)", text: $company)
            Toggle("Nom de la société devant chaque ligne", isOn: $prefixLines)
            TextField("Mention en bas du devis (facultatif : SIRET, téléphone…)", text: $footerMention, axis: .vertical)
            if !totals.lines.isEmpty, let first = totals.lines.first {
                Text("Exemple de ligne : « \(first.title) »").font(.caption).foregroundStyle(.secondary)
            }
        } header: { Text("Société qui réalise les vitres") } footer: {
            Text("Le devis part de ton compte Qonto : la raison sociale et le SIRET imprimés sont ceux du compte. Le nom saisi ici apparaît dans l’en-tête (« Prestation réalisée par… »), en bas du devis et devant chaque ligne.")
        }
    }

    private var frequencySection: some View {
        Section {
            Picker("Fréquence", selection: $model.billing.windows.frequency) {
                ForEach(WindowsFrequency.allCases) { Text($0.rawValue).tag($0) }
            }
            TextField("Précisions pour le client (accès, horaires, nacelle…)", text: $model.billing.windows.note, axis: .vertical)
        } header: { Text("Passage") }
    }

    private var optionsSection: some View {
        Section {
            ForEach($model.billing.windows.options) { $option in
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(option.label, isOn: $option.enabled).font(.subheadline)
                    if option.enabled {
                        HStack {
                            if option.unit != .flat {
                                TextField(option.unit == .squareMeter ? "m²" : "nombre", value: $option.quantity, format: .number)
                                    .keyboardType(.decimalPad).frame(width: 70)
                                Text(option.unit == .squareMeter ? "m² ×" : "×").foregroundStyle(.secondary)
                            } else {
                                Text("Forfait").foregroundStyle(.secondary)
                            }
                            TextField("à définir", text: optionalAmount($option.price)).keyboardType(.decimalPad).frame(width: 80)
                            Text("€ HT").foregroundStyle(.secondary)
                            Spacer()
                            Text(optionStatus(option)).font(.caption.bold())
                        }
                        .font(.subheadline)
                    }
                }
            }
        } header: { Text("Prestations vitres") } footer: {
            Text("Prix de départ indicatifs, à adapter à ton barème. 0 € = « inclus ».")
        }
    }

    private var customSection: some View {
        Section {
            ForEach($model.billing.windows.freeLines) { $line in
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Désignation (ex. : vitres des vestiaires)", text: $line.label)
                    TextField("Détail sous la ligne (facultatif)", text: Binding(
                        get: { line.detail ?? "" },
                        set: { line.detail = $0.isEmpty ? nil : $0 }), axis: .vertical)
                        .font(.caption)
                    HStack {
                        TextField("Qté", value: $line.quantity, format: .number).keyboardType(.decimalPad).frame(width: 60)
                        Text("×").foregroundStyle(.secondary)
                        TextField("PU HT", value: $line.price, format: .number).keyboardType(.decimalPad).frame(width: 80)
                        Text("€ HT").foregroundStyle(.secondary)
                        Spacer()
                        Text(line.price == 0 ? "inclus" : (line.quantity * line.price).formatted(.currency(code: "EUR")))
                            .font(.caption.bold())
                        Button(role: .destructive) {
                            let id = line.id
                            windows.freeLines.removeAll { $0.id == id }
                        } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Retirer cette ligne")
                    }
                }
            }
            .onDelete { windows.freeLines.remove(atOffsets: $0) }
            Button { windows.freeLines.append(FreeLine()) } label: { Label("Ajouter une ligne", systemImage: "plus.circle") }
        } header: { Text("Lignes personnalisées") }
    }

    private var travelSection: some View {
        Section {
            HStack {
                Text("Déplacement HT")
                Spacer()
                TextField("0", text: optionalAmount($model.billing.windows.travel)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                Text("€")
            }
            HStack {
                Text("Remise")
                Spacer()
                TextField("0", value: $model.billing.windows.discountPercent, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                Text("%")
            }
        } header: { Text("Déplacement et remise") }
    }

    private var summarySection: some View {
        Section {
            if totals.isEmpty {
                Text("Coche une prestation ou ajoute une ligne.").foregroundStyle(.secondary)
            }
            ForEach(totals.lines) { line in
                HStack(alignment: .top) {
                    Text(line.quantity == 1 ? line.title : "\(line.quantity.formatted(.number.precision(.fractionLength(0...2)))) × \(line.title)")
                        .font(.subheadline)
                    Spacer()
                    Text(line.isIncluded ? "inclus" : line.total.formatted(.currency(code: "EUR")))
                        .font(.subheadline.monospacedDigit())
                    Button(role: .destructive) { remove(line.source) } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Retirer cette ligne du devis")
                }
                .swipeActions { Button("Retirer", role: .destructive) { remove(line.source) } }
            }
            ForEach(totals.issues, id: \.self) { issue in
                Label("À compléter, non compté : \(issue)", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            }
            if totals.discount > 0 {
                HStack { Text(totals.discountLabel); Spacer(); Text("−" + totals.discount.formatted(.currency(code: "EUR"))) }
                    .foregroundStyle(GymStyle.orange)
            }
            if !totals.isEmpty {
                HStack { Text("Total HT").bold(); Spacer(); Text(totals.ht.formatted(.currency(code: "EUR"))).bold() }
                HStack { Text(vatRate == 0 ? "TVA non applicable" : "TVA \(Int(vatRate * 100)) %"); Spacer(); Text(totals.vat.formatted(.currency(code: "EUR"))) }
                HStack { Text("Total TTC").bold(); Spacer(); Text(totals.ttc.formatted(.currency(code: "EUR"))).bold().foregroundStyle(GymStyle.orange) }
            }
        } header: { Text("Récapitulatif vitres") } footer: {
            Text("Corbeille = retirer la ligne. Si le devis est déjà dans Qonto, appuie ensuite sur « Mettre à jour le devis ».")
        }
    }

    private var qontoSection: some View {
        Section {
            if !QontoKeychain.isConfigured {
                NavigationLink { QontoSettingsView() } label: { Label("Configurer la connexion Qonto", systemImage: "key") }
            }
            if let name = model.billing.qontoClientName, model.billing.qontoClientID != nil {
                LabeledContent("Client Qonto", value: name)
            } else {
                Button { searching = true } label: { Label("Chercher ce client dans Qonto", systemImage: "magnifyingglass") }
                Button { creatingClient = true } label: { Label("Créer ce client dans Qonto", systemImage: "person.badge.plus") }
            }
            if let number = windows.quoteNumber, windows.quoteID != nil {
                LabeledContent("Devis vitres", value: number)
                if let text = windows.quoteURL, let url = URL(string: text) {
                    Link(destination: url) { Label("Voir le devis", systemImage: "doc.text.magnifyingglass") }
                }
                Button { Task { await updateQuote() } } label: { Label("Mettre à jour le devis \(number) dans Qonto", systemImage: "arrow.triangle.2.circlepath") }
                TextField("E-mail du client", text: $sendTo).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                Button { Task { await sendQuote() } } label: { Label("Envoyer sans signature (par Qonto)", systemImage: "paperplane") }
                    .disabled(!sendTo.contains("@"))
                QontoSignatureButton(number: number) {
                    addRecord("envoi", "Devis vitres \(number) ouvert dans Qonto pour signature électronique")
                }
                Button { confirmNewQuote = true } label: { Label("Nouveau devis vitres", systemImage: "doc.badge.plus") }
                Button("Supprimer le devis dans Qonto", role: .destructive) { confirmDeleteQuote = true }
            } else {
                Button { Task { await createQuote() } } label: { Label("Créer le devis vitres dans Qonto", systemImage: "doc.badge.plus") }
                    .disabled(model.billing.qontoClientID == nil)
                Button { confirmNewQuote = true } label: { Label("Repartir d’un devis vierge", systemImage: "eraser") }
            }
            if busy { ProgressView() }
            if let message { Text(message).font(.subheadline).foregroundStyle(messageIsError ? Color.red : Color.green) }
        } header: { Text("Devis vitres Qonto") } footer: {
            Text("Ce devis est indépendant du devis d’entretien du matériel : les deux peuvent exister en même temps pour le même client.")
        }
        .disabled(busy)
    }

    private var invoiceSection: some View {
        Section {
            DatePicker("Date du passage", selection: $serviceDate, displayedComponents: .date)
            Button { Task { await createInvoice() } } label: { Label("Créer la facture vitres (brouillon)", systemImage: "eurosign.square") }
            ForEach(Array(invoices.reversed())) { invoice in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Facture vitres \(invoice.number)").font(.subheadline)
                        Text("Créée le \(invoice.date.formatted(date: .abbreviated, time: .omitted))" + (invoice.amountTTC.map { " · " + $0.formatted(.currency(code: "EUR")) + " TTC" } ?? ""))
                            .font(.caption).foregroundStyle(.secondary)
                        if let text = invoice.url, let url = URL(string: text) { Link("Voir", destination: url).font(.caption) }
                    }
                    Spacer()
                    Text(invoice.stateLabel).font(.caption.bold()).foregroundStyle(invoice.stateColor)
                    if invoice.status == nil || invoice.status == "draft" {
                        Button(role: .destructive) { invoiceToDelete = invoice } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                    }
                }
            }
        } header: { Text("Facture vitres") } footer: {
            Text("La facture arrive en brouillon dans Qonto : vérifie-la puis valide-la dans Qonto.")
        }
        .disabled(busy || model.billing.qontoClientID == nil)
    }

    private var pastQuotesSection: some View {
        QontoQuotesSection(title: "Tous les devis vitres de ce client",
                           clientID: model.billing.qontoClientID,
                           currentID: windows.quoteID,
                           localQuotes: pastQuotes,
                           windowsIDs: Set(pastQuotes.map(\.id) + [windows.quoteID].compactMap { $0 }),
                           showWindows: true,
                           onOpen: { quote in quoteToOpen = quote },
                           onDeleted: { id in
                               model.billing.pastQuotes.removeAll { $0.id == id }
                               if windows.quoteID == id { windows.quoteID = nil; windows.quoteNumber = nil; windows.quoteURL = nil }
                           })
    }

    // MARK: Aides

    private func optionalAmount(_ binding: Binding<Double?>) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue.map { BillingCalculator.decimal($0) } ?? "" },
            set: { text in
                let cleaned = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
                binding.wrappedValue = cleaned.isEmpty ? nil : Double(cleaned)
            })
    }

    private func optionStatus(_ option: BoxOption) -> String {
        guard let price = option.price else { return "prix ?" }
        if price == 0 { return "inclus" }
        let quantity = option.unit == .flat ? 1 : option.quantity
        return quantity > 0 ? (quantity * price).formatted(.currency(code: "EUR")) : (option.unit == .squareMeter ? "m² ?" : "nombre ?")
    }

    private func show(_ text: String, error: Bool = false) { message = text; messageIsError = error }

    private func remove(_ source: LineSource) {
        var updated = windows
        switch source {
        case .windowOption(let id):
            if let index = updated.options.firstIndex(where: { $0.id == id }) { updated.options[index].enabled = false }
        case .free(let id): updated.freeLines.removeAll { $0.id == id }
        case .travel: updated.travel = nil
        default: return
        }
        windows = updated
    }

    private func addRecord(_ kind: String, _ title: String, amount: Double? = nil, lines: [BillingLine] = []) {
        let summary = lines.map { line in
            "\(line.quantity.formatted(.number.precision(.fractionLength(0...2)))) × \(line.title) : " + (line.isIncluded ? "inclus" : line.total.formatted(.currency(code: "EUR")) + " HT")
        }
        model.billing.records.append(BillingRecord(kind: kind, title: title, amountHT: amount, lines: summary))
        if model.billing.records.count > 300 { model.billing.records.removeFirst(model.billing.records.count - 300) }
    }

    private func ready() -> BillingTotals? {
        let current = totals
        guard model.billing.qontoClientID != nil else { show("Lie d’abord ce client à Qonto.", error: true); return nil }
        guard !current.isEmpty else { show("Le devis vitres est vide.", error: true); return nil }
        guard current.issues.isEmpty else { show("À compléter : " + current.issues.joined(separator: ", "), error: true); return nil }
        return current
    }

    private func discountPayload(_ current: BillingTotals) -> [String: Any]? {
        guard current.discount > 0 else { return nil }
        return ["type": "percentage", "value": String(format: "%.4f", min(windows.discountPercent, 100) / 100)]
    }

    private func quoteBody(_ current: BillingTotals) -> [String: Any] {
        let today = Date()
        let expiry = Calendar.current.date(byAdding: .day, value: 30, to: today) ?? today
        var body: [String: Any] = [
            "client_id": model.billing.qontoClientID ?? "",
            "currency": "EUR",
            "issue_date": BillingCalculator.isoDay(today),
            "expiry_date": BillingCalculator.isoDay(expiry),
            "header": WindowsCalculator.header(windows, company: company),
            "footer": WindowsCalculator.footer(company: company, mention: footerMention),
            "terms_and_conditions": WindowsCalculator.terms(windows, vatRate: vatRate),
            "items": BillingCalculator.qontoItems(current.lines, vatRate: vatRate)
        ]
        if let discount = discountPayload(current) { body["discount"] = discount }
        return body
    }

    private func startNewQuote(blank: Bool) {
        var billing = model.billing
        archiveCurrent(into: &billing)
        if blank { billing.windows.resetContent() }
        model.billing = billing
        show("Nouveau devis vitres prêt : complète les lignes puis crée-le dans Qonto.")
    }

    // MARK: Actions Qonto

    private func createQuote() async {
        guard let current = ready() else { return }
        busy = true; defer { busy = false }
        do {
            let quote = try await QontoAPI.createQuote(quoteBody(current))
            windows.quoteID = quote.id; windows.quoteNumber = quote.number; windows.quoteURL = quote.url
            addRecord("devis", "Devis vitres \(quote.number) créé dans Qonto", amount: current.ht, lines: current.lines)
            show("Devis vitres \(quote.number) créé dans Qonto.")
        } catch { show(error.localizedDescription, error: true) }
    }

    private func updateQuote() async {
        guard let id = windows.quoteID, let current = ready() else { return }
        busy = true; defer { busy = false }
        do {
            var body = quoteBody(current)
            body.removeValue(forKey: "client_id"); body.removeValue(forKey: "issue_date"); body.removeValue(forKey: "expiry_date")
            let quote = try await QontoAPI.updateQuote(id: id, body)
            if !quote.url.isEmpty { windows.quoteURL = quote.url }
            addRecord("devis", "Devis vitres \(windows.quoteNumber ?? "") mis à jour", amount: current.ht, lines: current.lines)
            show("Devis vitres mis à jour.")
        } catch { show(BillingCalculator.quoteUpdateHint(error), error: true) }
    }

    private func sendQuote() async {
        guard let id = windows.quoteID else { return }
        let email = sendTo.trimmingCharacters(in: .whitespaces)
        let name = company.trimmingCharacters(in: .whitespacesAndNewlines)
        busy = true; defer { busy = false }
        do {
            try await QontoAPI.sendQuote(id: id, to: email, title: "Devis nettoyage de vitres \(windows.quoteNumber ?? "")",
                                         message: "Bonjour,\n\nVeuillez trouver ci-joint notre devis pour le nettoyage de vos vitres.\n\nBien cordialement,\n\(name.isEmpty ? "GymRénov" : name)")
            addRecord("envoi", "Devis vitres \(windows.quoteNumber ?? "") envoyé à \(email)")
            show("Devis envoyé à \(email).")
        } catch { show(error.localizedDescription, error: true) }
    }

    private func deleteQuote() async {
        guard let id = windows.quoteID else { return }
        let number = windows.quoteNumber ?? ""
        busy = true; defer { busy = false }
        do {
            try await QontoAPI.deleteQuote(id: id)
            show("Devis vitres \(number) supprimé de Qonto.")
        } catch {
            let text = error.localizedDescription
            guard text.contains("introuvable") else { show(text, error: true); return }
            show("Le devis \(number) n’existait plus dans Qonto. L’appli l’a oublié.")
        }
        windows.quoteID = nil; windows.quoteNumber = nil; windows.quoteURL = nil
        addRecord("devis", "Devis vitres \(number) supprimé de Qonto")
    }

    /// Rouvre un devis vitres : contenu mémorisé dans l'appli si disponible, sinon lignes relues dans Qonto.
    private func open(_ quote: QontoQuoteSummary) async {
        if quote.id == windows.quoteID { show("C’est déjà le devis en cours : modifie les lignes ci-dessus."); return }
        var billing = model.billing
        var content: WindowsBilling
        if let saved = billing.pastQuotes.first(where: { $0.id == quote.id })?.content?.windows {
            content = saved
        } else {
            busy = true
            defer { busy = false }
            do {
                let detail = try await QontoAPI.quoteDetail(id: quote.id)
                content = billing.windows
                content.loadFromQonto(detail, company: company)
            } catch {
                show("Lecture du devis impossible : \(error.localizedDescription)", error: true)
                return
            }
        }
        archiveCurrent(into: &billing)
        billing.pastQuotes.removeAll { $0.id == quote.id }
        content.quoteID = quote.isEditable ? quote.id : nil
        content.quoteNumber = quote.isEditable ? quote.number : nil
        content.quoteURL = quote.isEditable && !quote.url.isEmpty ? quote.url : nil
        billing.windows = content
        model.billing = billing
        show(quote.isEditable
             ? "Devis \(quote.number) ouvert : modifie-le puis « Mettre à jour le devis »."
             : "Devis \(quote.number) \(quote.statusLabel.lowercased()) : contenu chargé, corrige-le puis crée un nouveau devis.")
    }

    /// Range le devis vitres en cours (avec son contenu) dans la liste des devis.
    private func archiveCurrent(into billing: inout ClientBilling) {
        guard let id = billing.windows.quoteID else { return }
        var snapshot = ClientBilling(facilityID: billing.facilityID)
        snapshot.windows = billing.windows
        billing.pastQuotes.removeAll { $0.id == id }
        billing.pastQuotes.append(QuoteRef(id: id, number: billing.windows.quoteNumber ?? "", url: billing.windows.quoteURL,
                                           title: "Devis vitres", amountHT: totals.ht, source: "vitres", content: snapshot))
        billing.windows.quoteID = nil; billing.windows.quoteNumber = nil; billing.windows.quoteURL = nil
    }

    private func createInvoice() async {
        guard let current = ready() else { return }
        busy = true; defer { busy = false }
        do {
            let iban = try await QontoAPI.mainIBAN()
            let today = Date()
            let due = Calendar.current.date(byAdding: .day, value: 30, to: today) ?? today
            let day = BillingCalculator.isoDay(serviceDate)
            let name = company.trimmingCharacters(in: .whitespacesAndNewlines)
            var body: [String: Any] = [
                "client_id": model.billing.qontoClientID ?? "",
                "currency": "EUR",
                "issue_date": BillingCalculator.isoDay(today),
                "due_date": BillingCalculator.isoDay(due),
                "performance_start_date": day,
                "performance_end_date": day,
                "status": "draft",
                "payment_methods": ["iban": iban],
                "items": BillingCalculator.qontoItems(current.lines, vatRate: vatRate),
                "header": "Nettoyage de vitres du \(serviceDate.formatted(date: .long, time: .omitted))" + (name.isEmpty ? "." : ", réalisé par \(name)."),
                "footer": WindowsCalculator.footer(company: company, mention: footerMention),
                "terms_and_conditions": "Règlement par virement à 30 jours." + (vatRate == 0 ? " TVA non applicable, art. 293 B du CGI." : "")
            ]
            if let quoteID = windows.quoteID { body["quote_id"] = quoteID }
            if let discount = discountPayload(current) { body["discount"] = discount }
            let invoice = try await QontoAPI.createInvoice(body)
            model.billing.invoices.append(InvoiceRef(id: invoice.id, number: invoice.number, month: nil, url: invoice.url.isEmpty ? nil : invoice.url,
                                                     status: "draft", dueDate: due, amountHT: current.ht, amountTTC: current.ttc, source: "vitres"))
            addRecord("facture", "Facture vitres créée en brouillon", amount: current.ht, lines: current.lines)
            show("Facture vitres créée en brouillon dans Qonto.")
        } catch { show(error.localizedDescription, error: true) }
    }

    private func deleteInvoice(_ invoice: InvoiceRef) async {
        busy = true; defer { busy = false; invoiceToDelete = nil }
        do {
            try await QontoAPI.deleteInvoice(id: invoice.id)
            model.billing.invoices.removeAll { $0.id == invoice.id }
            show("Brouillon de facture supprimé.")
        } catch {
            show("Qonto refuse : une facture validée s’annule avec un avoir dans Qonto. \(error.localizedDescription)", error: true)
        }
    }
}
