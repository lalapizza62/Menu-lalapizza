import SwiftUI
import UIKit
import PDFKit
import MessageUI
import CryptoKit

struct ContractLine: Identifiable, Codable {
    var id = UUID()
    var title: String
    var included = false
    var detail = ""
    static let defaults: [ContractLine] = [
        .init(title: "Sols sportifs et dalles caoutchouc"),
        .init(title: "Piste de sled et tapis"),
        .init(title: "Rameurs, SkiErg, vélos et autres ergos"),
        .init(title: "Barres, disques, kettlebells, haltères"),
        .init(title: "Machines de musculation, poulies, bancs"),
        .init(title: "Surfaces de contact et miroirs"),
        .init(title: "Vestiaires, sanitaires et autres locaux"),
        .init(title: "Désinfection spécifique")
    ]
}

struct CleaningContract: Identifiable, Codable {
    var id = UUID()
    var facilityID: UUID
    var createdAt = Date()
    var sellerLegalName = ""
    var sellerAddress = ""
    var siret = ""
    var sellerEmail = ""
    var clientLegalName = ""
    var clientSiret = ""
    var clientContact = ""
    var clientEmail = ""
    var siteAddress = ""
    var startsAt = Date()
    var initialMonths = 3
    var lines = ContractLine.defaults
    var schedule = ""
    var timeSlot = ""
    var supplies = "Fournis par GymRenov, sauf accord écrit"
    var waste = ""
    var missedAccessHT = ""
    var pricePerVisitHT = ""
    var visitsPerMonth = ""
    var monthlyHT = ""
    var billingMonthly = false
    var vatRate = "20"
    var paymentDays = 15
    var extra = ""
    var contractorName = ""
    var clientSigner = ""
    var clientRole = ""
    var contractorSignature: Data?
    var clientSignature: Data?
    var signedAt: Date?
    var signedPDF: Data?
    var pdfSHA256: String?
    var emailPreparedAt: Date?
}

