import SwiftUI
import UIKit
import Security
import MapKit

// MARK: - Trousseau sécurisé (identifiant et clé API Qonto)

enum QontoKeychain {
    private static let service = "fr.gymrenov.qonto"

    static func save(_ value: String, account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(base as CFDictionary)
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(trimmed.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func read(_ account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    static var login: String { read("login") }
    static var secret: String { read("secret") }
    static var isConfigured: Bool { !login.isEmpty && !secret.isEmpty }
}

/// Adresse de départ gardée en secret dans le trousseau (jamais dans les devis ni les sauvegardes).
enum SecretAddress {
    static var value: String {
        let stored = QontoKeychain.read("baseAddress")
        if stored.isEmpty, let old = UserDefaults.standard.string(forKey: "billing.baseAddress"), !old.isEmpty {
            QontoKeychain.save(old, account: "baseAddress")
            UserDefaults.standard.removeObject(forKey: "billing.baseAddress")
            return old
        }
        return stored
    }
    static func save(_ value: String) { QontoKeychain.save(value, account: "baseAddress") }
}

// MARK: - Accès à l'API Qonto (directement depuis l'iPhone)

struct QontoError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

struct QontoClientSummary: Identifiable, Hashable {
    let id: String
    let name: String
    let city: String
    let zip: String
    let email: String
    var street = ""
    var phone = ""
    var isIndividual = false
}

/// Devis tel que Qonto le liste pour un client.
struct QontoQuoteSummary: Identifiable, Hashable {
    let id: String
    let number: String
    let status: String
    let issueDate: String
    let amountTTC: Double?
    let url: String
    let header: String

    /// Qonto n'accepte la modification que d'un devis en attente.
    var isEditable: Bool { status.isEmpty || status == "pending_approval" }
    var isWindows: Bool { header.localizedCaseInsensitiveContains("vitre") }
    var statusLabel: String {
        switch status {
        case "pending_approval": return "En attente"
        case "approved": return "Accepté"
        case "canceled", "cancelled": return "Annulé"
        case "": return "—"
        default: return status
        }
    }
    var statusColor: Color {
        switch status {
        case "approved": return .green
        case "canceled", "cancelled": return .secondary
        default: return .orange
        }
    }
}

struct QontoQuoteItem {
    let title: String
    let detail: String
    let quantity: Double
    let unitPrice: Double
    let discountType: String?
    let discountValue: Double?

    /// Prix unitaire après la remise de la ligne (la remise est reportée dans le prix).
    var netUnitPrice: Double {
        guard let value = discountValue, value > 0 else { return unitPrice }
        if discountType == "percentage" {
            let rate = value > 1 ? value / 100 : value
            return BillingCalculator.round2(unitPrice * (1 - rate))
        }
        return BillingCalculator.round2(max(0, unitPrice - value / max(quantity, 1)))
    }
}

struct QontoQuoteDetail {
    let summary: QontoQuoteSummary
    let items: [QontoQuoteItem]
    let discountType: String?
    let discountValue: Double?
}

struct QontoDocumentRef {
    let id: String
    let number: String
    let url: String
}

enum QontoAPI {
    private static let base = "https://thirdparty.qonto.com"

    @discardableResult
    static func request(_ method: String, _ path: String, query: [URLQueryItem] = [], body: [String: Any]? = nil) async throws -> [String: Any] {
        guard QontoKeychain.isConfigured else {
            throw QontoError(message: "La connexion Qonto n’est pas configurée. Va dans Accueil > Identité > Banque Qonto.")
        }
        guard var components = URLComponents(string: base + path) else { throw QontoError(message: "Adresse Qonto invalide.") }
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else { throw QontoError(message: "Adresse Qonto invalide.") }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue("\(QontoKeychain.login):\(QontoKeychain.secret)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let data: Data
        let response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch { throw QontoError(message: "Qonto ne répond pas. Vérifie ta connexion internet.") }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(status) else { throw QontoError(message: describe(status: status, json: json, data: data)) }
        return json
    }

    private static func describe(status: Int, json: [String: Any], data: Data) -> String {
        var detail = ""
        if let errors = json["errors"] as? [[String: Any]] {
            detail = errors.compactMap { error -> String? in
                let text = (error["detail"] as? String) ?? (error["code"] as? String)
                let pointer = (error["source"] as? [String: Any])?["pointer"] as? String
                guard let text else { return nil }
                return pointer.map { "\(text) (\($0))" } ?? text
            }.joined(separator: " ; ")
        } else if let message = json["message"] as? String {
            detail = message
        } else {
            detail = String(decoding: data.prefix(300), as: UTF8.self)
        }
        switch status {
        case 401: return "Qonto refuse l’identifiant ou la clé API. Vérifie-les dans Identité > Banque Qonto."
        case 403: return "Ta clé API Qonto n’a pas le droit de faire cette action. \(detail)"
        case 404: return "Élément introuvable dans Qonto (déjà supprimé ?). \(detail)"
        case 429: return "Trop de demandes envoyées à Qonto. Réessaie dans une minute."
        default: return "Qonto a refusé (code \(status)) : \(detail)"
        }
    }

    /// Cherche une valeur texte dans une réponse JSON, quelle que soit son enveloppe.
    static func find(_ key: String, in value: Any, depth: Int = 0) -> String? {
        guard depth < 5 else { return nil }
        if let dict = value as? [String: Any] {
            if let found = dict[key] {
                if let text = found as? String { return text }
                if let number = found as? NSNumber { return number.stringValue }
            }
            for child in dict.values { if let hit = find(key, in: child, depth: depth + 1) { return hit } }
        } else if let array = value as? [Any] {
            for child in array { if let hit = find(key, in: child, depth: depth + 1) { return hit } }
        }
        return nil
    }

    static func searchClients(_ name: String) async throws -> [QontoClientSummary] {
        let json = try await request("GET", "/v2/clients", query: [
            URLQueryItem(name: "filter[name]", value: name),
            URLQueryItem(name: "per_page", value: "25")
        ])
        let list = json["clients"] as? [[String: Any]] ?? []
        return list.compactMap { item in
            guard let id = item["id"] as? String else { return nil }
            let billing = item["billing_address"] as? [String: Any] ?? [:]
            let first = item["first_name"] as? String ?? ""
            let last = item["last_name"] as? String ?? ""
            let name = (item["name"] as? String) ?? "\(first) \(last)".trimmingCharacters(in: .whitespaces)
            return QontoClientSummary(id: id, name: name,
                                      city: (billing["city"] as? String) ?? (item["city"] as? String) ?? "",
                                      zip: (billing["zip_code"] as? String) ?? (item["zip_code"] as? String) ?? "",
                                      email: item["email"] as? String ?? "")
        }
    }

    /// Tous les clients Qonto (pages de 100).
    static func allClients() async throws -> [QontoClientSummary] {
        var result: [QontoClientSummary] = []
        var page = 1
        while page <= 20 {
            let json = try await request("GET", "/v2/clients", query: [
                URLQueryItem(name: "per_page", value: "100"),
                URLQueryItem(name: "page", value: "\(page)")
            ])
            let list = json["clients"] as? [[String: Any]] ?? []
            for item in list {
                guard let id = item["id"] as? String else { continue }
                let billing = item["billing_address"] as? [String: Any] ?? [:]
                let first = item["first_name"] as? String ?? ""
                let last = item["last_name"] as? String ?? ""
                let name = (item["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "\(first) \(last)".trimmingCharacters(in: .whitespaces)
                let phone = (item["phone"] as? String) ?? find("phone_number", in: item) ?? ""
                result.append(QontoClientSummary(
                    id: id, name: name,
                    city: (billing["city"] as? String) ?? (item["city"] as? String) ?? "",
                    zip: (billing["zip_code"] as? String) ?? (item["zip_code"] as? String) ?? "",
                    email: item["email"] as? String ?? "",
                    street: (billing["street_address"] as? String) ?? (item["address"] as? String) ?? "",
                    phone: phone,
                    isIndividual: (item["kind"] as? String) == "individual"))
            }
            let meta = json["meta"] as? [String: Any] ?? [:]
            guard list.count == 100 || meta["next_page"] is NSNumber else { break }
            if meta["next_page"] is NSNull { break }
            page += 1
        }
        return result
    }

    static func createClient(name: String, street: String, zip: String, city: String, email: String, siren: String) async throws -> String {
        var body: [String: Any] = [
            "kind": "company", "name": name, "currency": "EUR", "locale": "fr",
            "billing_address": ["street_address": street, "zip_code": zip, "city": city, "country_code": "FR"]
        ]
        if !email.isEmpty { body["email"] = email }
        let digits = siren.filter(\.isNumber)
        if !digits.isEmpty { body["tax_identification_number"] = digits }
        let json = try await request("POST", "/v2/clients", body: body)
        guard let id = find("id", in: json) else { throw QontoError(message: "Qonto n’a pas renvoyé l’identifiant du client.") }
        return id
    }

    static func mainIBAN() async throws -> String {
        func pick(_ accounts: [[String: Any]]) -> String? {
            let own = accounts.filter { ($0["is_external_account"] as? Bool) != true }
            let main = own.first { ($0["main"] as? Bool) == true } ?? own.first
            return main?["iban"] as? String
        }
        if let json = try? await request("GET", "/v2/bank_accounts", query: [URLQueryItem(name: "per_page", value: "50")]),
           let iban = pick(json["bank_accounts"] as? [[String: Any]] ?? []) { return iban }
        let organization = try await request("GET", "/v2/organization")
        let accounts = (organization["organization"] as? [String: Any])?["bank_accounts"] as? [[String: Any]] ?? []
        guard let iban = pick(accounts) else { throw QontoError(message: "Aucun compte Qonto avec IBAN trouvé pour la facture.") }
        return iban
    }

    private static func ref(_ json: [String: Any], urlKey: String) -> QontoDocumentRef {
        QontoDocumentRef(id: find("id", in: json) ?? "", number: find("number", in: json) ?? "", url: find(urlKey, in: json) ?? "")
    }

    static func createQuote(_ body: [String: Any]) async throws -> QontoDocumentRef {
        let result = ref(try await request("POST", "/v2/quotes", body: body), urlKey: "quote_url")
        guard !result.id.isEmpty else { throw QontoError(message: "Qonto n’a pas renvoyé l’identifiant du devis.") }
        return result
    }
    static func updateQuote(id: String, _ body: [String: Any]) async throws -> QontoDocumentRef {
        ref(try await request("PATCH", "/v2/quotes/\(id)", body: body), urlKey: "quote_url")
    }
    static func deleteQuote(id: String) async throws { try await request("DELETE", "/v2/quotes/\(id)") }
    static func sendQuote(id: String, to email: String, title: String, message: String) async throws {
        try await request("POST", "/v2/quotes/\(id)/send", body: [
            "send_to": [email], "copy_to_self": true, "email_title": title, "email_body": message
        ])
    }
    static func createInvoice(_ body: [String: Any]) async throws -> QontoDocumentRef {
        let result = ref(try await request("POST", "/v2/client_invoices", body: body), urlKey: "invoice_url")
        guard !result.id.isEmpty else { throw QontoError(message: "Qonto n’a pas renvoyé l’identifiant de la facture.") }
        return result
    }
    static func deleteInvoice(id: String) async throws { try await request("DELETE", "/v2/client_invoices/\(id)") }
    // MARK: Devis existants dans Qonto (pour les rouvrir, les modifier ou les supprimer)

    private static func decimalValue(_ value: Any?) -> Double? {
        if let text = value as? String { return Double(text.replacingOccurrences(of: ",", with: ".")) }
        if let number = value as? NSNumber { return number.doubleValue }
        if let dict = value as? [String: Any] { return decimalValue(dict["value"]) }
        return nil
    }

    private static func makeSummary(_ quote: [String: Any]) -> QontoQuoteSummary? {
        guard let id = quote["id"] as? String else { return nil }
        let amount = decimalValue(quote["total_amount"]) ?? decimalValue(quote["amount"]) ?? decimalValue(quote["total_amount_cents"]).map { $0 / 100 }
        return QontoQuoteSummary(id: id,
                                 number: quote["number"] as? String ?? "",
                                 status: quote["status"] as? String ?? "",
                                 issueDate: quote["issue_date"] as? String ?? "",
                                 amountTTC: amount,
                                 url: quote["quote_url"] as? String ?? "",
                                 header: quote["header"] as? String ?? "")
    }

    private static func clientID(of quote: [String: Any]) -> String? {
        if let id = quote["client_id"] as? String { return id }
        for key in ["client", "customer"] {
            if let client = quote[key] as? [String: Any], let id = client["id"] as? String { return id }
        }
        return nil
    }

    /// Tous les devis Qonto de ce client, du plus récent au plus ancien.
    static func clientQuotes(clientID wanted: String) async throws -> [QontoQuoteSummary] {
        var result: [QontoQuoteSummary] = []
        for page in 1...10 {
            let json = try await request("GET", "/v2/quotes", query: [
                URLQueryItem(name: "per_page", value: "100"),
                URLQueryItem(name: "page", value: "\(page)"),
                URLQueryItem(name: "sort_by", value: "created_at:desc")
            ])
            let list = json["quotes"] as? [[String: Any]] ?? []
            result += list.filter { clientID(of: $0) == wanted }.compactMap(makeSummary)
            if list.count < 100 { break }
        }
        return result
    }

    /// Contenu complet d'un devis Qonto : lignes, remise, en-tête.
    static func quoteDetail(id: String) async throws -> QontoQuoteDetail {
        let json = try await request("GET", "/v2/quotes/\(id)")
        let quote = json["quote"] as? [String: Any] ?? json
        guard let summary = makeSummary(quote) else { throw QontoError(message: "Devis illisible dans la réponse de Qonto.") }
        let items: [QontoQuoteItem] = (quote["items"] as? [[String: Any]] ?? []).map { item in
            let discount = item["discount"] as? [String: Any]
            return QontoQuoteItem(title: item["title"] as? String ?? "",
                                  detail: item["description"] as? String ?? "",
                                  quantity: decimalValue(item["quantity"]) ?? 1,
                                  unitPrice: decimalValue(item["unit_price"]) ?? 0,
                                  discountType: discount?["type"] as? String,
                                  discountValue: decimalValue(discount?["value"]))
        }
        let discount = quote["discount"] as? [String: Any]
        return QontoQuoteDetail(summary: summary, items: items,
                                discountType: discount?["type"] as? String,
                                discountValue: decimalValue(discount?["value"]))
    }

    static func invoiceInfo(id: String) async throws -> (status: String, number: String, url: String) {
        let json = try await request("GET", "/v2/client_invoices/\(id)")
        return (find("status", in: json) ?? "", find("number", in: json) ?? "", find("invoice_url", in: json) ?? "")
    }
}

// MARK: - Réglages Qonto

struct QontoSettingsView: View {
    @AppStorage("billing.vatRate") private var vatRate = 0.2
    @State private var baseAddress = SecretAddress.value
    @AppStorage("fuel.price") private var fuelPrice = 1.80
    @AppStorage("fuel.consumption") private var fuelConsumption = 7.0
    @State private var login = QontoKeychain.login
    @State private var secret = QontoKeychain.secret
    @State private var message: String?
    @State private var testing = false

    var body: some View {
        Form {
            Section {
                TextField("Identifiant (login)", text: $login)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                SecureField("Clé secrète", text: $secret)
                Button("Enregistrer et tester la connexion") { Task { await saveAndTest() } }
                    .disabled(testing || login.isEmpty || secret.isEmpty)
                if testing { ProgressView() }
                if let message { Text(message).font(.subheadline) }
            } header: {
                Text("Clé API Qonto")
            } footer: {
                Text("Dans Qonto : Paramètres > Intégrations et partenaires > Clé API. L’identifiant et la clé restent dans le trousseau sécurisé de cet iPhone ; ils ne sont jamais inclus dans les sauvegardes JSON.")
            }
            Section {
                Picker("TVA appliquée", selection: $vatRate) {
                    Text("20 %").tag(0.2)
                    Text("10 %").tag(0.1)
                    Text("0 % (franchise en base)").tag(0.0)
                }
            } header: {
                Text("TVA des devis et factures")
            } footer: {
                Text("En franchise en base (micro-entreprise), choisis 0 % : la mention « TVA non applicable, art. 293 B du CGI » est ajoutée automatiquement. Vérifie ton régime avec ton comptable.")
            }
            Section {
                TextField("Ex. : 12 rue des Lilas, 62200 Boulogne-sur-Mer", text: $baseAddress, axis: .vertical)
                    .onChange(of: baseAddress) { _, value in SecretAddress.save(value) }
                HStack {
                    Text("Prix du gasoil")
                    Spacer()
                    TextField("1,80", value: $fuelPrice, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70)
                    Text("€/L")
                }
                HStack {
                    Text("Consommation du véhicule")
                    Spacer()
                    TextField("7", value: $fuelConsumption, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 60)
                    Text("L/100 km")
                }
            } header: {
                Text("Déplacements")
            } footer: {
                Text("Ton adresse de départ est gardée en secret dans le trousseau de l’iPhone : elle n’apparaît jamais sur les devis, les factures ni les sauvegardes. Elle sert seulement à calculer les kilomètres avec Plans.")
            }
            Section {
                Button("Effacer la clé de cet iPhone", role: .destructive) {
                    QontoKeychain.save("", account: "login"); QontoKeychain.save("", account: "secret")
                    login = ""; secret = ""; message = "Clé effacée."
                }
            }
        }
        .navigationTitle("Banque Qonto")
    }

    private func saveAndTest() async {
        QontoKeychain.save(login, account: "login")
        QontoKeychain.save(secret, account: "secret")
        testing = true; defer { testing = false }
        do {
            _ = try await QontoAPI.request("GET", "/v2/clients", query: [URLQueryItem(name: "per_page", value: "1")])
            message = "Connexion Qonto OK."
        } catch { message = error.localizedDescription }
    }
}

// MARK: - Modèle des offres

enum OfferKind: String, Codable, CaseIterable, Identifiable {
    case monthly = "Mensuel"
    case ergo = "Pack ergo"
    case days = "Pack jours"
    var id: String { rawValue }
    var hint: String {
        switch self {
        case .monthly: return "Un prix fixe par mois, tout compris : le client paie le même montant chaque mois."
        case .ergo: return "Prix à la machine selon la formule. Pour une intervention ponctuelle."
        case .days: return "Sur devis : une ou plusieurs journées sur place, plus le matériel à traiter."
        }
    }
}

enum ErgoFormula: String, Codable, CaseIterable, Identifiable {
    case cleaning = "Nettoyage"
    case full = "Entretien complet"
    var id: String { rawValue }
}

enum OptionUnit: String, Codable { case flat, squareMeter, piece }

struct BoxOption: Codable, Identifiable, Equatable {
    var id: String
    var label: String
    var unit: OptionUnit
    var enabled = false
    var quantity: Double = 0
    var price: Double?

    static let defaults: [BoxOption] = [
        BoxOption(id: "toiles", label: "Retrait des toiles d’araignée (zones accessibles)", unit: .flat, price: 15),
        BoxOption(id: "etageres", label: "Nettoyage des étagères de dumbbells et wall balls", unit: .flat, price: 20),
        BoxOption(id: "sol", label: "Nettoyage du sol tout autour de la box", unit: .flat, price: 100),
        BoxOption(id: "poussiere", label: "Dépoussiérage général : rig, racks, rebords et surfaces", unit: .flat, price: nil),
        BoxOption(id: "dalles", label: "Nettoyage des dalles caoutchouc", unit: .squareMeter, price: 6),
        BoxOption(id: "sled", label: "Nettoyage de la piste de sled", unit: .squareMeter, price: 9),
        BoxOption(id: "racks", label: "Nettoyage des racks individuels", unit: .piece, price: 12)
    ]
}

struct FreeLine: Codable, Identifiable, Equatable {
    var id = UUID()
    var label = ""
    var quantity: Double = 1
    var price: Double = 0
    /// Description affichée sous la ligne dans Qonto (facultative).
    var detail: String? = nil
}

struct ErgoPrice: Codable, Equatable {
    var cleaning: Double
    var full: Double
}

struct InvoiceRef: Codable, Identifiable, Equatable {
    var id: String
    var number: String
    var month: String?
    var url: String?
    var date = Date()
    var status: String?
    var dueDate: Date?
    var amountHT: Double?
    var amountTTC: Double?
    /// "vitres" pour une facture de l'onglet Vitres, nil pour l'entretien du matériel.
    var source: String?

    /// Libellé et couleur du statut de paiement (Qonto : draft, unpaid, paid, canceled).
    var stateLabel: String {
        switch status {
        case "paid": return "Payée"
        case "canceled", "cancelled": return "Annulée"
        case "unpaid", "pending": return isLate ? "En retard" : "À payer"
        case "draft", nil: return "Brouillon"
        default: return status ?? "Brouillon"
        }
    }
    var stateColor: Color {
        switch status {
        case "paid": return .green
        case "canceled", "cancelled": return .secondary
        case "unpaid", "pending": return isLate ? .red : .orange
        default: return .secondary
        }
    }
    var isLate: Bool {
        guard status == "unpaid" || status == "pending", let dueDate else { return false }
        return dueDate < Calendar.current.startOfDay(for: Date())
    }
}

/// Devis Qonto déjà créé, gardé dans la liste « Devis précédents ».
struct QuoteRef: Codable, Identifiable, Equatable {
    var id: String
    var number: String
    var url: String?
    var date = Date()
    var title: String
    var amountHT: Double?
    /// "vitres" ou nil (entretien du matériel).
    var source: String?
    /// Contenu complet du devis au moment où il a été rangé : lignes, remise, carburant…
    var content: ClientBilling?
}

struct BillingRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var kind: String
    var title: String
    var amountHT: Double?
    var lines: [String] = []
}

struct ClientBilling: Codable, Identifiable, Equatable {
    var id: UUID { facilityID }
    var facilityID: UUID
    var offer: OfferKind = .monthly
    var formula: ErgoFormula = .full
    // Mensuel
    var monthlyPrice: Double = 350
    var commitmentMonths: Int = 12
    var includedErgos: Int = 10
    var extraErgoPrice: Double = 15
    var monthlyIncludes: [String: Bool] = [:]
    var monthlyNote = ""
    // Pack ergo
    var contract12 = false
    var ergoPrices: [String: ErgoPrice] = [:]
    // Pack jours
    var days: Double = 1
    var dayRate: Double?
    var freeLines: [FreeLine] = []
    // Commun
    var boxOptions: [BoxOption] = BoxOption.defaults
    var distanceKm: Double = 0
    var discountInPercent = true
    var discountValue: Double = 0
    // Qonto
    var qontoClientID: String?
    var qontoClientName: String?
    var quoteID: String?
    var quoteNumber: String?
    var quoteURL: String?
    var invoices: [InvoiceRef] = []
    var records: [BillingRecord] = []
    var ergoCounts: [String: Int] = [:]
    var ergoCountsReady = false
    var autoDiscount = true
    var travelOverride: Double?
    var fuelEnabled = false
    var fuelPrice: Double = 0
    var fuelConsumption: Double = 0
    var pendingLines: [FreeLine] = []
    var pastQuotes: [QuoteRef] = []
    var windows = WindowsBilling()
    /// Remise commerciale activée ou non (le montant reste mémorisé quand on la désactive).
    var discountEnabled = false
    /// Carburant sur sa propre ligne, ou compris dans la ligne « Déplacement ».
    var fuelSeparateLine = true
    /// Texte d'en-tête du devis ; vide = texte automatique selon l'offre.
    var customHeader = ""

    init(facilityID: UUID) { self.facilityID = facilityID }

    /// Copie du contenu du devis seulement (sans historique, factures ni devis rangés).
    var quoteSnapshot: ClientBilling {
        var copy = self
        copy.pastQuotes = []; copy.records = []; copy.invoices = []; copy.pendingLines = []
        copy.quoteID = nil; copy.quoteNumber = nil; copy.quoteURL = nil
        copy.windows.quoteID = nil; copy.windows.quoteNumber = nil; copy.windows.quoteURL = nil
        return copy
    }

    /// Remet le contenu d'un devis rangé, sans toucher au client Qonto, aux factures ni à l'historique.
    mutating func applyQuoteContent(_ c: ClientBilling) {
        offer = c.offer; formula = c.formula
        monthlyPrice = c.monthlyPrice; commitmentMonths = c.commitmentMonths; includedErgos = c.includedErgos
        extraErgoPrice = c.extraErgoPrice; monthlyIncludes = c.monthlyIncludes; monthlyNote = c.monthlyNote
        contract12 = c.contract12; ergoPrices = c.ergoPrices; days = c.days; dayRate = c.dayRate
        freeLines = c.freeLines; boxOptions = c.boxOptions; distanceKm = c.distanceKm
        discountInPercent = c.discountInPercent; discountValue = c.discountValue; discountEnabled = c.discountEnabled
        ergoCounts = c.ergoCounts; ergoCountsReady = true; autoDiscount = c.autoDiscount; travelOverride = c.travelOverride
        fuelEnabled = c.fuelEnabled; fuelPrice = c.fuelPrice; fuelConsumption = c.fuelConsumption
        fuelSeparateLine = c.fuelSeparateLine; customHeader = c.customHeader
    }

    /// Charge les lignes d'un devis lu dans Qonto : chaque ligne devient une ligne modifiable.
    mutating func loadFromQonto(_ detail: QontoQuoteDetail) {
        resetQuoteContent()
        offer = .days
        dayRate = nil
        boxOptions = boxOptions.map { var option = $0; option.enabled = false; return option }
        travelOverride = 0
        freeLines = detail.items.map { item in
            FreeLine(label: item.title, quantity: item.quantity, price: item.netUnitPrice,
                     detail: item.detail.isEmpty ? nil : item.detail)
        }
        if let value = detail.discountValue, value > 0 {
            discountEnabled = true
            if detail.discountType == "percentage" {
                discountInPercent = true
                discountValue = value > 1 ? value : BillingCalculator.round2(value * 100)
            } else {
                discountInPercent = false
                discountValue = value
            }
        }
        customHeader = detail.summary.header
    }

    /// Range le devis Qonto en cours dans « Devis précédents » et libère la place pour un nouveau devis.
    mutating func archiveCurrentQuote(amountHT: Double?) {
        if let id = quoteID {
            pastQuotes.removeAll { $0.id == id }
            pastQuotes.append(QuoteRef(id: id, number: quoteNumber ?? "", url: quoteURL,
                                       title: "Devis \(offer.rawValue)", amountHT: amountHT, content: quoteSnapshot))
        }
        quoteID = nil; quoteNumber = nil; quoteURL = nil
    }


    /// Vide le contenu du devis (lignes, ergos, options) sans toucher au client Qonto, aux factures ni à l'historique.
    mutating func resetQuoteContent() {
        monthlyPrice = 350
        commitmentMonths = 12
        includedErgos = 10
        extraErgoPrice = 15
        monthlyIncludes = [:]
        monthlyNote = ""
        contract12 = false
        days = 1
        dayRate = nil
        freeLines = []
        boxOptions = BoxOption.defaults
        discountInPercent = true
        discountValue = 0
        ergoCounts = [:]
        ergoCountsReady = true
        travelOverride = nil
        fuelEnabled = false
        discountEnabled = false
        fuelSeparateLine = true
        customHeader = ""
    }

    // Lecture tolérante : les champs ajoutés plus tard ne cassent pas les anciennes données.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        facilityID = try c.decode(UUID.self, forKey: .facilityID)
        offer = try c.decodeIfPresent(OfferKind.self, forKey: .offer) ?? .monthly
        formula = try c.decodeIfPresent(ErgoFormula.self, forKey: .formula) ?? .full
        monthlyPrice = try c.decodeIfPresent(Double.self, forKey: .monthlyPrice) ?? 350
        commitmentMonths = try c.decodeIfPresent(Int.self, forKey: .commitmentMonths) ?? 12
        includedErgos = try c.decodeIfPresent(Int.self, forKey: .includedErgos) ?? 10
        extraErgoPrice = try c.decodeIfPresent(Double.self, forKey: .extraErgoPrice) ?? 15
        monthlyIncludes = try c.decodeIfPresent([String: Bool].self, forKey: .monthlyIncludes) ?? [:]
        monthlyNote = try c.decodeIfPresent(String.self, forKey: .monthlyNote) ?? ""
        contract12 = try c.decodeIfPresent(Bool.self, forKey: .contract12) ?? false
        ergoPrices = try c.decodeIfPresent([String: ErgoPrice].self, forKey: .ergoPrices) ?? [:]
        days = try c.decodeIfPresent(Double.self, forKey: .days) ?? 1
        dayRate = try c.decodeIfPresent(Double.self, forKey: .dayRate)
        freeLines = try c.decodeIfPresent([FreeLine].self, forKey: .freeLines) ?? []
        boxOptions = try c.decodeIfPresent([BoxOption].self, forKey: .boxOptions) ?? BoxOption.defaults
        distanceKm = try c.decodeIfPresent(Double.self, forKey: .distanceKm) ?? 0
        discountInPercent = try c.decodeIfPresent(Bool.self, forKey: .discountInPercent) ?? true
        discountValue = try c.decodeIfPresent(Double.self, forKey: .discountValue) ?? 0
        qontoClientID = try c.decodeIfPresent(String.self, forKey: .qontoClientID)
        qontoClientName = try c.decodeIfPresent(String.self, forKey: .qontoClientName)
        quoteID = try c.decodeIfPresent(String.self, forKey: .quoteID)
        quoteNumber = try c.decodeIfPresent(String.self, forKey: .quoteNumber)
        quoteURL = try c.decodeIfPresent(String.self, forKey: .quoteURL)
        invoices = try c.decodeIfPresent([InvoiceRef].self, forKey: .invoices) ?? []
        records = try c.decodeIfPresent([BillingRecord].self, forKey: .records) ?? []
        ergoCounts = try c.decodeIfPresent([String: Int].self, forKey: .ergoCounts) ?? [:]
        ergoCountsReady = try c.decodeIfPresent(Bool.self, forKey: .ergoCountsReady) ?? false
        autoDiscount = try c.decodeIfPresent(Bool.self, forKey: .autoDiscount) ?? true
        travelOverride = try c.decodeIfPresent(Double.self, forKey: .travelOverride)
        fuelEnabled = try c.decodeIfPresent(Bool.self, forKey: .fuelEnabled) ?? false
        fuelPrice = try c.decodeIfPresent(Double.self, forKey: .fuelPrice) ?? 0
        fuelConsumption = try c.decodeIfPresent(Double.self, forKey: .fuelConsumption) ?? 0
        pendingLines = try c.decodeIfPresent([FreeLine].self, forKey: .pendingLines) ?? []
        pastQuotes = try c.decodeIfPresent([QuoteRef].self, forKey: .pastQuotes) ?? []
        windows = (try? c.decodeIfPresent(WindowsBilling.self, forKey: .windows)) ?? WindowsBilling()
        // Les anciennes fiches avec un montant de remise gardent leur remise active.
        discountEnabled = try c.decodeIfPresent(Bool.self, forKey: .discountEnabled) ?? (discountValue > 0)
        fuelSeparateLine = try c.decodeIfPresent(Bool.self, forKey: .fuelSeparateLine) ?? true
        customHeader = try c.decodeIfPresent(String.self, forKey: .customHeader) ?? ""
        // Nouvelles options de la box ajoutées dans une version future.
        for option in BoxOption.defaults where !boxOptions.contains(where: { $0.id == option.id }) { boxOptions.append(option) }
    }

    private enum CodingKeys: String, CodingKey {
        case facilityID, offer, formula, monthlyPrice, commitmentMonths, includedErgos, extraErgoPrice, monthlyIncludes, monthlyNote
        case contract12, ergoPrices, days, dayRate, freeLines, boxOptions, distanceKm, discountInPercent, discountValue
        case qontoClientID, qontoClientName, quoteID, quoteNumber, quoteURL, invoices, records, ergoCounts, ergoCountsReady, autoDiscount, travelOverride, fuelEnabled, fuelPrice, fuelConsumption, pendingLines, pastQuotes, windows, discountEnabled, fuelSeparateLine, customHeader
    }
}

enum MonthlyInclude: String, CaseIterable, Identifiable {
    case visit = "1 passage par mois, hors créneaux de cours"
    case rotation = "Rotation du matériel : barres et disques, haltères et ballons, accessoires"
    case report = "Rapport d’intervention avec photos après chaque passage"
    var id: String { rawValue }
    var key: String {
        switch self { case .visit: return "visit"; case .rotation: return "rotation"; case .report: return "report" }
    }
}

enum BillingStorage {
    private static let key = "gymrenov.billing.v1"
    static func loadAll() -> [ClientBilling] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([ClientBilling].self, from: data)) ?? []
    }
    static func saveAll(_ items: [ClientBilling]) {
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(items) { UserDefaults.standard.set(data, forKey: key) }
    }
    static func load(_ facilityID: UUID) -> ClientBilling {
        loadAll().first { $0.facilityID == facilityID } ?? ClientBilling(facilityID: facilityID)
    }
    static func save(_ billing: ClientBilling) {
        var all = loadAll()
        if let index = all.firstIndex(where: { $0.facilityID == billing.facilityID }) { all[index] = billing } else { all.append(billing) }
        saveAll(all)
    }
    static func delete(facilityID: UUID) { saveAll(loadAll().filter { $0.facilityID != facilityID }) }
}

// MARK: - Catalogue des ergos (mêmes modèles et prix que l'appli sur Claude)

struct ErgoModel: Identifiable {
    let id: String
    let family: String
    let name: String
    let cleaning: Double
    let full: Double

    static let catalog: [ErgoModel] = [
        ErgoModel(id: "c2row", family: "Rameurs", name: "Rameur Concept2 (RowErg / anciens)", cleaning: 14, full: 19),
        ErgoModel(id: "echorow", family: "Rameurs", name: "Rameur Rogue Echo Rower", cleaning: 16, full: 22),
        ErgoModel(id: "arow", family: "Rameurs", name: "Rameur AssaultRower", cleaning: 16, full: 22),
        ErgoModel(id: "ski", family: "SkiErg", name: "SkiErg Concept2", cleaning: 15, full: 21),
        ErgoModel(id: "echoski", family: "SkiErg", name: "SkiErg Rogue Echo SKI", cleaning: 17, full: 24),
        ErgoModel(id: "bike", family: "Vélos", name: "Vélo Concept2 (BikeErg)", cleaning: 13, full: 18),
        ErgoModel(id: "echobike", family: "Vélos", name: "Vélo Rogue Echo Bike", cleaning: 15, full: 20),
        ErgoModel(id: "abike", family: "Vélos", name: "Vélo AssaultBike", cleaning: 15, full: 21),
        ErgoModel(id: "arun", family: "Autres ergos", name: "Tapis AssaultRunner", cleaning: 20, full: 29),
        ErgoModel(id: "str", family: "Autres ergos", name: "Concept2 StrengthErg", cleaning: 15, full: 22)
    ]
    static let families = ["Rameurs", "SkiErg", "Vélos", "Autres ergos"]
    static func model(_ id: String) -> ErgoModel? { catalog.first { $0.id == id } }

    /// Retrouve le modèle du catalogue à partir de la marque et du modèle saisis dans la fiche client.
    static func match(_ label: String) -> String {
        let name = label.lowercased()
        let has = { (word: String) in name.contains(word) }
        if has("runner") { return "arun" }
        if has("strength") { return "str" }
        if has("row") || has("rameur") { return has("echo") ? "echorow" : has("assault") ? "arow" : "c2row" }
        if has("ski") { return has("echo") ? "echoski" : "ski" }
        if has("echo") { return "echobike" }
        if has("assault") || has("airbike") || has("air bike") { return "abike" }
        return "bike"
    }
}

// MARK: - Calcul

struct ErgoGroup: Identifiable {
    let id: String
    let label: String
    let count: Int
}

/// D'où vient une ligne du récapitulatif : sert à la retirer d'un geste.
enum LineSource: Equatable {
    case fixed, monthly, ergo(String), extraErgos, dayRate, box(String), free(UUID), travel, fuel, windowOption(String)
}

struct BillingLine: Identifiable {
    let id = UUID()
    var title: String
    var detail: String
    var quantity: Double
    var unitHT: Double
    var unit: String
    /// Remise de la ligne (0,05 = −5 %), affichée par Qonto sur la ligne.
    var discount: Double = 0
    var source: LineSource = .fixed
    var total: Double { (quantity * unitHT * (1 - discount) * 100).rounded() / 100 }
    var isIncluded: Bool { unitHT == 0 }
}

struct BillingTotals {
    var lines: [BillingLine] = []
    var subtotal: Double = 0
    var discount: Double = 0
    var discountLabel = ""
    var ht: Double = 0
    var vat: Double = 0
    var ttc: Double = 0
    var issues: [String] = []
    var isEmpty: Bool { lines.isEmpty }
}

enum BillingCalculator {
    static func round2(_ value: Double) -> Double { (value * 100).rounded() / 100 }

    static func ergoGroups(_ assets: [ClientAsset]) -> [ErgoGroup] {
        var groups: [String: (label: String, count: Int)] = [:]
        for asset in assets where asset.category == .erg {
            let model = [asset.brand, asset.model].filter { !$0.isEmpty }.joined(separator: " ")
            let label = model.isEmpty ? asset.name : model
            let key = label.lowercased()
            var current = groups[key] ?? (label: label, count: 0)
            current.count += max(1, asset.quantity)
            groups[key] = current
        }
        return groups.map { ErgoGroup(id: $0.key, label: $0.value.label, count: $0.value.count) }
            .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
    }

    /// Prix de départ du barème GymRénov (HT), modifiables dans l'écran.
    static func defaultPrice(for label: String) -> ErgoPrice {
        let name = label.lowercased()
        let has = { (word: String) in name.contains(word) }
        if has("runner") { return ErgoPrice(cleaning: 20, full: 29) }
        if has("strength") { return ErgoPrice(cleaning: 15, full: 22) }
        if has("row") || has("rameur") {
            return (has("echo") || has("assault")) ? ErgoPrice(cleaning: 16, full: 22) : ErgoPrice(cleaning: 14, full: 19)
        }
        if has("ski") { return has("echo") ? ErgoPrice(cleaning: 17, full: 24) : ErgoPrice(cleaning: 15, full: 21) }
        if has("echo") { return ErgoPrice(cleaning: 15, full: 20) }
        if has("assault") || has("airbike") || has("air bike") { return ErgoPrice(cleaning: 15, full: 21) }
        if has("bike") || has("vélo") || has("velo") { return ErgoPrice(cleaning: 13, full: 18) }
        return ErgoPrice(cleaning: 15, full: 20)
    }

    static func price(_ group: ErgoGroup, in billing: ClientBilling) -> Double {
        let base = ErgoModel.model(group.id).map { ErgoPrice(cleaning: $0.cleaning, full: $0.full) } ?? defaultPrice(for: group.label)
        let price = billing.ergoPrices[group.id] ?? base
        return billing.formula == .full ? price.full : price.cleaning
    }

    /// Ergos du devis, modèle par modèle (quantités choisies avec + et −).
    static func groups(for billing: ClientBilling) -> [ErgoGroup] {
        ErgoModel.catalog.compactMap { model in
            let count = billing.ergoCounts[model.id] ?? 0
            return count > 0 ? ErgoGroup(id: model.id, label: model.name, count: count) : nil
        }
    }

    /// Quantités par modèle tirées du tableau des ergos de la fiche client.
    static func countsFromInventory(_ assets: [ClientAsset]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for group in ergoGroups(assets) { counts[ErgoModel.match(group.label), default: 0] += group.count }
        return counts
    }

    static func compute(_ billing: ClientBilling, groups: [ErgoGroup], vatRate: Double) -> BillingTotals {
        var totals = BillingTotals()
        var lines: [BillingLine] = []
        let ergoCount = groups.reduce(0) { $0 + $1.count }
        let km = max(0, billing.distanceKm)
        let formula = billing.formula.rawValue

        switch billing.offer {
        case .monthly:
            if billing.monthlyPrice > 0 {
                let includes = MonthlyInclude.allCases.filter { billing.monthlyIncludes[$0.key] == true }.map(\.rawValue)
                    + (billing.monthlyNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? [] : [billing.monthlyNote])
                lines.append(BillingLine(title: "Abonnement entretien mensuel",
                                         detail: includes.isEmpty ? "Détail des prestations ci-dessous." : "Inclus : " + includes.joined(separator: ", ") + ". Détail ci-dessous.",
                                         quantity: 1, unitHT: billing.monthlyPrice, unit: "month", source: .monthly))
                for group in groups {
                    lines.append(BillingLine(title: "\(group.label) : \(formula)", detail: "Compris dans l’abonnement.", quantity: Double(group.count), unitHT: 0, unit: "unit", source: .ergo(group.id)))
                }
                let extra = max(0, ergoCount - billing.includedErgos)
                if extra > 0 && billing.extraErgoPrice > 0 {
                    lines.append(BillingLine(title: "Ergos au-delà des \(billing.includedErgos) inclus", detail: "Nettoyage mensuel des ergos supplémentaires.", quantity: Double(extra), unitHT: billing.extraErgoPrice, unit: "unit", source: .extraErgos))
                }
            }
        case .ergo:
            let volume: Double = !billing.autoDiscount ? 0 : ergoCount >= 20 ? 15 : ergoCount >= 10 ? 10 : ergoCount >= 4 ? 5 : 0
            let factor = (1 - volume / 100) * (billing.contract12 ? 0.95 : 1)
            let why = [volume > 0 ? "remise volume −\(Int(volume)) %" : nil, billing.contract12 ? "contrat 12 mois −5 %" : nil].compactMap { $0 }.joined(separator: " + ")
            for group in groups {
                let base = price(group, in: billing)
                // Prix de base sur la ligne, remise affichée à côté par Qonto.
                lines.append(BillingLine(title: "\(group.label) : \(formula)",
                                         detail: why.isEmpty ? "" : "Remise appliquée : \(why).",
                                         quantity: Double(group.count), unitHT: base, unit: "unit",
                                         discount: (1 - factor) > 0.0001 ? (1 - factor) : 0, source: .ergo(group.id)))
            }
        case .days:
            if let rate = billing.dayRate, rate > 0, billing.days > 0 {
                lines.append(BillingLine(title: "Journée de nettoyage sur site", detail: "Intervention sur place, journée complète.", quantity: billing.days, unitHT: rate, unit: "day", source: .dayRate))
            }
            for group in groups {
                lines.append(BillingLine(title: "\(group.label) : \(formula)", detail: "", quantity: Double(group.count), unitHT: price(group, in: billing), unit: "unit", source: .ergo(group.id)))
            }
        }

        // Entretien de la box (toutes offres). Prix 0 = compris, prix vide = à compléter.
        for option in billing.boxOptions where option.enabled {
            guard let price = option.price else { totals.issues.append("\(option.label) : prix manquant"); continue }
            let qtyText = option.quantity.formatted(.number.precision(.fractionLength(0...2)))
            if price == 0 {
                let title = option.unit == .squareMeter && option.quantity > 0 ? "\(option.label) (\(qtyText) m²)"
                    : option.unit == .piece && option.quantity > 0 ? "\(option.label) (\(qtyText))" : option.label
                lines.append(BillingLine(title: title, detail: billing.offer == .monthly ? "Compris dans l’abonnement." : "Inclus, sans supplément.", quantity: 1, unitHT: 0, unit: "unit", source: .box(option.id)))
                continue
            }
            let quantity = option.unit == .flat ? 1 : option.quantity
            guard quantity > 0 else { totals.issues.append("\(option.label) : \(option.unit == .squareMeter ? "surface" : "nombre") manquant"); continue }
            lines.append(BillingLine(title: option.unit == .squareMeter ? "\(option.label) (m²)" : option.label,
                                     detail: billing.offer == .monthly ? "Chaque mois." : "",
                                     quantity: quantity, unitHT: price, unit: option.unit == .squareMeter ? "square_meter" : "unit", source: .box(option.id)))
        }

        // Lignes personnalisées (toutes offres). Prix 0 = inclus.
        for line in billing.freeLines where !line.label.trimmingCharacters(in: .whitespaces).isEmpty && line.quantity > 0 && line.price >= 0 {
            let note = line.detail?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            lines.append(BillingLine(title: line.label, detail: !note.isEmpty ? note : line.price == 0 ? "Inclus, sans supplément." : "",
                                     quantity: line.quantity, unitHT: line.price, unit: "unit", source: .free(line.id)))
        }

        // Déplacement : compris jusqu'à 30 km (dès 4 machines en pack ergo), puis 0,40 € HT/km aller-retour.
        if !lines.isEmpty, let manual = billing.travelOverride {
            if manual > 0 { lines.append(BillingLine(title: "Déplacement", detail: "Frais de déplacement.", quantity: 1, unitHT: round2(manual), unit: "unit", source: .travel)) }
        } else if !lines.isEmpty {
            if km > 30 {
                lines.append(BillingLine(title: "Déplacement : \(Int(((km - 30) * 2).rounded())) km au-delà de 30 km × 0,40 €", detail: "Frais de déplacement.", quantity: 1, unitHT: round2((km - 30) * 2 * 0.40), unit: "unit", source: .travel))
            } else if billing.offer == .ergo && ergoCount < 4 {
                lines.append(BillingLine(title: km <= 15 ? "Déplacement zone 1 (0 à 15 km)" : "Déplacement zone 2 (15 à 30 km)", detail: "Frais de déplacement.", quantity: 1, unitHT: km <= 15 ? 12.5 : 20, unit: "unit", source: .travel))
            }
        }

        // Frais de carburant : kilomètres aller-retour × consommation × prix du gasoil.
        if !lines.isEmpty, let fuel = fuelCost(billing), !billing.fuelSeparateLine {
            // Carburant compris dans le déplacement : pas de ligne « carburant » visible.
            if let index = lines.lastIndex(where: { $0.source == .travel }) {
                lines[index].unitHT = round2(lines[index].unitHT + fuel.cost)
                lines[index].detail = "Frais de déplacement, carburant compris."
            } else {
                lines.append(BillingLine(title: "Déplacement", detail: "Frais de déplacement, carburant compris.",
                                         quantity: 1, unitHT: fuel.cost, unit: "unit", source: .fuel))
            }
        } else if !lines.isEmpty, let fuel = fuelCost(billing) {
            lines.append(BillingLine(title: "Frais de carburant (\(Int(fuel.km.rounded())) km aller-retour)",
                                     detail: "Gasoil \(billing.fuelPrice.formatted(.number.precision(.fractionLength(0...3)))) €/L, consommation \(billing.fuelConsumption.formatted(.number.precision(.fractionLength(0...1)))) L/100 km.",
                                     quantity: 1, unitHT: fuel.cost, unit: "unit", source: .fuel))
        }

        totals.lines = lines
        totals.subtotal = round2(lines.reduce(0) { $0 + $1.total })
        if billing.discountEnabled && billing.discountValue > 0 && totals.subtotal > 0 {
            if billing.discountInPercent {
                let percent = min(billing.discountValue, 100)
                totals.discount = round2(totals.subtotal * percent / 100)
                totals.discountLabel = "Remise commerciale (−\(percent.formatted(.number.precision(.fractionLength(0...2)))) %)"
            } else {
                totals.discount = round2(min(billing.discountValue, totals.subtotal))
                totals.discountLabel = "Remise commerciale (−\(totals.discount.formatted(.currency(code: "EUR"))) HT)"
            }
        }
        totals.ht = round2(totals.subtotal - totals.discount)
        totals.vat = round2(totals.ht * vatRate)
        totals.ttc = round2(totals.ht + totals.vat)
        return totals
    }

    static func fuelCost(_ billing: ClientBilling, includeDisabled: Bool = false) -> (km: Double, cost: Double)? {
        guard billing.fuelEnabled || includeDisabled, billing.distanceKm > 0, billing.fuelPrice > 0, billing.fuelConsumption > 0 else { return nil }
        let km = billing.distanceKm * 2
        return (km, round2(km * billing.fuelConsumption / 100 * billing.fuelPrice))
    }

    // Lignes au format Qonto
    static func qontoItems(_ lines: [BillingLine], vatRate: Double, monthSuffix: String? = nil) -> [[String: Any]] {
        lines.map { line in
            var title = line.title
            if let monthSuffix, line.unit == "month" { title += " : \(monthSuffix)" }
            var item: [String: Any] = [
                "title": String(title.prefix(120)),
                "quantity": decimal(line.quantity),
                "unit": line.unit,
                "unit_price": ["value": String(format: "%.2f", line.unitHT), "currency": "EUR"],
                "vat_rate": decimal(vatRate),
                "currency": "EUR"
            ]
            if !line.detail.isEmpty { item["description"] = String(line.detail.prefix(300)) }
            if line.discount > 0 { item["discount"] = ["type": "percentage", "value": String(format: "%.4f", line.discount)] }
            if vatRate == 0 { item["vat_exemption_reason"] = "S293B" }
            return item
        }
    }

    static func isoDay(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// Message clair quand Qonto refuse de modifier un devis déjà accepté, refusé ou annulé.
    static func quoteUpdateHint(_ error: Error) -> String {
        let text = error.localizedDescription
        let lower = text.lowercased()
        if lower.contains("status") || lower.contains("approved") || lower.contains("declined") || lower.contains("canceled") || lower.contains("code 422") || lower.contains("code 400") {
            return text + " — Un devis déjà accepté, refusé ou annulé dans Qonto ne peut plus être modifié : utilise « Nouveau devis »."
        }
        return text
    }

    static func decimal(_ value: Double) -> String {
        let text = String(format: "%.4f", value)
        var trimmed = text
        while trimmed.hasSuffix("0") { trimmed.removeLast() }
        if trimmed.hasSuffix(".") { trimmed.removeLast() }
        return trimmed.isEmpty ? "0" : trimmed
    }

    static func discountPayload(_ billing: ClientBilling, totals: BillingTotals, forInvoice: Bool) -> [String: Any]? {
        guard totals.discount > 0 else { return nil }
        if billing.discountInPercent {
            return ["type": "percentage", "value": String(format: "%.4f", min(billing.discountValue, 100) / 100)]
        }
        return ["type": forInvoice ? "absolute" : "amount", "value": String(format: "%.2f", totals.discount)]
    }

    static func header(_ billing: ClientBilling) -> String {
        let custom = billing.customHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        switch billing.offer {
        case .monthly:
            let includes = MonthlyInclude.allCases.filter { billing.monthlyIncludes[$0.key] == true }.map(\.rawValue)
            return "Abonnement mensuel d’entretien, engagement \(billing.commitmentMonths) mois."
                + (includes.isEmpty ? "" : " Compris chaque mois : " + includes.joined(separator: " ; ") + ".")
                + " Montants indiqués par mois."
        case .ergo: return "Pack ergo, formule \(billing.formula.rawValue)."
        case .days: return "Pack jours : nettoyage sur site, chiffré sur devis."
        }
    }

    static func terms(_ billing: ClientBilling, vatRate: Double) -> String {
        var text = "Prix valables pour du matériel en état d’usage normal ; un appareil très encrassé ou rouillé est chiffré avant intervention. Non inclus : démontage, pièces et réparation ; pièces facturées au prix fournisseur, sur devis accepté. Devis valable 30 jours."
        if billing.offer == .monthly { text += " Facturation mensuelle, engagement \(billing.commitmentMonths) mois." }
        if vatRate == 0 { text += " TVA non applicable, art. 293 B du CGI." }
        return text
    }
}

// MARK: - Écran Offre, devis et factures

struct ClientBillingView: View {
    @EnvironmentObject private var business: BusinessStore
    @AppStorage("billing.vatRate") private var vatRate = 0.2
    @AppStorage("fuel.price") private var defaultFuelPrice = 1.80
    @AppStorage("fuel.consumption") private var defaultConsumption = 7.0
    @State private var computingDistance = false
    private var baseAddress: String { SecretAddress.value }
    let facilityID: UUID
    @ObservedObject var model: BillingModel
    var mode: BillingMode = .all
    /// Ouvre l'étape Devis pour modifier les lignes (fourni par la fiche client).
    var onEditQuote: () -> Void = {}
    @State private var busy = false
    @State private var message: String?
    @State private var messageIsError = false
    @State private var searching = false
    @State private var creatingClient = false
    @State private var confirmDeleteQuote = false
    @State private var confirmNewQuote = false
    @State private var quoteToOpen: QontoQuoteSummary?
    @State private var invoiceToDelete: InvoiceRef?
    @State private var invoiceMonth = Date()
    @State private var sendTo = ""

    private var billing: ClientBilling {
        get { model.billing }
        nonmutating set { model.billing = newValue }
    }

    private var facility: Facility? { business.facility(facilityID) }
    private var groups: [ErgoGroup] { BillingCalculator.groups(for: billing) }
    private var inventoryCounts: [String: Int] { BillingCalculator.countsFromInventory(business.assets.filter { $0.facilityID == facilityID }) }
    private var totals: BillingTotals { BillingCalculator.compute(billing, groups: groups, vatRate: vatRate) }
    private var perMonth: String { billing.offer == .monthly ? " par mois" : "" }

    var body: some View {
        Form {
            if mode != .send {
                currentQuoteSection
                if mode == .quote { qontoQuotesList }
                offerSection
                switch billing.offer {
                case .monthly: monthlySection
                case .ergo: EmptyView()
                case .days: daysSection
                }
                ergoSection
                boxSection
                customSection
                optionsSection
                summarySection
            }
            if mode != .quote {
                documentsSection
                qontoQuoteSection
                qontoQuotesList
                invoiceSection
                historySection
            }
        }
        .task {
            if mode != .quote, billing.invoices.contains(where: { $0.status != "paid" && $0.status != "canceled" }) {
                billing = await BillingSync.refresh(billing)
            }
        }
        .onAppear {
            if sendTo.isEmpty { sendTo = facility?.email ?? "" }
            if billing.distanceKm == 0, !baseAddress.isEmpty, !(facility?.address ?? "").isEmpty {
                Task { await computeDistance(silent: true) }
            }
            if !billing.ergoCountsReady {
                var updated = billing
                updated.ergoCounts = inventoryCounts
                updated.ergoCountsReady = true
                billing = updated
            }
        }
        .sheet(isPresented: $searching) { QontoClientSearchSheet(initialName: facility?.name ?? "") { client in link(client) } }
        .sheet(isPresented: $creatingClient) {
            QontoClientCreateSheet(facility: facility) { id, name in
                billing.qontoClientID = id; billing.qontoClientName = name
                addRecord("client", "Client « \(name) » créé dans Qonto")
                show("Client enregistré dans Qonto.")
            }
        }
        .confirmationDialog("Supprimer définitivement ce devis dans Qonto ?", isPresented: $confirmDeleteQuote, titleVisibility: .visible) {
            Button("Supprimer le devis", role: .destructive) { Task { await deleteQuote() } }
        }
        .confirmationDialog("Nouveau devis pour ce client", isPresented: $confirmNewQuote, titleVisibility: .visible) {
            Button("Nouveau devis vierge") { startNewQuote(blank: true) }
            Button("Nouveau devis en partant de celui-ci") { startNewQuote(blank: false) }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(billing.quoteID == nil ? "Le contenu actuel sera remplacé." : "Le devis \(billing.quoteNumber ?? "") reste dans Qonto et dans « Devis précédents ». Le nouveau devis sera créé dans Qonto quand tu appuieras sur « Créer le devis dans Qonto ».")
        }
        .confirmationDialog("Ouvrir ce devis pour le modifier ?", isPresented: Binding(get: { quoteToOpen != nil }, set: { if !$0 { quoteToOpen = nil } }), titleVisibility: .visible, presenting: quoteToOpen) { quote in
            Button("Ouvrir le devis \(quote.number)") { Task { await open(quote) } }
            Button("Annuler", role: .cancel) {}
        } message: { quote in
            Text(quote.isEditable
                 ? "Ses lignes, sa remise et ses options remplacent le contenu de l’étape Devis. Le devis en cours est rangé dans la liste. Après tes changements, « Mettre à jour le devis » corrige ce même devis dans Qonto."
                 : "Ce devis est \(quote.statusLabel.lowercased()) dans Qonto : Qonto interdit de le modifier. Son contenu est chargé pour que tu crées un nouveau devis corrigé.")
        }
        .confirmationDialog("Supprimer ce brouillon de facture dans Qonto ?", isPresented: Binding(get: { invoiceToDelete != nil }, set: { if !$0 { invoiceToDelete = nil } }), titleVisibility: .visible) {
            Button("Supprimer le brouillon", role: .destructive) { if let invoice = invoiceToDelete { Task { await deleteInvoice(invoice) } } }
        }
    }

    // MARK: Sections

    private var currentQuoteSection: some View {
        Section {
            if let number = billing.quoteNumber, billing.quoteID != nil {
                LabeledContent("Devis en cours", value: number.isEmpty ? "dans Qonto" : number)
                Text("Tes modifications ici partent dans Qonto avec « Mettre à jour le devis » (étape Envoi).")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                LabeledContent("Devis en cours", value: "nouveau, pas encore dans Qonto")
            }
            Button { confirmNewQuote = true } label: { Label("Nouveau devis", systemImage: "doc.badge.plus") }
            if let message { Text(message).font(.subheadline).foregroundStyle(messageIsError ? Color.red : Color.green) }
        } header: { Text("Devis") }
    }

    private var qontoQuotesList: some View {
        QontoQuotesSection(title: "Tous les devis de ce client",
                           clientID: billing.qontoClientID,
                           currentID: billing.quoteID,
                           localQuotes: billing.pastQuotes.filter { $0.source == nil },
                           windowsIDs: Set(billing.pastQuotes.filter { $0.source == "vitres" }.map(\.id) + [billing.windows.quoteID].compactMap { $0 }),
                           onOpen: { quote in quoteToOpen = quote },
                           onDeleted: { id in
                               var updated = billing
                               updated.pastQuotes.removeAll { $0.id == id }
                               if updated.quoteID == id { updated.quoteID = nil; updated.quoteNumber = nil; updated.quoteURL = nil }
                               billing = updated
                               addRecord("devis", "Devis supprimé de Qonto")
                           })
    }

    private var offerSection: some View {
        Section {
            Picker("Offre", selection: $model.billing.offer) {
                ForEach(OfferKind.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(billing.offer.hint).font(.caption).foregroundStyle(.secondary)
            Picker("Formule", selection: $model.billing.formula) {
                ForEach(ErgoFormula.allCases) { Text($0.rawValue).tag($0) }
            }
        } header: { Text("Offre") }
    }

    private var monthlySection: some View {
        Section {
            amountField("Forfait par mois HT", value: $model.billing.monthlyPrice)
            Stepper("Engagement : \(billing.commitmentMonths) mois", value: $model.billing.commitmentMonths, in: 1...36)
            Stepper("Ergos inclus : \(billing.includedErgos)", value: $model.billing.includedErgos, in: 0...100)
            amountField("Par ergo en plus, HT/mois", value: $model.billing.extraErgoPrice)
            ForEach(MonthlyInclude.allCases) { include in
                Toggle(include.rawValue, isOn: Binding(
                    get: { billing.monthlyIncludes[include.key] == true },
                    set: { billing.monthlyIncludes[include.key] = $0 }))
                .font(.subheadline)
            }
            TextField("Autres prestations comprises (texte libre)", text: $model.billing.monthlyNote, axis: .vertical)
        } header: { Text("Abonnement mensuel") } footer: {
            Text("Chaque ergo de la fiche et chaque option de la box apparaissent sur leur propre ligne dans le devis.")
        }
    }

    private var daysSection: some View {
        Section {
            HStack {
                Text("Jours sur place")
                Spacer()
                TextField("1", value: $model.billing.days, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
            }
            HStack {
                Text("Prix d’une journée HT")
                Spacer()
                TextField("À définir", text: optionalAmount($model.billing.dayRate)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 100)
            }
        } header: { Text("Pack jours") }
    }

    private var customSection: some View {
        Section {
            ForEach($model.billing.freeLines) { $line in
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Désignation (ex. : nettoyage vestiaires)", text: $line.label)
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
                            billing.freeLines.removeAll { $0.id == id }
                        } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Retirer cette ligne")
                    }
                }
            }
            .onDelete { billing.freeLines.remove(atOffsets: $0) }
            Button { billing.freeLines.append(FreeLine()) } label: { Label("Ajouter une ligne", systemImage: "plus.circle") }
        } header: { Text("Lignes personnalisées") } footer: {
            Text("Écris ce que tu veux, avec ta quantité et ton prix HT. Prix à 0 = « inclus ». Touche la corbeille (ou glisse la ligne vers la gauche) pour la retirer.")
        }
    }

    private var ergoSection: some View {
        Section {
            ForEach(ErgoModel.families, id: \.self) { family in
                Text(family).font(.subheadline.bold()).foregroundStyle(GymStyle.orange)
                ForEach(ErgoModel.catalog.filter { $0.family == family }) { item in
                    ergoRow(item)
                }
            }
            Button {
                billing.ergoCounts = inventoryCounts
            } label: { Label("Reprendre les ergos de la fiche client", systemImage: "arrow.down.doc") }
            if billing.offer == .ergo {
                Toggle("Contrat d’entretien 12 mois (−5 %)", isOn: $model.billing.contract12)
            }
        } header: {
            Text("Ergos (Concept2, Rogue, Assault) · \(groups.reduce(0) { $0 + $1.count })")
        } footer: {
            Text(billing.offer == .ergo ? "Remise volume automatique : −5 % dès 4 machines, −10 % dès 10, −15 % dès 20. Prix HT modifiables."
                 : billing.offer == .monthly ? "Chaque modèle coché apparaît sur sa propre ligne, compris dans l’abonnement."
                 : "Ajoutés au devis au prix de la formule choisie. Prix HT modifiables.")
        }
    }

    private func ergoRow(_ item: ErgoModel) -> some View {
        let count = billing.ergoCounts[item.id] ?? 0
        let group = ErgoGroup(id: item.id, label: item.name, count: count)
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.subheadline)
                if billing.offer == .monthly {
                    Text("compris").font(.caption).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 4) {
                        TextField("Prix", value: Binding(
                            get: { BillingCalculator.price(group, in: billing) },
                            set: { newValue in
                                var price = billing.ergoPrices[item.id] ?? ErgoPrice(cleaning: item.cleaning, full: item.full)
                                if billing.formula == .full { price.full = newValue } else { price.cleaning = newValue }
                                billing.ergoPrices[item.id] = price
                            }), format: .number)
                        .keyboardType(.decimalPad).frame(width: 52)
                        Text("€ HT").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Spacer()
            Stepper(value: Binding(
                get: { billing.ergoCounts[item.id] ?? 0 },
                set: { billing.ergoCounts[item.id] = max(0, $0) }), in: 0...99) {
                Text("\(count)").font(.headline.monospacedDigit()).frame(minWidth: 28, alignment: .trailing)
                    .foregroundStyle(count > 0 ? GymStyle.orange : Color.secondary)
            }
            .fixedSize()
        }
    }

    private var boxSection: some View {
        Section {
            ForEach($model.billing.boxOptions) { $option in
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
            Button("Nettoyage complet de la box (tout cocher)") {
                for index in billing.boxOptions.indices { billing.boxOptions[index].enabled = true }
            }
        } header: { Text("Entretien de la box") } footer: {
            Text("Mets 0 € si c’est déjà compris : l’option est écrite « inclus », sans supplément.")
        }
    }

    private var optionsSection: some View {
        Section {
            HStack {
                Text(baseAddress.isEmpty ? "Distance (km, aller)" : "Distance depuis ton départ (aller)")
                Spacer()
                TextField("0", value: $model.billing.distanceKm, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 60)
                Text("km")
            }
            Toggle("Remise commerciale", isOn: $model.billing.discountEnabled)
            if billing.discountEnabled {
                Picker("Remise", selection: $model.billing.discountInPercent) {
                    Text("En %").tag(true)
                    Text("En € HT").tag(false)
                }
                .pickerStyle(.segmented)
                HStack {
                    Text("Montant de la remise")
                    Spacer()
                    TextField("0", value: $model.billing.discountValue, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                    Text(billing.discountInPercent ? "%" : "€")
                }
            }
            if baseAddress.isEmpty {
                NavigationLink { QontoSettingsView() } label: {
                    Label("Indique ton adresse de départ pour calculer la distance", systemImage: "mappin.and.ellipse")
                }
            } else {
                Button { Task { await computeDistance(silent: false) } } label: {
                    HStack {
                        Label("Calculer la distance avec Plans", systemImage: "car.fill")
                        if computingDistance { Spacer(); ProgressView() }
                    }
                }
                .disabled(computingDistance || (facility?.address ?? "").trimmingCharacters(in: .whitespaces).isEmpty)
            }
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Ajouter les frais de carburant au devis", isOn: Binding(
                    get: { billing.fuelEnabled },
                    set: { enabled in
                        var updated = billing
                        if enabled {
                            if updated.fuelPrice == 0 { updated.fuelPrice = defaultFuelPrice }
                            if updated.fuelConsumption == 0 { updated.fuelConsumption = defaultConsumption }
                        }
                        updated.fuelEnabled = enabled
                        billing = updated
                    }))
                HStack {
                    Text("Prix du gasoil")
                    Spacer()
                    TextField("1,80", value: Binding(
                        get: { billing.fuelPrice == 0 ? defaultFuelPrice : billing.fuelPrice },
                        set: { billing.fuelPrice = $0; defaultFuelPrice = $0 }), format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70)
                    Text("€/L")
                }
                HStack {
                    Text("Consommation")
                    Spacer()
                    TextField("7", value: Binding(
                        get: { billing.fuelConsumption == 0 ? defaultConsumption : billing.fuelConsumption },
                        set: { billing.fuelConsumption = $0; defaultConsumption = $0 }), format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 60)
                    Text("L/100 km")
                }
                if billing.fuelEnabled {
                    Toggle("Afficher le carburant sur une ligne à part", isOn: $model.billing.fuelSeparateLine)
                    Text(billing.fuelSeparateLine ? "Le client voit la ligne « Frais de carburant »."
                         : "Le carburant est ajouté dans la ligne « Déplacement » : le client ne voit pas de ligne carburant.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text(fuelSummary).font(.subheadline.bold()).foregroundStyle(GymStyle.orange)
            }
            .padding(.vertical, 4)
            HStack {
                Text("Déplacement HT à la main")
                Spacer()
                TextField("Auto", text: optionalAmount($model.billing.travelOverride)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                Text("€")
            }
            if billing.offer == .ergo {
                Toggle("Remise volume automatique", isOn: $model.billing.autoDiscount)
            }
        } header: { Text("Déplacement et remise") } footer: {
            Text("Distance mesurée depuis ton point de départ (réglages). Déplacement : vide = calcul automatique (compris jusqu’à 30 km, dès 4 machines en pack ergo, puis 0,40 € HT par km aller-retour), 0 = offert, ou ton montant.")
        }
    }

    private var summarySection: some View {
        Section {
            if totals.isEmpty {
                Text("Le devis est vide : complète l’offre ci-dessus.").foregroundStyle(.secondary)
            }
            ForEach(totals.lines) { line in
                HStack(alignment: .top) {
                    Text((line.quantity == 1 ? line.title : "\(line.quantity.formatted(.number.precision(.fractionLength(0...2)))) × \(line.title)")
                         + (line.discount > 0 ? " (−\(BillingCalculator.decimal((line.discount * 100 * 100).rounded() / 100)) %)" : ""))
                        .font(.subheadline)
                    Spacer()
                    Text(line.isIncluded ? "inclus" : line.total.formatted(.currency(code: "EUR")))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(line.isIncluded ? Color.secondary : Color.primary)
                    if line.source != .fixed {
                        Button(role: .destructive) { remove(line.source) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Retirer cette ligne du devis")
                    }
                }
                .swipeActions {
                    if line.source != .fixed {
                        Button("Retirer", role: .destructive) { remove(line.source) }
                    }
                }
            }
            ForEach(totals.issues, id: \.self) { issue in
                Label("À compléter, non compté : \(issue)", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            }
            if totals.discount > 0 {
                HStack { Text(totals.discountLabel); Spacer(); Text("−" + totals.discount.formatted(.currency(code: "EUR"))) }
                    .foregroundStyle(GymStyle.orange)
            }
            if !totals.isEmpty {
                HStack { Text("Total HT\(perMonth)").bold(); Spacer(); Text(totals.ht.formatted(.currency(code: "EUR"))).bold() }
                HStack { Text(vatRate == 0 ? "TVA non applicable" : "TVA \(Int(vatRate * 100)) %"); Spacer(); Text(totals.vat.formatted(.currency(code: "EUR"))) }
                HStack { Text("Total TTC\(perMonth)").bold(); Spacer(); Text(totals.ttc.formatted(.currency(code: "EUR"))).bold().foregroundStyle(GymStyle.orange) }
                if billing.offer == .monthly {
                    HStack { Text("Sur \(billing.commitmentMonths) mois"); Spacer(); Text((totals.ht * Double(billing.commitmentMonths)).formatted(.currency(code: "EUR")) + " HT") }
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            TextField("En-tête du devis (vide = texte automatique)", text: $model.billing.customHeader, axis: .vertical)
                .font(.caption)
        } header: { Text("Récapitulatif") } footer: {
            Text("Corbeille = retirer la ligne du devis (ergo remis à 0, option décochée, ligne supprimée…). Si le devis est déjà dans Qonto, appuie ensuite sur « Mettre à jour le devis » à l’étape Envoi.")
        }
    }

    private var documentsSection: some View {
        Section {
            NavigationLink { QuoteComposerView(initialClientID: facilityID) } label: {
                Label("Proposition PDF détaillée (grille tarifaire)", systemImage: "doc.richtext")
            }
            NavigationLink { ClientContractsView(facilityID: facilityID) } label: {
                Label("Contrat et annexe 1 (signatures)", systemImage: "signature")
            }
            NavigationLink { QontoSettingsView() } label: {
                Label("Banque Qonto (clé API et TVA)", systemImage: "building.columns")
            }
        } header: { Text("Documents") }
    }

    private var qontoQuoteSection: some View {
        Section {
            if !QontoKeychain.isConfigured {
                NavigationLink { QontoSettingsView() } label: { Label("Configurer la connexion Qonto", systemImage: "key") }
            }
            if let name = billing.qontoClientName, billing.qontoClientID != nil {
                LabeledContent("Client Qonto", value: name)
                Button("Changer de client Qonto") { searching = true }
            } else {
                Button { searching = true } label: { Label("Chercher ce client dans Qonto", systemImage: "magnifyingglass") }
                Button { creatingClient = true } label: { Label("Créer ce client dans Qonto", systemImage: "person.badge.plus") }
            }
            if let number = billing.quoteNumber, billing.quoteID != nil {
                LabeledContent("Devis Qonto", value: number)
                if let urlText = billing.quoteURL, let url = URL(string: urlText) {
                    Link(destination: url) { Label("Voir le devis", systemImage: "doc.text.magnifyingglass") }
                }
                Button { onEditQuote() } label: { Label("Modifier les lignes du devis", systemImage: "pencil") }
                Button { Task { await updateQuote() } } label: { Label("Mettre à jour le devis \(number) dans Qonto", systemImage: "arrow.triangle.2.circlepath") }
                TextField("E-mail du client", text: $sendTo).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                Button { Task { await sendQuote() } } label: { Label("Envoyer sans signature (par Qonto)", systemImage: "paperplane") }
                    .disabled(!sendTo.contains("@"))
                QontoSignatureButton(number: number) {
                    addRecord("envoi", "Devis \(number) ouvert dans Qonto pour signature électronique")
                }
                Button { confirmNewQuote = true } label: { Label("Nouveau devis", systemImage: "doc.badge.plus") }
                Button("Supprimer le devis dans Qonto", role: .destructive) { confirmDeleteQuote = true }
                Button("Ranger ce devis dans « Devis précédents »") {
                    var updated = billing
                    updated.archiveCurrentQuote(amountHT: totals.ht)
                    billing = updated
                    show("Devis rangé : tu peux créer un nouveau devis.")
                }
                .font(.caption)
            } else {
                Button { Task { await createQuote() } } label: { Label("Créer le devis dans Qonto", systemImage: "doc.badge.plus") }
                    .disabled(billing.qontoClientID == nil)
            }
            if busy { ProgressView() }
            if let message { Text(message).font(.subheadline).foregroundStyle(messageIsError ? Color.red : Color.green) }
        } header: { Text("Devis Qonto") }
        .disabled(busy)
    }

    private var invoiceSection: some View {
        Group {
            Section {
                PendingChargesEditor(model: model)
            } header: { Text("À facturer ce mois-ci") } footer: {
                Text("Piles, pièces ou déplacement utilisés pendant l’intervention : ajoutés à la prochaine facture seulement, puis la liste se vide.")
            }
            Section {
                if let visit = completedVisitWithoutInvoice {
                    Label("Intervention du \(visit.date.formatted(date: .abbreviated, time: .omitted)) terminée : la facture n’est pas encore faite.", systemImage: "exclamationmark.circle.fill")
                        .font(.subheadline).foregroundStyle(GymStyle.orange)
                }
                if billing.offer == .monthly {
                    DatePicker("Mois facturé", selection: $invoiceMonth, displayedComponents: .date)
                    Button { Task { await createInvoice() } } label: {
                        Label("Créer la facture de \(monthLabel(invoiceMonth))", systemImage: "eurosign.square")
                    }
                } else {
                    Button { Task { await createInvoice() } } label: { Label("Créer la facture depuis ce devis", systemImage: "eurosign.square") }
                }
                ForEach(Array(billing.invoices.filter { $0.source != "vitres" }.reversed())) { invoice in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Facture \(invoice.month ?? "") \(invoice.number)").font(.subheadline)
                                Text("Créée le \(invoice.date.formatted(date: .abbreviated, time: .omitted))" + (invoice.amountTTC.map { " · " + $0.formatted(.currency(code: "EUR")) + " TTC" } ?? ""))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(invoice.stateLabel).font(.caption.bold())
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(invoice.stateColor.opacity(0.18), in: Capsule())
                                .foregroundStyle(invoice.stateColor)
                        }
                        HStack(spacing: 16) {
                            if let text = invoice.url, let url = URL(string: text) { Link("Voir", destination: url).font(.caption) }
                            if invoice.isLate, let mail = reminderURL(invoice) {
                                Link(destination: mail) { Label("Relancer par e-mail", systemImage: "envelope") }.font(.caption)
                            }
                            Spacer()
                            if invoice.status == nil || invoice.status == "draft" {
                                Button(role: .destructive) { invoiceToDelete = invoice } label: { Image(systemName: "trash") }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                }
                if !billing.invoices.isEmpty {
                    Button { Task { await refreshStatuses() } } label: { Label("Actualiser les paiements depuis Qonto", systemImage: "arrow.clockwise") }
                }
            } header: { Text("Facture et paiements") } footer: {
                Text("La facture arrive en brouillon dans Qonto : vérifie-la puis valide-la dans Qonto. Ensuite, son statut (à payer, payée, en retard) s’affiche ici.")
            }
            .disabled(busy || billing.qontoClientID == nil)
        }
    }

    private func reminderURL(_ invoice: InvoiceRef) -> URL? {
        let email = sendTo.isEmpty ? (facility?.email ?? "") : sendTo
        guard !email.isEmpty else { return nil }
        let subject = "Relance facture \(invoice.number)"
        let amount = invoice.amountTTC.map { " d’un montant de \($0.formatted(.currency(code: "EUR"))) TTC" } ?? ""
        let due = invoice.dueDate.map { ", arrivée à échéance le \($0.formatted(date: .long, time: .omitted))" } ?? ""
        let body = "Bonjour,\n\nSauf erreur de notre part, la facture \(invoice.number)\(amount)\(due), reste à régler.\nMerci de procéder au virement dès que possible.\n\nBien cordialement,\nGymRénov"
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = email
        components.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        return components.url
    }

    private func refreshStatuses() async {
        busy = true
        defer { busy = false }
        billing = await BillingSync.refresh(billing)
        show("Paiements actualisés.")
    }

    private var historySection: some View {
        Section {
            if billing.records.isEmpty {
                Text("Les devis, factures et envois de ce client s’ajouteront ici.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(Array(billing.records.reversed())) { record in
                DisclosureGroup {
                    if let amount = record.amountHT { Text("Montant : \(amount.formatted(.currency(code: "EUR"))) HT").font(.caption) }
                    ForEach(record.lines, id: \.self) { Text($0).font(.caption) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(record.title).font(.subheadline)
                        Text(record.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        } header: { Text("Historique du client") }
    }

    // MARK: Aides

    private func amountField(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
            Text("€")
        }
    }

    private func optionalAmount(_ binding: Binding<Double?>) -> Binding<String> {
        Binding(
            get: { binding.wrappedValue.map { BillingCalculator.decimal($0) } ?? "" },
            set: { text in
                let cleaned = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
                binding.wrappedValue = cleaned.isEmpty ? nil : Double(cleaned)
            })
    }

    private var fuelSummary: String {
        guard billing.distanceKm > 0 else { return "Calcule d’abord la distance avec Plans (ou tape-la)." }
        var simulated = billing
        if simulated.fuelPrice == 0 { simulated.fuelPrice = defaultFuelPrice }
        if simulated.fuelConsumption == 0 { simulated.fuelConsumption = defaultConsumption }
        guard let fuel = BillingCalculator.fuelCost(simulated, includeDisabled: true) else { return "Indique le prix du gasoil et la consommation." }
        return "\(Int(fuel.km.rounded())) km aller-retour : \(fuel.cost.formatted(.currency(code: "EUR"))) de carburant" + (billing.fuelEnabled ? " (ajouté au devis)" : " (non ajouté)")
    }

    private func optionStatus(_ option: BoxOption) -> String {
        guard let price = option.price else { return "prix ?" }
        if price == 0 { return "inclus" }
        let quantity = option.unit == .flat ? 1 : option.quantity
        return quantity > 0 ? (quantity * price).formatted(.currency(code: "EUR")) : (option.unit == .squareMeter ? "m² ?" : "nombre ?")
    }

    private func monthLabel(_ date: Date) -> String { BillingCalculator.monthLabel(date) }

    private var completedVisitWithoutInvoice: PlannedVisit? {
        let gymInvoices = billing.invoices.filter { $0.source != "vitres" }
        let done = business.visits.filter { $0.facilityID == facilityID && $0.completedAt != nil }
            .sorted { ($0.completedAt ?? $0.date) > ($1.completedAt ?? $1.date) }
        guard let last = done.first, let completed = last.completedAt else { return nil }
        if billing.offer == .monthly {
            return gymInvoices.contains { $0.month == monthLabel(completed) } ? nil : last
        }
        let lastInvoice = gymInvoices.map(\.date).max() ?? .distantPast
        return completed > lastInvoice ? last : nil
    }

    private func show(_ text: String, error: Bool = false) { message = text; messageIsError = error }

    /// Distance routière (aller) entre ton point de départ et l'adresse du client, calculée avec Plans.
    private func computeDistance(silent: Bool) async {
        let destination = (facility?.address ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !baseAddress.isEmpty, !destination.isEmpty else { return }
        computingDistance = true
        defer { computingDistance = false }
        do {
            guard let from = try await CLGeocoder().geocodeAddressString(baseAddress).first?.location else {
                if !silent { show("Adresse de départ introuvable. Vérifie-la dans les réglages.", error: true) }
                return
            }
            guard let to = try await CLGeocoder().geocodeAddressString(destination).first?.location else {
                if !silent { show("Adresse du client introuvable. Vérifie-la dans la fiche.", error: true) }
                return
            }
            let request = MKDirections.Request()
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: from.coordinate))
            request.destination = MKMapItem(placemark: MKPlacemark(coordinate: to.coordinate))
            request.transportType = .automobile
            let response = try await MKDirections(request: request).calculate()
            guard let route = response.routes.first else { return }
            billing.distanceKm = (route.distance / 1000).rounded()
            if !silent { show("Distance calculée : \(Int(billing.distanceKm)) km (aller).") }
        } catch {
            if !silent { show("Calcul de distance impossible : \(error.localizedDescription)", error: true) }
        }
    }

    private func addRecord(_ kind: String, _ title: String, amount: Double? = nil, lines: [BillingLine] = []) {
        let summary = lines.map { line in
            "\(line.quantity.formatted(.number.precision(.fractionLength(0...2)))) × \(line.title) : " + (line.isIncluded ? "inclus" : line.total.formatted(.currency(code: "EUR")) + " HT")
        }
        billing.records.append(BillingRecord(kind: kind, title: title, amountHT: amount, lines: summary))
        if billing.records.count > 300 { billing.records.removeFirst(billing.records.count - 300) }
    }

    private func readyForQonto() -> BillingTotals? {
        let current = totals
        guard billing.qontoClientID != nil else { show("Lie d’abord ce client à Qonto.", error: true); return nil }
        guard !current.isEmpty else { show("Le devis est vide : complète l’offre.", error: true); return nil }
        guard current.issues.isEmpty else { show("Option cochée incomplète : " + current.issues.joined(separator: ", "), error: true); return nil }
        return current
    }

    private func quoteBody(_ current: BillingTotals) -> [String: Any] {
        let today = Date()
        let expiry = Calendar.current.date(byAdding: .day, value: 30, to: today) ?? today
        var body: [String: Any] = [
            "client_id": billing.qontoClientID ?? "",
            "currency": "EUR",
            "issue_date": isoDay(today),
            "expiry_date": isoDay(expiry),
            "header": BillingCalculator.header(billing),
            "footer": "GymRénov",
            "terms_and_conditions": BillingCalculator.terms(billing, vatRate: vatRate),
            "items": BillingCalculator.qontoItems(current.lines, vatRate: vatRate)
        ]
        if let discount = BillingCalculator.discountPayload(billing, totals: current, forInvoice: false) { body["discount"] = discount }
        return body
    }

    private func isoDay(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// Retire une ligne du récapitulatif en désactivant sa source.
    private func remove(_ source: LineSource) {
        var updated = billing
        switch source {
        case .monthly: updated.monthlyPrice = 0
        case .ergo(let id): updated.ergoCounts[id] = 0
        case .extraErgos: updated.extraErgoPrice = 0
        case .dayRate: updated.dayRate = nil
        case .box(let id):
            if let index = updated.boxOptions.firstIndex(where: { $0.id == id }) { updated.boxOptions[index].enabled = false }
        case .free(let id): updated.freeLines.removeAll { $0.id == id }
        case .travel: updated.travelOverride = 0
        case .fuel: updated.fuelEnabled = false
        case .windowOption, .fixed: return
        }
        billing = updated
    }

    /// Range le devis actuel et prépare un nouveau devis, vierge ou copié, puis ouvre l'étape Devis.
    private func startNewQuote(blank: Bool) {
        var updated = billing
        let previous = updated.quoteNumber
        updated.archiveCurrentQuote(amountHT: totals.ht)
        if blank { updated.resetQuoteContent() }
        billing = updated
        addRecord("devis", blank ? "Nouveau devis vierge commencé" : "Nouveau devis commencé à partir du précédent")
        show((previous.map { "Devis \($0) rangé dans « Devis précédents ». " } ?? "") + "Modifie les lignes puis crée le nouveau devis dans Qonto (étape Envoi).")
        onEditQuote()
    }

    /// Rouvre un devis : contenu mémorisé dans l'appli si disponible, sinon lignes relues dans Qonto.
    private func open(_ quote: QontoQuoteSummary) async {
        if quote.id == billing.quoteID { onEditQuote(); return }
        let currentHT = totals.ht
        var updated = billing
        if let saved = updated.pastQuotes.first(where: { $0.id == quote.id })?.content {
            updated.archiveCurrentQuote(amountHT: currentHT)
            updated.applyQuoteContent(saved)
        } else {
            busy = true
            defer { busy = false }
            do {
                let detail = try await QontoAPI.quoteDetail(id: quote.id)
                updated.archiveCurrentQuote(amountHT: currentHT)
                updated.loadFromQonto(detail)
            } catch {
                show("Lecture du devis impossible : \(error.localizedDescription)", error: true)
                return
            }
        }
        updated.pastQuotes.removeAll { $0.id == quote.id }
        if quote.isEditable {
            updated.quoteID = quote.id
            updated.quoteNumber = quote.number
            updated.quoteURL = quote.url.isEmpty ? nil : quote.url
        }
        billing = updated
        addRecord("devis", "Devis \(quote.number) rouvert pour modification")
        show(quote.isEditable
             ? "Devis \(quote.number) ouvert : modifie-le, puis « Mettre à jour le devis » à l’étape Envoi."
             : "Devis \(quote.number) \(quote.statusLabel.lowercased()) : contenu chargé. Corrige-le puis crée le nouveau devis à l’étape Envoi.")
        onEditQuote()
    }

    // MARK: Actions Qonto

    private func link(_ client: QontoClientSummary) {
        billing.qontoClientID = client.id
        billing.qontoClientName = client.name
        if sendTo.isEmpty { sendTo = client.email }
        addRecord("client", "Lié au client Qonto « \(client.name) »")
        show("Client lié à Qonto.")
    }

    private func createQuote() async {
        guard let current = readyForQonto() else { return }
        busy = true; defer { busy = false }
        do {
            let quote = try await QontoAPI.createQuote(quoteBody(current))
            billing.quoteID = quote.id; billing.quoteNumber = quote.number; billing.quoteURL = quote.url
            addRecord("devis", "Devis \(quote.number) créé dans Qonto (\(billing.offer.rawValue))", amount: current.ht, lines: current.lines)
            show("Devis \(quote.number) créé dans Qonto.")
        } catch { show(error.localizedDescription, error: true) }
    }

    private func updateQuote() async {
        guard let id = billing.quoteID, let current = readyForQonto() else { return }
        busy = true; defer { busy = false }
        do {
            var body = quoteBody(current)
            body.removeValue(forKey: "client_id"); body.removeValue(forKey: "issue_date"); body.removeValue(forKey: "expiry_date")
            let quote = try await QontoAPI.updateQuote(id: id, body)
            if !quote.url.isEmpty { billing.quoteURL = quote.url }
            addRecord("devis", "Devis \(billing.quoteNumber ?? "") mis à jour", amount: current.ht, lines: current.lines)
            show("Devis mis à jour. Recharge la page Qonto pour voir la nouvelle version.")
        } catch { show(BillingCalculator.quoteUpdateHint(error), error: true) }
    }

    private func deleteQuote() async {
        guard let id = billing.quoteID else { return }
        let number = billing.quoteNumber ?? ""
        busy = true; defer { busy = false }
        do {
            try await QontoAPI.deleteQuote(id: id)
            show("Devis \(number) supprimé de Qonto.")
        } catch {
            let text = error.localizedDescription
            guard text.contains("introuvable") else { show(text, error: true); return }
            show("Le devis \(number) n’existait plus dans Qonto. L’appli l’a oublié.")
        }
        billing.quoteID = nil; billing.quoteNumber = nil; billing.quoteURL = nil
        addRecord("devis", "Devis \(number) supprimé de Qonto")
    }

    private func sendQuote() async {
        guard let id = billing.quoteID else { return }
        let email = sendTo.trimmingCharacters(in: .whitespaces)
        busy = true; defer { busy = false }
        do {
            try await QontoAPI.sendQuote(id: id, to: email, title: "Devis GymRénov \(billing.quoteNumber ?? "")",
                                         message: "Bonjour,\n\nVeuillez trouver ci-joint notre devis pour l’entretien de votre matériel.\n\nBien cordialement,\nGymRénov")
            addRecord("envoi", "Devis \(billing.quoteNumber ?? "") envoyé à \(email)")
            show("Devis envoyé à \(email).")
        } catch { show(error.localizedDescription, error: true) }
    }

    private func createInvoice() async {
        guard readyForQonto() != nil else { return }
        var forInvoice = billing
        forInvoice.freeLines += billing.pendingLines.filter { !$0.label.trimmingCharacters(in: .whitespaces).isEmpty && $0.quantity > 0 && $0.price >= 0 }
        let current = BillingCalculator.compute(forInvoice, groups: groups, vatRate: vatRate)
        busy = true; defer { busy = false }
        do {
            let iban = try await QontoAPI.mainIBAN()
            let today = Date()
            let due = Calendar.current.date(byAdding: .day, value: 30, to: today) ?? today
            let month = billing.offer == .monthly ? monthLabel(invoiceMonth) : nil
            var body: [String: Any] = [
                "client_id": billing.qontoClientID ?? "",
                "currency": "EUR",
                "issue_date": isoDay(today),
                "due_date": isoDay(due),
                "status": "draft",
                "payment_methods": ["iban": iban],
                "items": BillingCalculator.qontoItems(current.lines, vatRate: vatRate, monthSuffix: month),
                "header": month.map { "Abonnement mensuel d’entretien : \($0)." } ?? BillingCalculator.header(billing),
                "footer": "GymRénov",
                "terms_and_conditions": "Règlement par virement à 30 jours." + (vatRate == 0 ? " TVA non applicable, art. 293 B du CGI." : "")
            ]
            if billing.offer == .monthly {
                let calendar = Calendar(identifier: .gregorian)
                if let interval = calendar.dateInterval(of: .month, for: invoiceMonth) {
                    body["performance_start_date"] = isoDay(interval.start)
                    body["performance_end_date"] = isoDay(interval.end.addingTimeInterval(-1))
                }
            } else if let quoteID = billing.quoteID {
                body["quote_id"] = quoteID
            }
            if let discount = BillingCalculator.discountPayload(billing, totals: current, forInvoice: true) { body["discount"] = discount }
            let invoice = try await QontoAPI.createInvoice(body)
            var updated = billing
            updated.invoices.append(InvoiceRef(id: invoice.id, number: invoice.number, month: month, url: invoice.url.isEmpty ? nil : invoice.url,
                                               status: "draft", dueDate: due, amountHT: current.ht, amountTTC: current.ttc))
            updated.pendingLines = []
            billing = updated
            addRecord("facture", "Facture\(month.map { " de \($0)" } ?? "") créée en brouillon", amount: current.ht, lines: current.lines)
            show("Facture créée en brouillon dans Qonto. Ouvre Qonto pour la vérifier et la valider.")
        } catch { show(error.localizedDescription, error: true) }
    }

    private func deleteInvoice(_ invoice: InvoiceRef) async {
        busy = true; defer { busy = false; invoiceToDelete = nil }
        do {
            try await QontoAPI.deleteInvoice(id: invoice.id)
            billing.invoices.removeAll { $0.id == invoice.id }
            addRecord("facture", "Brouillon de facture \(invoice.month ?? "") supprimé")
            show("Brouillon de facture supprimé.")
        } catch {
            show("Qonto refuse : si la facture a déjà été validée, elle ne se supprime pas, elle s’annule dans Qonto avec un avoir. \(error.localizedDescription)", error: true)
        }
    }
}

// MARK: - Suivi des paiements

enum BillingSync {
    /// Met à jour le statut (brouillon, à payer, payée…) des factures d'un client depuis Qonto.
    static func refresh(_ billing: ClientBilling) async -> ClientBilling {
        guard QontoKeychain.isConfigured else { return billing }
        var updated = billing
        for index in updated.invoices.indices where updated.invoices[index].status != "paid" && updated.invoices[index].status != "canceled" {
            guard let info = try? await QontoAPI.invoiceInfo(id: updated.invoices[index].id) else { continue }
            if !info.status.isEmpty { updated.invoices[index].status = info.status }
            if !info.number.isEmpty { updated.invoices[index].number = info.number }
            if !info.url.isEmpty { updated.invoices[index].url = info.url }
        }
        return updated
    }

    static func refreshAll() async {
        var all = BillingStorage.loadAll()
        for index in all.indices where !all[index].invoices.isEmpty { all[index] = await refresh(all[index]) }
        BillingStorage.saveAll(all)
    }
}

extension BillingCalculator {
    static func monthLabel(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "fr_FR")))
    }
}

// MARK: - À facturer ce mois-ci (piles, pièces… notées pendant l'intervention)

struct PendingChargesEditor: View {
    @ObservedObject var model: BillingModel

    var body: some View {
        ForEach($model.billing.pendingLines) { $line in
            VStack(alignment: .leading, spacing: 6) {
                TextField("Ex. : piles moniteur, sangle, pièce…", text: $line.label)
                HStack {
                    TextField("Qté", value: $line.quantity, format: .number).keyboardType(.decimalPad).frame(width: 60)
                    Text("×").foregroundStyle(.secondary)
                    TextField("PU HT", value: $line.price, format: .number).keyboardType(.decimalPad).frame(width: 80)
                    Text("€ HT").foregroundStyle(.secondary)
                    Spacer()
                    Text((line.quantity * line.price).formatted(.currency(code: "EUR"))).font(.caption.bold())
                }
            }
        }
        .onDelete { model.billing.pendingLines.remove(atOffsets: $0) }
        Button { model.billing.pendingLines.append(FreeLine()) } label: {
            Label("Ajouter à la prochaine facture", systemImage: "plus.circle")
        }
        let total = model.billing.pendingLines.reduce(0) { $0 + $1.quantity * $1.price }
        if total > 0 {
            Text("À ajouter à la prochaine facture : \(total.formatted(.currency(code: "EUR"))) HT")
                .font(.subheadline.bold()).foregroundStyle(GymStyle.orange)
        }
    }
}

// MARK: - Synchronisation Qonto → clients de l'appli

enum QontoImport {
    /// Clients Qonto pas encore présents dans l'appli (ni reliés, ni de même nom).
    static func newClients(_ clients: [QontoClientSummary], facilities: [Facility]) -> [QontoClientSummary] {
        let linked = Set(BillingStorage.loadAll().compactMap(\.qontoClientID))
        let names = Set(facilities.map { $0.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current) })
        return clients.filter { client in
            !linked.contains(client.id) && !names.contains(client.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current))
        }
    }

    static func guessKind(_ client: QontoClientSummary) -> FacilityKind {
        if client.isIndividual { return .individual }
        let name = client.name.lowercased()
        if name.contains("crossfit") || name.contains("box") { return .crossfit }
        if name.contains("fitness") || name.contains("basic") || name.contains("sport") { return .fitness }
        if name.contains("club") || name.contains("association") || name.contains("asso") { return .club }
        if name.contains("hotel") || name.contains("hôtel") { return .company }
        return .gym
    }
}

struct QontoImportView: View {
    @EnvironmentObject private var business: BusinessStore
    @Environment(\.dismiss) private var dismiss
    @State private var clients: [QontoClientSummary] = []
    @State private var selected: Set<String> = []
    @State private var kinds: [String: FacilityKind] = [:]
    @State private var loading = true
    @State private var message: String?

    var body: some View {
        List {
            if !QontoKeychain.isConfigured {
                Section {
                    NavigationLink { QontoSettingsView() } label: { Label("Configurer d’abord la clé API Qonto", systemImage: "key") }
                }
            }
            if loading { Section { ProgressView("Lecture des clients Qonto…") } }
            if let message { Section { Text(message).font(.subheadline) } }
            if !loading && clients.isEmpty && message == nil {
                Section { Text("Tous tes clients Qonto sont déjà dans l’appli.").foregroundStyle(.secondary) }
            }
            if !clients.isEmpty {
                Section {
                    ForEach(clients) { client in
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle(isOn: Binding(
                                get: { selected.contains(client.id) },
                                set: { if $0 { selected.insert(client.id) } else { selected.remove(client.id) } })) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(client.name).font(.headline)
                                    Text([client.street, "\(client.zip) \(client.city)".trimmingCharacters(in: .whitespaces)].filter { !$0.isEmpty }.joined(separator: ", "))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Picker("Type", selection: Binding(
                                get: { kinds[client.id] ?? QontoImport.guessKind(client) },
                                set: { kinds[client.id] = $0 })) {
                                ForEach(FacilityKind.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .font(.subheadline)
                        }
                        .padding(.vertical, 4)
                    }
                } header: { Text("Nouveaux clients dans Qonto · \(clients.count)") } footer: {
                    Text("Coche les clients à ajouter et choisis leur type. Ils seront reliés à Qonto pour les devis et factures.")
                }
            }
        }
        .navigationTitle("Synchroniser Qonto")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Ajouter (\(selected.count))") { importSelected() }.disabled(selected.isEmpty)
            }
        }
        .task { await load() }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            clients = QontoImport.newClients(try await QontoAPI.allClients(), facilities: business.facilities)
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            selected = Set(clients.map(\.id))
        } catch { message = error.localizedDescription }
    }

    private func importSelected() {
        var added = 0
        for client in clients where selected.contains(client.id) {
            let address = [client.street, "\(client.zip) \(client.city)".trimmingCharacters(in: .whitespaces)].filter { !$0.isEmpty }.joined(separator: ", ")
            let facility = Facility(name: client.name, kind: kinds[client.id] ?? QontoImport.guessKind(client),
                                    contact: "", phone: client.phone, email: client.email, address: address,
                                    notes: "Ajouté depuis Qonto.")
            business.update(facility)
            var billing = BillingStorage.load(facility.id)
            billing.qontoClientID = client.id
            billing.qontoClientName = client.name
            if facility.kind == .individual { billing.offer = .ergo }
            BillingStorage.save(billing)
            added += 1
        }
        message = "\(added) client\(added > 1 ? "s" : "") ajouté\(added > 1 ? "s" : "") dans l’appli."
        clients.removeAll { selected.contains($0.id) }
        selected.removeAll()
    }
}

// MARK: - Recherche et création de client Qonto

struct QontoClientSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    let initialName: String
    let onPick: (QontoClientSummary) -> Void
    @State private var name = ""
    @State private var results: [QontoClientSummary] = []
    @State private var message: String?
    @State private var loading = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Nom du client", text: $name).onSubmit { Task { await search() } }
                    Button("Chercher dans Qonto") { Task { await search() } }.disabled(name.count < 2 || loading)
                    if loading { ProgressView() }
                    if let message { Text(message).font(.subheadline).foregroundStyle(.secondary) }
                }
                Section {
                    ForEach(results) { client in
                        Button {
                            onPick(client); dismiss()
                        } label: {
                            VStack(alignment: .leading) {
                                Text(client.name)
                                Text("\(client.zip) \(client.city)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Client Qonto")
            .toolbar { Button("Fermer") { dismiss() } }
            .onAppear { if name.isEmpty { name = initialName } }
        }
    }

    private func search() async {
        loading = true; defer { loading = false }
        do {
            results = try await QontoAPI.searchClients(name)
            message = results.isEmpty ? "Aucun client « \(name) » dans Qonto. Ferme et utilise « Créer ce client dans Qonto »." : nil
        } catch { message = error.localizedDescription }
    }
}

struct QontoClientCreateSheet: View {
    @Environment(\.dismiss) private var dismiss
    let facility: Facility?
    let onCreated: (String, String) -> Void
    @State private var name = ""
    @State private var street = ""
    @State private var zip = ""
    @State private var city = ""
    @State private var email = ""
    @State private var siren = ""
    @State private var message: String?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Client") {
                    TextField("Nom de la structure", text: $name)
                    TextField("SIREN (facultatif)", text: $siren).keyboardType(.numberPad)
                    TextField("E-mail", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                }
                Section("Adresse de facturation") {
                    TextField("Rue", text: $street)
                    TextField("Code postal", text: $zip).keyboardType(.numberPad)
                    TextField("Ville", text: $city)
                }
                Section {
                    Button("Enregistrer dans Qonto") { Task { await save() } }
                        .disabled(saving || name.isEmpty || street.isEmpty || zip.isEmpty || city.isEmpty)
                    if saving { ProgressView() }
                    if let message { Text(message).foregroundStyle(.red).font(.subheadline) }
                }
            }
            .navigationTitle("Nouveau client Qonto")
            .toolbar { Button("Annuler") { dismiss() } }
            .onAppear(perform: prefill)
        }
    }

    private func prefill() {
        guard let facility, name.isEmpty else { return }
        name = facility.name
        email = facility.email
        // « 9 rue du Moulin, 62280 Saint-Martin-Boulogne » : rue, code postal et ville.
        let address = facility.address.replacingOccurrences(of: "\n", with: ", ")
        if let range = address.range(of: #"\b\d{5}\b"#, options: .regularExpression) {
            zip = String(address[range])
            city = address[range.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
            street = address[..<range.lowerBound].trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        } else {
            street = address
        }
    }

    private func save() async {
        saving = true; defer { saving = false }
        do {
            let existing = try await QontoAPI.searchClients(name)
            if let same = existing.first(where: { $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
                onCreated(same.id, same.name); dismiss(); return
            }
            let id = try await QontoAPI.createClient(name: name, street: street, zip: zip, city: city, email: email, siren: siren)
            onCreated(id, name); dismiss()
        } catch { message = error.localizedDescription }
    }
}

// MARK: - Liste des devis Qonto d'un client (rouvrir, modifier, supprimer)

struct QontoQuotesSection: View {
    let title: String
    let clientID: String?
    let currentID: String?
    let localQuotes: [QuoteRef]
    var windowsIDs: Set<String> = []
    /// true : seulement les devis vitres ; false : seulement les devis matériel.
    var showWindows = false
    let onOpen: (QontoQuoteSummary) -> Void
    let onDeleted: (String) -> Void
    @State private var quotes: [QontoQuoteSummary]?
    @State private var loading = false
    @State private var message: String?
    @State private var toDelete: QontoQuoteSummary?

    private func isWindows(_ quote: QontoQuoteSummary) -> Bool { windowsIDs.contains(quote.id) || quote.isWindows }

    private var shown: [QontoQuoteSummary] {
        if let quotes { return quotes.filter { isWindows($0) == showWindows } }
        // Sans connexion : les devis connus de l'appli.
        return localQuotes.reversed().map {
            QontoQuoteSummary(id: $0.id, number: $0.number, status: "",
                              issueDate: $0.date.formatted(date: .abbreviated, time: .omitted),
                              amountTTC: nil, url: $0.url ?? "", header: "")
        }
    }

    var body: some View {
        Section {
            if clientID == nil {
                Text("Lie d’abord ce client à Qonto pour voir et rouvrir ses devis.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Button { Task { await load() } } label: {
                    HStack {
                        Label(quotes == nil ? "Afficher les devis Qonto de ce client" : "Actualiser la liste", systemImage: "arrow.clockwise")
                        if loading { Spacer(); ProgressView() }
                    }
                }
                .disabled(loading)
                if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
                if shown.isEmpty && quotes != nil {
                    Text("Aucun devis dans Qonto pour ce client.").font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(shown) { quote in row(quote) }
            }
        } header: { Text(title) } footer: {
            Text("« Modifier » rouvre le devis avec ses lignes, sa remise et ses options. Qonto interdit de modifier un devis accepté ou annulé : son contenu est alors repris pour faire un nouveau devis. La corbeille supprime le devis dans Qonto.")
        }
        .task(id: clientID) { if clientID != nil && quotes == nil { await load() } }
        .confirmationDialog("Supprimer définitivement ce devis dans Qonto ?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }), titleVisibility: .visible, presenting: toDelete) { quote in
            Button("Supprimer le devis \(quote.number)", role: .destructive) { Task { await delete(quote) } }
            Button("Annuler", role: .cancel) {}
        }
    }

    private func row(_ quote: QontoQuoteSummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Devis \(quote.number.isEmpty ? "sans numéro" : quote.number)").font(.subheadline.bold())
                if quote.id == currentID {
                    Text("EN COURS").font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(GymStyle.orange, in: Capsule()).foregroundStyle(.white)
                }
                Spacer()
                Text(quote.statusLabel).font(.caption.bold()).foregroundStyle(quote.statusColor)
            }
            Text([quote.issueDate, quote.amountTTC.map { $0.formatted(.currency(code: "EUR")) + " TTC" } ?? ""]
                .filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 18) {
                if let url = URL(string: quote.url), !quote.url.isEmpty { Link("Voir", destination: url) }
                Button { onOpen(quote) } label: { Label("Modifier", systemImage: "pencil") }
                    .buttonStyle(.borderless)
                Spacer()
                Button(role: .destructive) { toDelete = quote } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Supprimer ce devis dans Qonto")
            }
            .font(.caption)
        }
        .padding(.vertical, 2)
    }

    private func load() async {
        guard let clientID else { return }
        loading = true
        defer { loading = false }
        do {
            quotes = try await QontoAPI.clientQuotes(clientID: clientID)
            message = nil
        } catch {
            message = error.localizedDescription
        }
    }

    private func delete(_ quote: QontoQuoteSummary) async {
        loading = true
        defer { loading = false; toDelete = nil }
        do {
            try await QontoAPI.deleteQuote(id: quote.id)
            message = "Devis \(quote.number) supprimé de Qonto."
        } catch {
            let text = error.localizedDescription
            guard text.contains("introuvable") else {
                message = text + " — Qonto ne supprime pas un devis accepté : annule-le dans Qonto si besoin."
                return
            }
            message = "Le devis \(quote.number) n’existait plus dans Qonto."
        }
        quotes?.removeAll { $0.id == quote.id }
        onDeleted(quote.id)
    }
}

// MARK: - Faire signer un devis dans Qonto

/// L'API Qonto ne permet pas de demander la signature : ce bouton ouvre Qonto avec le numéro du devis copié
/// et rappelle les étapes pour l'envoyer avec signature électronique.
struct QontoSignatureButton: View {
    @Environment(\.openURL) private var openURL
    let number: String
    var onOpened: () -> Void = {}
    @State private var opened = false

    var body: some View {
        Button {
            UIPasteboard.general.string = number
            opened = true
            onOpened()
            if let url = URL(string: "https://app.qonto.com") { openURL(url) }
        } label: {
            Label("Faire signer dans Qonto (signature électronique)", systemImage: "signature")
        }
        if opened {
            Text("Numéro \(number) copié. Dans Qonto, ouvre la partie Devis, colle le numéro dans la recherche, ouvre le devis puis envoie-le en demandant la signature électronique. Le client signe depuis le lien reçu par e-mail ; le devis passe ensuite « Accepté » (bouton Actualiser dans la liste des devis).")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
