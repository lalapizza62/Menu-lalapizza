import SwiftUI
import PDFKit

struct QuoteLine: Identifiable {
    var id = UUID()
    var equipment: String
    var service: String
    var unit: String
    var quantity: Double = 1
    var laborHT: Double
    var partsHT: Double
    var totalHT: Double { quantity * (laborHT + partsHT) }
    init(item: TariffItem) {
        equipment = item.equipment
        service = item.service
        unit = item.unit
        laborHT = item.laborHT
        partsHT = item.partsHT
    }
}

struct QuoteComposerView: View {
    @EnvironmentObject private var business: BusinessStore
    @AppStorage("business.brandName") private var brand = "GymRénov"
    @AppStorage("card.name") private var sellerName = "Frédéric Nutin"
    @AppStorage("card.phone") private var sellerPhone = "06 77 46 72 21"
    @AppStorage("card.email") private var sellerEmail = "gymrenov@gmail.com"
    @AppStorage("quote.sellerAddress") private var sellerAddress = ""
    @AppStorage("quote.siret") private var siret = ""
    @State private var clientID: UUID?
    @State private var lines: [QuoteLine] = []
    @State private var choosing = false
    @State private var vatRate = 20.0
    @State private var validDays = 30
    @State private var notes = ""
    @State private var reference = "GR-\(Date.now.formatted(.dateTime.year().month().day().hour().minute()).filter(\.isNumber))"
    @State private var preview: QuotePDF?
    @State private var exportError: String?

    init(initialClientID: UUID? = nil, initialTariff: TariffItem? = nil) {
        _clientID = State(initialValue: initialClientID)
        _lines = State(initialValue: initialTariff.map { [QuoteLine(item: $0)] } ?? [])
    }