struct ClientContractsView: View {
    @EnvironmentObject private var business: BusinessStore
    let facilityID: UUID
    private var records: [CleaningContract] {
        business.contracts.filter { $0.facilityID == facilityID }.sorted { $0.createdAt > $1.createdAt }
    }
    var body: some View {
        List {
            if let draft = records.first(where: { $0.signedAt == nil }) {
                Section("À compléter") {
                    NavigationLink { ContractEditorView(facilityID: facilityID, existingID: draft.id) } label: {
                        Label("Reprendre le contrat", systemImage: "square.and.pencil")
                    }
                }
            } else {
                Section {
                    NavigationLink { ContractEditorView(facilityID: facilityID, existingID: nil) } label: {
                        Label(records.isEmpty ? "Créer le contrat" : "Créer une nouvelle version", systemImage: "plus.circle")
                    }
                }
            }
            Section("Versions signées") {
                ForEach(records.filter { $0.signedAt != nil }) { contract in
                    NavigationLink { SignedContractView(contractID: contract.id) } label: {
                        VStack(alignment: .leading) {
                            Text("Contrat du \(contract.signedAt!.formatted(date: .abbreviated, time: .shortened))")
                            Text("Réf. \(contract.id.uuidString.prefix(8)) · \(contract.clientSigner)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                if records.allSatisfy({ $0.signedAt == nil }) { Text("Aucun contrat signé").foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("Contrat client")
    }
}

struct ContractEditorView: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("card.name") private var defaultName = "Frédéric Nutin"
    @AppStorage("card.email") private var defaultEmail = "gymrenov@gmail.com"
    @AppStorage("quote.sellerAddress") private var defaultAddress = ""
    @AppStorage("quote.siret") private var defaultSiret = ""
    let facilityID: UUID
    let existingID: UUID?
    @State private var contract: CleaningContract
    @State private var ownerStrokes: [[CGPoint]] = []
    @State private var clientStrokes: [[CGPoint]] = []
    @State private var clientAgrees = false
    @State private var errorMessage: String?
    @State private var signedID: UUID?

    init(facilityID: UUID, existingID: UUID?) {
        self.facilityID = facilityID; self.existingID = existingID
        _contract = State(initialValue: CleaningContract(facilityID: facilityID))
    }
    private var selectedLines: [ContractLine] { contract.lines.filter(\.included) }
    private func price(_ text: String) -> Double? { Double(text.replacingOccurrences(of: ",", with: ".")) }
    private var validation: String? {
        if contract.sellerLegalName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            contract.sellerAddress.isEmpty || contract.siret.filter(\.isNumber).count != 14 {
            return "Renseigne le nom juridique, l’adresse et le SIRET de GymRenov."
        }
        if contract.clientLegalName.isEmpty || contract.siteAddress.isEmpty || !contract.clientEmail.contains("@") {
            return "Renseigne le client, l’adresse du site et son e-mail."
        }
        if selectedLines.isEmpty || selectedLines.contains(where: { $0.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return "Coche au moins une prestation et décris son volume ou ses limites."
        }
        if contract.schedule.isEmpty || contract.timeSlot.isEmpty { return "Renseigne la fréquence et les horaires. Poursuis l’annexe 1 avant signature." }
        if contract.pricePerVisitHT.isEmpty && contract.monthlyHT.isEmpty { return "Renseigne un prix HT par intervention ou un forfait mensuel." }
        if contract.billingMonthly && contract.monthlyHT.isEmpty { return "La facturation mensuelle exige un forfait mensuel HT." }
        if !contract.billingMonthly && contract.pricePerVisitHT.isEmpty { return "La facturation par intervention exige un prix par intervention HT." }
        if (!contract.pricePerVisitHT.isEmpty && (price(contract.pricePerVisitHT) ?? -1) <= 0) ||
            (!contract.monthlyHT.isEmpty && (price(contract.monthlyHT) ?? -1) <= 0) {
            return "Indique des prix HT valides et supérieurs à zéro."
        }
        guard let vat = price(contract.vatRate), (0...100).contains(vat) else { return "Vérifie le taux de TVA." }
        if contract.contractorName.isEmpty || contract.clientSigner.isEmpty || contract.clientRole.isEmpty ||
            ownerStrokes.isEmpty || clientStrokes.isEmpty || !clientAgrees {
            return "Indique les deux signataires, recueille les deux signatures et l’accord du client."
        }
        return nil
    }
    var body: some View {
        Form {
            Section("Parties") {
                TextField("Nom juridique de l’entreprise", text: $contract.sellerLegalName)
                TextField("Adresse professionnelle", text: $contract.sellerAddress, axis: .vertical)
                TextField("SIRET (14 chiffres)", text: $contract.siret).keyboardType(.numberPad)
                TextField("E-mail GymRenov", text: $contract.sellerEmail).keyboardType(.emailAddress)
                TextField("Société ou nom du client", text: $contract.clientLegalName)
                TextField("SIRET du client (si connu)", text: $contract.clientSiret)
                TextField("Contact du client", text: $contract.clientContact)
                TextField("E-mail du client", text: $contract.clientEmail).keyboardType(.emailAddress)
                TextField("Adresse du site", text: $contract.siteAddress, axis: .vertical)
            }
            Section("Durée") {
                DatePicker("Début du contrat", selection: $contract.startsAt, displayedComponents: .date)
                Stepper("Période initiale : \(contract.initialMonths) mois", value: $contract.initialMonths, in: 1...36)
                Text("Après cette période, le contrat se poursuit sans durée fixe et peut être résilié avec 30 jours de préavis.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Annexe 1 · prestations incluses") {
                ForEach($contract.lines) { $line in
                    VStack(alignment: .leading, spacing: 7) {
                        Toggle(line.title, isOn: $line.included)
                        if line.included {
                            TextField("Quantité, surface, méthode et limites", text: $line.detail, axis: .vertical)
                                .lineLimit(2...4)
                        }
                    }.padding(.vertical, 4)
                }
                Text("Pour la désinfection : indique le produit, les surfaces, la fréquence et le temps de contact.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Annexe 1 · organisation") {
                TextField("Fréquence et jours", text: $contract.schedule)
                TextField("Créneau et durée indicative", text: $contract.timeSlot)
                TextField("Produits et consommables", text: $contract.supplies, axis: .vertical)
                TextField("Déchets et point de collecte", text: $contract.waste)
                TextField("Déplacement si accès impossible, € HT ou aucun", text: $contract.missedAccessHT)
            }
            Section("Annexe 1 · prix") {
                TextField("Forfait par intervention € HT", text: $contract.pricePerVisitHT).keyboardType(.decimalPad)
                TextField("Nombre estimé d’interventions par mois", text: $contract.visitsPerMonth).keyboardType(.numberPad)
                TextField("Forfait mensuel € HT, si retenu", text: $contract.monthlyHT).keyboardType(.decimalPad)
                Toggle("Facturation mensuelle (sinon par intervention)", isOn: $contract.billingMonthly)
                TextField("TVA applicable %", text: $contract.vatRate).keyboardType(.decimalPad)
                if let ht = price(contract.billingMonthly ? contract.monthlyHT : contract.pricePerVisitHT),
                   let vat = price(contract.vatRate), ht > 0, (0...100).contains(vat) {
                    LabeledContent("Total TTC \(contract.billingMonthly ? "mensuel" : "par intervention")", value: (ht * (1 + vat / 100)).formatted(.currency(code: "EUR")))
                }
                Stepper("Paiement à \(contract.paymentDays) jours après facture", value: $contract.paymentDays, in: 1...45)
                TextField("Prestations ponctuelles sur devis", text: $contract.extra, axis: .vertical)
            }
            Section("Signature sur le même appareil") {
                TextField("Nom du signataire GymRenov", text: $contract.contractorName)
                SignatureCanvas(strokes: $ownerStrokes)
                Button("Effacer ma signature") { ownerStrokes = [] }.font(.caption)
                TextField("Nom du signataire client", text: $contract.clientSigner)
                TextField("Qualité du signataire client", text: $contract.clientRole)
                SignatureCanvas(strokes: $clientStrokes)
                Button("Effacer la signature client") { clientStrokes = [] }.font(.caption)
                Toggle("Le client a lu le contrat et accepte de signer sur cet appareil", isOn: $clientAgrees)
                Text("Les deux personnes doivent être présentes. Une signature à distance avec vérification d’identité nécessite un service dédié.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Button("Enregistrer le brouillon") { business.update(contract); dismiss() }
                Button("Signer et figer le PDF") { seal() }.bold()
                Text("Après signature, le document est figé. Pour le modifier, crée une nouvelle version du contrat.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Contrat de nettoyage")
        .onAppear {
            if let existingID, let saved = business.contracts.first(where: { $0.id == existingID && $0.signedAt == nil }) {
                contract = saved
            } else if let facility = business.facility(facilityID) {
                contract.clientLegalName = facility.name
                contract.clientContact = facility.contact
                contract.clientEmail = facility.email
                contract.siteAddress = facility.address
                contract.sellerLegalName = defaultName
                contract.contractorName = defaultName
                contract.sellerAddress = defaultAddress
                contract.sellerEmail = defaultEmail
                contract.siret = defaultSiret
            }
        }
        .alert("Contrat à compléter", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
        .navigationDestination(item: $signedID) { id in SignedContractView(contractID: id) }
    }
    private func seal() {
        if let validation { errorMessage = validation; return }
        contract.contractorSignature = SignatureInk.makeImage(ownerStrokes)?.pngData()
        contract.clientSignature = SignatureInk.makeImage(clientStrokes)?.pngData()
        guard contract.contractorSignature != nil, contract.clientSignature != nil else {
            errorMessage = "Impossible de créer les signatures. Réessaie."; return
        }
        contract.signedAt = .now
        let pdf = ContractPDF.render(contract)
        guard !pdf.isEmpty else { errorMessage = "Impossible de créer le PDF."; return }
        contract.signedPDF = pdf
        contract.pdfSHA256 = SHA256.hash(data: pdf).map { String(format: "%02x", $0) }.joined()
        business.update(contract)
        signedID = contract.id
    }
}

private struct SignatureCanvas: View {
    @Binding var strokes: [[CGPoint]]
    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                for points in strokes where !points.isEmpty {
                    var path = Path();path.move(to: CGPoint(x: points[0].x * size.width, y: points[0].y * size.height))
                    for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height)) }
                    context.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
            }
            .background(.white)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                let p = CGPoint(x: min(max(value.location.x / max(geometry.size.width, 1), 0), 1),
                                y: min(max(value.location.y / max(geometry.size.height, 1), 0), 1))
                if strokes.isEmpty { strokes.append([p]) }
                else { strokes[strokes.count - 1].append(p) }
            }.onEnded { _ in strokes.append([]) })
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.gray))
        }
        .frame(height: 125)
        .accessibilityLabel("Zone de signature au doigt")
    }
}

private enum SignatureInk {
    static func makeImage(_ strokes: [[CGPoint]]) -> UIImage? {
        guard strokes.contains(where: { $0.count > 2 }) else { return nil }
        let size = CGSize(width: 560, height: 170)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.white.setFill();ctx.cgContext.fill(CGRect(origin: .zero, size: size))
            let path = UIBezierPath();path.lineWidth = 3;path.lineCapStyle = .round;path.lineJoinStyle = .round
            for stroke in strokes where !stroke.isEmpty {
                path.move(to: CGPoint(x: stroke[0].x * size.width, y: stroke[0].y * size.height))
                for point in stroke.dropFirst() { path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height)) }
            }
            UIColor.black.setStroke();path.stroke()
        }
    }
}