    private var client: Facility? { clientID.flatMap { business.facility($0) } }
    private var totalHT: Double { lines.reduce(0) { $0 + $1.totalHT } }
    private var vat: Double { totalHT * vatRate / 100 }
    private var isReady: Bool {
        guard let client else { return false }
        return !client.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !sellerAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        siret.filter(\.isNumber).count == 14 &&
        !lines.isEmpty && lines.allSatisfy {
            $0.quantity > 0 && $0.laborHT >= 0 && $0.partsHT >= 0 && $0.totalHT > 0 &&
            (!$0.service.localizedCaseInsensitiveContains("remplacer") || $0.partsHT > 0)
        } &&
        (0...100).contains(vatRate) && validDays > 0 && !reference.isEmpty
    }
    var body: some View {
        Form {
            Section("Client") {
                Picker("Choisir une fiche client", selection: $clientID) {
                    Text("Choisir un client").tag(UUID?.none)
                    ForEach(business.facilities.sorted { $0.name < $1.name }) { facility in
                        Text(facility.name).tag(Optional(facility.id))
                    }
                }
                if let client {
                    Text(client.address.isEmpty ? "Renseigne l’adresse dans sa fiche client." : client.address)
                        .font(.caption).foregroundStyle(client.address.isEmpty ? Color.orange : Color.secondary)
                }
                if business.facilities.isEmpty { Text("Crée d’abord la fiche du client dans Clients.").font(.caption) }
            }
            Section("Tarifs à envoyer · euros HT") {
                ForEach($lines) { $line in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(line.equipment).font(.headline)
                        TextField("Description de la prestation", text: $line.service)
                        HStack {
                            TextField("Quantité", value: $line.quantity, format: .number).keyboardType(.decimalPad)
                            Text(line.unit).font(.caption).foregroundStyle(.secondary)
                        }
                        HStack {
                            TextField("Main-d’œuvre € HT", value: $line.laborHT, format: .number).keyboardType(.decimalPad)
                            TextField("Pièce € HT", value: $line.partsHT, format: .number).keyboardType(.decimalPad)
                        }
                        Text("Total : \(line.totalHT, format: .currency(code: "EUR")) HT")
                            .font(.subheadline.bold()).foregroundStyle(GymStyle.orange)
                        Button(role: .destructive) {
                            let id = line.id
                            lines.removeAll { $0.id == id }
                        } label: { Label("Retirer cette ligne", systemImage: "trash") }
                            .font(.caption)
                            .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 5)
                }
                .onDelete { lines.remove(atOffsets: $0) }
                Button { choosing = true } label: { Label("Ajouter une prestation ou une pièce", systemImage: "plus.circle") }
                Text("Les prix sont modifiables ici pour ce client. Ta grille générale ne change pas.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Total pour le client") {
                TextField("TVA applicable (%)", value: $vatRate, format: .number).keyboardType(.decimalPad)
                LabeledContent("Total HT", value: totalHT.formatted(.currency(code: "EUR")))
                LabeledContent("TVA (\(vatRate.formatted()) %)", value: vat.formatted(.currency(code: "EUR")))
                LabeledContent("Total TTC", value: (totalHT + vat).formatted(.currency(code: "EUR")))
                    .font(.headline)
            }
            Section("En-tête et conditions") {
                TextField("Référence de la proposition", text: $reference)
                TextField("Adresse complète de GymRenov", text: $sellerAddress, axis: .vertical)
                TextField("SIRET", text: $siret).keyboardType(.numberPad)
                Stepper("Validité : \(validDays) jours", value: $validDays, in: 1...180)
                TextField("Conditions et précisions pour le client", text: $notes, axis: .vertical)
                    .onChange(of: notes) { _, value in if value.count > 500 { notes = String(value.prefix(500)) } }
                Text("La TVA est préremplie à 20 % : vérifie le taux qui s’applique avant l’envoi.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Button { makePDF() } label: { Label("Voir le PDF et l’envoyer au client", systemImage: "doc.richtext") }
                    .disabled(!isReady)
                if !isReady {
                    Text("Pour préparer le PDF : choisis un client avec adresse, renseigne ton adresse et ton SIRET à 14 chiffres, puis ajoute des lignes chiffrées. Une pièce à remplacer doit avoir un prix renseigné.")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
        }
        .navigationTitle("Proposition client")
        .sheet(isPresented: $choosing) { QuoteTariffPicker { lines.append(QuoteLine(item: $0)) } }
        .sheet(item: $preview) { PDFQuotePreview(file: $0) }
        .alert("PDF indisponible", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("OK") { exportError = nil }
        } message: { Text(exportError ?? "") }
    }
    private func makePDF() {
        guard isReady, let client else { return }
        do {
            let data = QuotePDFRenderer.render(brand: brand, seller: sellerName, address: sellerAddress,
                                               siret: siret, phone: sellerPhone, email: sellerEmail,
                                               client: client, reference: reference, lines: lines,
                                               vatRate: vatRate, validDays: validDays, notes: notes)
            let name = reference.map { $0.isLetter || $0.isNumber || $0 == "-" ? $0 : "-" }
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("GymRenov-\(String(name)).pdf")
            try data.write(to: file, options: .atomic)
            preview = QuotePDF(url: file)
        } catch { exportError = error.localizedDescription }
    }
}

private struct QuoteTariffPicker: View {
    @Environment(\.dismiss) private var dismiss
    let onPick: (TariffItem) -> Void
    @State private var query = ""
    private var items: [TariffItem] {
        let all = TariffCatalog.load()
        return query.isEmpty ? Array(all.prefix(35)) : all.filter {
            "\($0.group) \($0.equipment) \($0.service)".localizedStandardContains(query)
        }
    }
    var body: some View {
        NavigationStack {
            List(items) { item in
                Button {
                    onPick(item)
                    dismiss()
                } label: {
                    VStack(alignment: .leading) {
                        Text(item.equipment).font(.headline)
                        Text(item.service).font(.subheadline)
                        Text(item.laborHT + item.partsHT == 0
                             ? "Sur devis · prix à renseigner"
                             : "\(item.laborHT + item.partsHT, format: .currency(code: "EUR")) HT / \(item.unit)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $query, prompt: "Machine, barre, pièce ou prestation")
            .navigationTitle("Choisir un tarif")
            .toolbar { Button("Fermer") { dismiss() } }
        }
    }
}

private struct QuotePDF: Identifiable {
    let id = UUID()
    let url: URL
}

private struct PDFQuotePreview: View {
    let file: QuotePDF
    @State private var share = false
    var body: some View {
        NavigationStack {
            PDFDocumentView(url: file.url)
                .navigationTitle("À vérifier avant envoi")
                .toolbar { Button { share = true } label: { Label("Partager", systemImage: "square.and.arrow.up") } }
                .sheet(isPresented: $share) { ActivitySheet(items: [file.url]) }
        }
    }
}

private struct PDFDocumentView: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        return view
    }
    func updateUIView(_ view: PDFView, context: Context) { view.document = PDFDocument(url: url) }
}

private enum QuotePDFRenderer {
    static func render(brand: String, seller: String, address: String, siret: String,
                       phone: String, email: String, client: Facility, reference: String,
                       lines: [QuoteLine], vatRate: Double, validDays: Int, notes: String) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let euro: (Double) -> String = { $0.formatted(.currency(code: "EUR").locale(Locale(identifier: "fr_FR"))) }
        return renderer.pdfData { context in
            var y: CGFloat = 0
            func draw(_ string: String, at x: CGFloat, width: CGFloat, font: UIFont = .systemFont(ofSize: 10), color: UIColor = .black) -> CGFloat {
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineBreakMode = .byWordWrapping
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
                let bound = (string as NSString).boundingRect(with: CGSize(width: width, height: 1000),
                     options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
                (string as NSString).draw(in: CGRect(x: x, y: y, width: width, height: ceil(bound.height) + 2), withAttributes: attrs)
                return max(14, ceil(bound.height) + 4)
            }
            func heading(_ first: Bool = false) {
                context.beginPage()
                y = 40
                y += draw(brand, at: 42, width: 500, font: .boldSystemFont(ofSize: 23), color: .systemOrange)
                y += draw("PROPOSITION DE PRIX · \(reference)", at: 42, width: 500, font: .boldSystemFont(ofSize: 14)) + 8
                if first {
                    y += draw("Établie le \(Date.now.formatted(date: .numeric, time: .omitted)) · valable \(validDays) jours", at: 42, width: 500)
                    y += draw("\(seller) · \(address)\nSIRET \(siret) · \(phone) · \(email)", at: 42, width: 500) + 12
                    y += draw("CLIENT : \(client.name)\n\(client.address)\n\(client.contact) \(client.email)", at: 42, width: 500, font: .systemFont(ofSize: 11)) + 12
                    y += draw("DÉTAIL DES PRESTATIONS · montants en euros", at: 42, width: 500, font: .boldSystemFont(ofSize: 12)) + 10
                }
            }
            heading(true)
            for line in lines {
                if y > 695 { heading() }
                let label = "\(line.equipment) · \(line.service)"
                let nameHeight = draw(label, at: 42, width: 490, font: .boldSystemFont(ofSize: 10))
                y += nameHeight
                y += draw("\(line.quantity.formatted()) \(line.unit) × (main-d’œuvre \(euro(line.laborHT)) + pièces \(euro(line.partsHT))) = \(euro(line.totalHT)) HT", at: 53, width: 480) + 8
            }
            if y > 650 { heading() }
            let ht = lines.reduce(0) { $0 + $1.totalHT }
            y += 10
            y += draw("TOTAL HT : \(euro(ht))", at: 42, width: 500, font: .boldSystemFont(ofSize: 12))
            y += draw("TVA (\(vatRate.formatted()) %) : \(euro(ht * vatRate / 100))", at: 42, width: 500)
            y += draw("TOTAL TTC : \(euro(ht * (1 + vatRate / 100)))", at: 42, width: 500, font: .boldSystemFont(ofSize: 16), color: .systemOrange) + 12
            if !notes.isEmpty {
                if y > 710 { heading() }
                y += draw("Précisions : \(notes)", at: 42, width: 500)
            }
            if y > 740 { heading() }
            y += draw("Proposition gratuite · à confirmer avant intervention. Pièces uniquement si elles figurent ci-dessus.",
                      at: 42, width: 500, font: .systemFont(ofSize: 9), color: .darkGray)
        }
    }
}