struct SignedContractView: View {
    @EnvironmentObject private var business: BusinessStore
    let contractID: UUID
    @State private var compose = false
    @State private var share = false
    @State private var errorMessage: String?
    private var contract: CleaningContract? { business.contracts.first { $0.id == contractID } }
    var body: some View {
        Group {
            if let contract, let data = contract.signedPDF, let doc = PDFDocument(data: data) {
                ContractPDFView(document: doc)
                    .toolbar {
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            Button { share = true } label: { Image(systemName: "square.and.arrow.up") }
                            Button { if MFMailComposeViewController.canSendMail() { compose = true } else { errorMessage = "Aucun compte Mail n’est configuré sur cet appareil. Utilise Partager pour choisir une autre application de messagerie." } } label: {
                                Label("Envoyer le PDF", systemImage: "envelope")
                            }
                        }
                    }
                    .sheet(isPresented: $compose) {
                        ContractMail(recipient: contract.clientEmail, client: contract.clientLegalName, data: data) { sent in
                            if sent, var updated = business.contracts.first(where: { $0.id == contractID }),
                               let index = business.contracts.firstIndex(where: { $0.id == contractID }) {
                                updated.emailPreparedAt = .now
                                business.contracts[index] = updated
                            }
                        }
                    }
                    .sheet(isPresented: $share) {
                        if let url = try? ContractPDF.file(for: contract) { ActivitySheet(items: [url]) }
                    }
            } else { ContentUnavailableView("PDF indisponible", systemImage: "doc.questionmark") }
        }
        .navigationTitle("Contrat signé")
        .alert("Envoi par e-mail", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
    }
}

private struct ContractPDFView: UIViewRepresentable {
    let document: PDFDocument
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView();view.autoScales = true;view.displayMode = .singlePageContinuous
        view.document = document;return view
    }
    func updateUIView(_ view: PDFView, context: Context) { view.document = document }
}

private struct ContractMail: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let recipient: String
    let client: String
    let data: Data
    let onFinish: (Bool) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients([recipient])
        controller.setSubject("Contrat de nettoyage GymRenov signé · \(client)")
        controller.setMessageBody("Bonjour,\n\nVeuillez trouver ci-joint notre contrat de nettoyage signé et son annexe 1.\n\nCordialement,\nGymRenov", isHTML: false)
        controller.addAttachmentData(data, mimeType: "application/pdf", fileName: "Contrat-GymRenov-signe.pdf")
        return controller
    }
    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}
    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        var parent: ContractMail
        init(_ parent: ContractMail) { self.parent = parent }
        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            parent.onFinish(result == .sent && error == nil)
            parent.dismiss()
        }
    }
}

private enum ContractPDF {
    static func file(for contract: CleaningContract) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("GymRenov-contrat-\(contract.id.uuidString).pdf")
        try (contract.signedPDF ?? Data()).write(to: url, options: .atomic)
        return url
    }
    static func render(_ c: CleaningContract) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        return renderer.pdfData { pdf in
            var y: CGFloat = 46
            func newPage() {
                pdf.beginPage();y = 46
                let footer = "GymRenov · Contrat \(c.id.uuidString) · \(c.signedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Brouillon")"
                (footer as NSString).draw(at: CGPoint(x: 38, y: 815), withAttributes: [.font: UIFont.systemFont(ofSize: 8), .foregroundColor: UIColor.gray])
            }
            func line(_ text: String, size: CGFloat = 10.5, bold: Bool = false, gap: CGFloat = 8) {
                let font = bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
                let style = NSMutableParagraphStyle();style.lineSpacing = 2
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .paragraphStyle: style, .foregroundColor: UIColor.black]
                let rect = (text as NSString).boundingRect(with: CGSize(width: 519, height: CGFloat.greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
                let height = ceil(rect.height) + gap
                if y + height > 795 { newPage() }
                (text as NSString).draw(in: CGRect(x: 38, y: y, width: 519, height: ceil(rect.height) + 2), withAttributes: attrs)
                y += height
            }
            newPage()
            line("CONTRAT DE NETTOYAGE GYMRENOV", size: 17, bold: true, gap: 15)
            line("Box de CrossFit et salles de sport · contrat entre professionnels", gap: 16)
            line("Prestataire : GymRenov, nom commercial de \(c.sellerLegalName), SIRET \(c.siret). \(c.sellerAddress). Courriel : \(c.sellerEmail).")
            line("Client : \(c.clientLegalName), SIRET \(c.clientSiret.isEmpty ? "non renseigné" : c.clientSiret). Contact : \(c.clientContact). Courriel : \(c.clientEmail). Site : \(c.siteAddress).", gap: 14)
            line("1  Objet et périmètre", size: 12, bold: true)
            line("GymRenov assure exclusivement le nettoyage des zones et équipements cochés dans l’annexe 1, aux fréquences et conditions qui y figurent. Les réparations, diagnostics de panne, démontages techniques, remplacement de pièces, graissage interne, traitement de rouille, remise en état, lavage textile par injection extraction et nettoyage en hauteur requièrent un devis distinct accepté.")
            line("2  Conditions d’intervention", size: 12, bold: true)
            line("Le client fournit l’accès, l’eau et l’électricité nécessaires, signale les surfaces fragiles et consignes des fabricants, et sécurise les effets personnels. GymRenov utilise des produits adaptés, respecte leurs notices et protège les appareils électriques contre les projections. La désinfection n’est comprise que si la ligne correspondante est cochée et détaillée. Le client signale une indisponibilité du site au moins 48 heures ouvrées avant le passage ; le déplacement pour accès impossible est facturé seulement si un montant figure en annexe. Si GymRenov est empêché, un nouveau créneau est proposé sans supplément.")
            line("3  Durée et modifications", size: 12, bold: true)
            line("Prise d’effet le \(c.startsAt.formatted(date: .numeric, time: .omitted)) pour \(c.initialMonths) mois. Ensuite, durée indéterminée avec résiliation possible par écrit et préavis de 30 jours. Un avis écrit 30 jours avant la fin de la période initiale empêche sa poursuite. Toute modification du périmètre, de la fréquence ou du prix requiert un accord écrit avant application.")
            line("4  Prix et règlement", size: 12, bold: true)
            line("Les prix hors taxes, la TVA et la périodicité figurent en annexe 1. Toute prestation supplémentaire exige un devis accepté. Paiement par virement à \(c.paymentDays) jours après émission de la facture. En cas de retard : pénalités de trois fois le taux d’intérêt légal et indemnité forfaitaire de 40 € pour frais de recouvrement, sans rappel préalable ; frais supérieurs sur justification.")
            line("5  Qualité, incidents et responsabilité", size: 12, bold: true)
            line("Toute réserve est adressée par écrit avec ses éléments utiles sous 5 jours ouvrés. Si un défaut relevant de la prestation est confirmé, GymRenov propose une reprise adaptée dans un délai raisonnable. L’usure, les défauts préexistants et les limites d’accès signalées ne constituent pas un défaut de nettoyage. Chaque partie répond des dommages qu’elle cause selon le droit commun. GymRenov remet avant le premier passage une attestation d’assurance responsabilité civile professionnelle correspondant aux prestations. Les anomalies constatées avant intervention sont signalées au client ; une photo de constat ne peut servir à des fins commerciales sans son accord.")
            line("6  Suspension, résiliation et différends", size: 12, bold: true)
            line("En cas de manquement grave à une obligation essentielle, notamment défaut de paiement ou absence répétée d’accès, la partie concernée adresse une mise en demeure écrite. Si le manquement n’est pas corrigé dans les 15 jours de sa réception, elle peut résilier par écrit, sans préjudice des sommes dues. En cas de force majeure au sens de l’article 1218 du Code civil, les obligations empêchées sont suspendues et les parties recherchent un report. Les parties recherchent d’abord une solution amiable ; sinon, les règles de compétence de droit commun s’appliquent.")
            newPage()
            line("ANNEXE 1 · PRESTATIONS ET PRIX", size: 16, bold: true, gap: 14)
            line("Site : \(c.siteAddress). Début : \(c.startsAt.formatted(date: .numeric, time: .omitted)).")
            line("Prestations retenues", size: 12, bold: true)
            for entry in c.lines {
                line("\(entry.included ? "INCLUS" : "EXCLU") · \(entry.title)\(entry.included ? " : \(entry.detail)" : "")", gap: 5)
            }
            line("Organisation", size: 12, bold: true)
            line("Fréquence et jours : \(c.schedule). Créneau : \(c.timeSlot). Produits et consommables : \(c.supplies). Déchets : \(c.waste.isEmpty ? "non précisé" : c.waste). Déplacement si accès impossible : \(c.missedAccessHT.isEmpty ? "aucun" : c.missedAccessHT + " € HT").")
            line("Prix", size: 12, bold: true)
            line("Forfait par intervention : \(c.pricePerVisitHT.isEmpty ? "non retenu" : c.pricePerVisitHT + " € HT"). Interventions par mois estimées : \(c.visitsPerMonth.isEmpty ? "non renseigné" : c.visitsPerMonth). Forfait mensuel : \(c.monthlyHT.isEmpty ? "non retenu" : c.monthlyHT + " € HT"). Facturation : \(c.billingMonthly ? "mensuelle" : "par intervention"). TVA applicable : \(c.vatRate) %. Délai de paiement : \(c.paymentDays) jours. Prestations ponctuelles : \(c.extra.isEmpty ? "sur devis distinct" : c.extra).")
            line("Signatures recueillies sur le même appareil le \(c.signedAt?.formatted(date: .complete, time: .shortened) ?? "") ; référence \(c.id.uuidString).", gap: 12)
            if y + 165 > 795 { newPage() }
            line("GymRenov : \(c.contractorName)                                          Client : \(c.clientSigner), \(c.clientRole)", bold: true)
            if let image = c.contractorSignature.flatMap(UIImage.init(data:)) { image.draw(in: CGRect(x: 38, y: y, width: 225, height: 76)) }
            if let image = c.clientSignature.flatMap(UIImage.init(data:)) { image.draw(in: CGRect(x: 320, y: y, width: 225, height: 76)) }
            y += 83
            line("Les deux signataires déclarent avoir pris connaissance du contrat et de l’annexe 1.", size: 9)
        }
    }
}
