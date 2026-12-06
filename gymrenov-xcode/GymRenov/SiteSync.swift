import SwiftUI
import UIKit
import CryptoKit

// MARK: - Synchronisation avec le site GymRénov (administration)
//
// Le site et l'appli partagent les clients, les machines et les interventions.
// L'appli se connecte une seule fois avec l'adresse du site et le code généré dans
// Administration → Appli iPhone ; le code reste dans le trousseau de l'iPhone.
// À chaque modification (et à l'ouverture, puis chaque minute), l'appli envoie ce qui
// a changé ici et récupère ce qui a changé sur le site. En cas de modification des
// deux côtés, la plus récente gagne.

final class SiteSync: ObservableObject {
    static let shared = SiteSync()

    @Published private(set) var syncing = false
    @Published private(set) var lastSync: Date?
    @Published private(set) var lastError: String?
    @Published private(set) var lastSummary: String?

    private weak var store: BusinessStore?
    private var state = SyncState()
    private var applyingRemote = false
    private var pendingWork: DispatchWorkItem?
    private var timer: Timer?
    private var again = false

    private static let stateKey = "site.sync.state.v1"
    private static let urlKey = "site.url"
    private static let lastSyncKey = "site.lastSync"
    private static let lastBackupKey = "site.lastBackup"

    struct Tombstone: Codable, Equatable { let kind: String; let id: String }
    struct SyncState: Codable {
        var stamp = ""
        var hashes: [String: String] = [:]
        var dirty: [String: Date] = [:]
        var tombstones: [Tombstone] = []
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.stateKey),
           let saved = try? JSONDecoder().decode(SyncState.self, from: data) { state = saved }
        let t = UserDefaults.standard.double(forKey: Self.lastSyncKey)
        if t > 0 { lastSync = Date(timeIntervalSince1970: t) }
    }

    // MARK: Réglages

    var siteURL: String { UserDefaults.standard.string(forKey: Self.urlKey) ?? "" }
    var token: String { QontoKeychain.read("siteToken") }
    var isConfigured: Bool { !siteURL.isEmpty && !token.isEmpty }
    var pendingCount: Int { state.dirty.count + state.tombstones.count }
    var lastBackup: Date? {
        let t = UserDefaults.standard.double(forKey: Self.lastBackupKey)
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    static func normalized(_ address: String) -> String {
        var s = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return "" }
        if !s.lowercased().hasPrefix("http") { s = "https://" + s }
        if s.lowercased().hasPrefix("http://") { s = "https://" + s.dropFirst(7) }
        for suffix in ["admin/appli.php", "admin/", "admin"] where s.hasSuffix(suffix) { s = String(s.dropLast(suffix.count)) }
        if !s.hasSuffix("/") { s += "/" }
        return s
    }

    /// Vérifie l'adresse et le code, puis les enregistre et lance une première synchro.
    func connect(address: String, code: String, completion: @escaping (String?) -> Void) {
        let url = Self.normalized(address)
        let cleaned = code.uppercased().filter { $0.isLetter || $0.isNumber }
        guard !url.isEmpty, cleaned.count >= 12 else { completion("Renseigne l’adresse du site et le code de connexion."); return }
        request(base: url, token: cleaned, action: "ping", body: nil) { result in
            switch result {
            case .failure(let error): completion(error.localizedDescription)
            case .success:
                UserDefaults.standard.set(url, forKey: Self.urlKey)
                QontoKeychain.save(cleaned, account: "siteToken")
                self.lastError = nil
                self.objectWillChange.send()
                self.syncNow()
                completion(nil)
            }
        }
    }

    func disconnect() {
        QontoKeychain.save("", account: "siteToken")
        UserDefaults.standard.removeObject(forKey: Self.urlKey)
        // Au prochain branchement, tout sera renvoyé puis rapproché par le site : rien n'est perdu ni doublé.
        state = SyncState()
        saveState()
        lastSync = nil
        lastError = nil
        objectWillChange.send()
    }

    // MARK: Cycle de vie

    func attach(_ store: BusinessStore) {
        guard self.store !== store else { return }
        self.store = store
        localChanged()
        startTimer()
    }

    func appBecameActive() {
        startTimer()
        syncNow()
        backupIfDue()
    }

    func appWentBackground() {
        timer?.invalidate(); timer = nil
        if pendingCount > 0 { syncNow() }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.syncNow() }
    }

    // MARK: Repérage des modifications faites dans l'appli

    private func key(_ kind: String, _ id: UUID) -> String { "\(kind):\(id.uuidString)" }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.sortedKeys]
        return e
    }()
    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private func fingerprint<T: Encodable>(_ value: T) -> String {
        guard let data = try? Self.encoder.encode(value) else { return "" }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func currentFingerprints() -> [String: String] {
        guard let store else { return [:] }
        var out: [String: String] = [:]
        for f in store.facilities { out[key("facility", f.id)] = fingerprint(f) }
        for a in store.assets where a.facilityID != BusinessStore.soloID { out[key("asset", a.id)] = fingerprint(a) }
        for v in store.visits { out[key("visit", v.id)] = fingerprint(v) }
        return out
    }

    /// Appelé à chaque enregistrement des fiches : note ce qui a changé et programme un envoi.
    func localChanged() {
        guard !applyingRemote, store != nil else { return }
        let now = Date()
        let current = currentFingerprints()
        var changed = false
        for (k, h) in current where state.hashes[k] != h && state.dirty[k] == nil {
            state.dirty[k] = now
            changed = true
        }
        for k in state.hashes.keys where current[k] == nil {
            let parts = k.split(separator: ":", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                let t = Tombstone(kind: parts[0], id: parts[1])
                if !state.tombstones.contains(t) { state.tombstones.append(t) }
            }
            state.hashes[k] = nil
            state.dirty[k] = nil
            changed = true
        }
        // Fiche créée puis supprimée avant tout envoi : rien à signaler au site.
        for k in state.dirty.keys where current[k] == nil { state.dirty[k] = nil; changed = true }
        guard changed else { return }
        saveState()
        objectWillChange.send()
        pendingWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.syncNow() }
        pendingWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }

    private func saveState() {
        if let data = try? JSONEncoder().encode(state) { UserDefaults.standard.set(data, forKey: Self.stateKey) }
    }

    // MARK: Échange avec le site

    func syncNow() {
        guard isConfigured, let store else { return }
        if syncing { again = true; return }
        syncing = true
        lastError = nil
        let sentAt = Date()
        let dirty = state.dirty
        let tombstones = state.tombstones

        func payload<T: Encodable>(_ items: [T], _ kind: String, id: (T) -> UUID) -> [[String: Any]] {
            items.compactMap { item in
                guard let modified = dirty[self.key(kind, id(item))],
                      let data = try? Self.encoder.encode(item),
                      var dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
                dict["__modifiedAt"] = ISO8601DateFormatter().string(from: modified)
                return dict
            }
        }
        var body: [String: Any] = [
            "since": state.stamp,
            "device": UIDevice.current.name,
            "facilities": payload(store.facilities, "facility") { $0.id },
            "assets": payload(store.assets.filter { $0.facilityID != BusinessStore.soloID }, "asset") { $0.id },
            "visits": payload(store.visits, "visit") { $0.id },
            "deleted": tombstones.map { ["kind": $0.kind, "id": $0.id] }
        ]
        // Rendez-vous des autres calendriers de l'iPhone → créneaux « pris » sur le site.
        if let busy = PhoneCalendarSync.shared.busyForSite() { body["busy"] = busy }
        request(base: siteURL, token: token, action: "sync", body: body) { result in
            switch result {
            case .failure(let error):
                self.lastError = error.localizedDescription
            case .success(let json):
                self.apply(json, sentAt: sentAt, sentTombstones: tombstones)
            }
            self.syncing = false
            if self.again { self.again = false; self.syncNow() }
        }
    }

    private func decodeList<T: Decodable>(_ value: Any?, as type: T.Type) -> [T] {
        guard let list = value as? [Any] else { return [] }
        return list.compactMap { item in
            guard let data = try? JSONSerialization.data(withJSONObject: item) else { return nil }
            return try? Self.decoder.decode(T.self, from: data)
        }
    }

    private func apply(_ json: [String: Any], sentAt: Date, sentTombstones: [Tombstone]) {
        guard let store else { return }
        let facilities = decodeList(json["facilities"], as: Facility.self)
        let assets = decodeList(json["assets"], as: ClientAsset.self)
        let visits = decodeList(json["visits"], as: PlannedVisit.self)
        var deleted: [Tombstone] = []
        for item in (json["deleted"] as? [[String: Any]]) ?? [] {
            if let kind = item["kind"] as? String, let id = item["id"] as? String { deleted.append(Tombstone(kind: kind, id: id)) }
        }
        // Ce qui a été modifié ici pendant l'échange garde la main : il partira au prochain envoi.
        func keep(_ k: String) -> Bool { (state.dirty[k] ?? .distantPast) > sentAt }

        applyingRemote = true
        let changes = store.applyRemote(
            facilities: facilities.filter { !keep(self.key("facility", $0.id)) },
            assets: assets.filter { !keep(self.key("asset", $0.id)) },
            visits: visits.filter { !keep(self.key("visit", $0.id)) },
            deleted: deleted.filter { t in
                guard let id = UUID(uuidString: t.id) else { return false }
                return !keep(self.key(t.kind, id))
            }
        )
        applyingRemote = false

        // Tout ce qui a été envoyé est désormais à jour sur le site.
        for (k, d) in state.dirty where d <= sentAt { state.dirty[k] = nil }
        state.tombstones.removeAll { sentTombstones.contains($0) }
        let current = currentFingerprints()
        for (k, h) in current where state.dirty[k] == nil { state.hashes[k] = h }
        for k in state.hashes.keys where current[k] == nil { state.hashes[k] = nil }
        if let stamp = json["stamp"] as? String { state.stamp = stamp }
        saveState()

        lastSync = Date()
        UserDefaults.standard.set(lastSync!.timeIntervalSince1970, forKey: Self.lastSyncKey)
        lastSummary = changes == 0 ? "À jour" : "\(changes) mise\(changes > 1 ? "s" : "") à jour reçue\(changes > 1 ? "s" : "") du site"
        objectWillChange.send()
    }

    // MARK: Sauvegarde complète sur le site (devis, factures, contrats, inventaires…)

    func backupIfDue() {
        guard isConfigured else { return }
        if let last = lastBackup, Date().timeIntervalSince(last) < 20 * 3600 { return }
        backupNow { _ in }
    }

    func backupNow(completion: @escaping (String?) -> Void) {
        guard isConfigured, let store else { completion("Connecte d’abord l’appli au site."); return }
        let data: Data
        do { data = try Data(contentsOf: try store.exportBackup()) }
        catch { completion("Sauvegarde impossible : \(error.localizedDescription)"); return }
        request(base: siteURL, token: token, action: "backup", rawBody: data) { result in
            switch result {
            case .failure(let error): completion(error.localizedDescription)
            case .success:
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastBackupKey)
                self.objectWillChange.send()
                completion(nil)
            }
        }
    }

    // MARK: Réseau

    struct SiteError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private func request(base: String, token: String, action: String, body: [String: Any]?, completion: @escaping (Result<[String: Any], Error>) -> Void) {
        let data = body.flatMap { try? JSONSerialization.data(withJSONObject: $0) }
        request(base: base, token: token, action: action, rawBody: data, completion: completion)
    }

    private func request(base: String, token: String, action: String, rawBody: Data?, completion: @escaping (Result<[String: Any], Error>) -> Void) {
        guard let url = URL(string: base + "api/sync.php?action=" + action) else {
            completion(.failure(SiteError(message: "Adresse du site invalide.")))
            return
        }
        var req = URLRequest(url: url, timeoutInterval: action == "backup" ? 120 : 40)
        req.setValue(token, forHTTPHeaderField: "X-GymRenov-Token")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let rawBody {
            req.httpMethod = "POST"
            req.httpBody = rawBody
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        URLSession.shared.dataTask(with: req) { data, response, error in
            let result: Result<[String: Any], Error>
            if let error {
                result = .failure(SiteError(message: "Site injoignable : \(error.localizedDescription)"))
            } else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
                if let json, code == 200 {
                    result = .success(json)
                } else if let message = json?["error"] as? String {
                    result = .failure(SiteError(message: message))
                } else if code == 404 {
                    result = .failure(SiteError(message: "Adresse introuvable : vérifie l’adresse du site (sans « /admin »)."))
                } else {
                    result = .failure(SiteError(message: "Le site a répondu de façon inattendue (code \(code))."))
                }
            }
            DispatchQueue.main.async { completion(result) }
        }.resume()
    }
}

// MARK: - Écran de réglage

struct SiteSyncSettingsView: View {
    @ObservedObject private var sync = SiteSync.shared
    @State private var address = SiteSync.shared.siteURL
    @State private var code = ""
    @State private var working = false
    @State private var message: String?
    @State private var failed = false

    var body: some View {
        Form {
            Section {
                GymMonitorPanel(label: "Site GymRénov",
                                value: sync.isConfigured ? (sync.syncing ? "SYNCHRO…" : "CONNECTÉ") : "NON CONNECTÉ",
                                detail: statusDetail)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            if sync.isConfigured {
                Section {
                    Button { sync.syncNow() } label: { Label("Synchroniser maintenant", systemImage: "arrow.triangle.2.circlepath") }
                        .disabled(sync.syncing)
                    Button {
                        working = true
                        sync.backupNow { error in
                            working = false
                            failed = error != nil
                            message = error ?? "Sauvegarde complète envoyée sur le site (devis, factures, contrats, inventaires et photos d’étiquettes)."
                        }
                    } label: { Label("Sauvegarder tout sur le site", systemImage: "externaldrive.badge.icloud") }
                        .disabled(working)
                    if let backup = sync.lastBackup {
                        Text("Dernière sauvegarde sur le site : \(backup.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(GymStyle.muted)
                    }
                } header: { GymSectionTitle("Synchronisation") } footer: {
                    Text("Clients, machines et interventions sont partagés avec l’administration du site, dans les deux sens. Une sauvegarde complète part aussi chaque jour sur le site.")
                }
                Section {
                    LabeledContent("Adresse", value: sync.siteURL)
                    Button("Déconnecter l’appli du site", role: .destructive) { sync.disconnect(); address = ""; code = "" }
                } header: { GymSectionTitle("Connexion") }
            } else {
                Section {
                    TextField("Adresse du site (ex. gymrenov.fr)", text: $address)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Code de connexion (ex. F2AJQ-PXW4W-…)", text: $code)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
                    Button {
                        working = true
                        sync.connect(address: address, code: code) { error in
                            working = false
                            failed = error != nil
                            message = error ?? "Appli connectée au site. Les fiches se synchronisent."
                        }
                    } label: {
                        HStack { Text("Connecter l’appli au site"); Spacer(); if working { ProgressView() } }
                    }
                    .disabled(working || address.isEmpty || code.isEmpty)
                } header: { GymSectionTitle("Connexion au site") } footer: {
                    Text("Sur le site : Administration → Appli iPhone → « Générer le code de connexion ». Copie l’adresse et le code ici. Une seule fois : l’appli reste connectée, le code est gardé dans le trousseau de l’iPhone.")
                }
            }
        }
        .gymFormStyle()
        .navigationTitle("Site GymRénov")
        .alert(failed ? "Problème" : "Site GymRénov", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: { Text(message ?? "") }
    }

    private var statusDetail: String {
        if let error = sync.lastError { return error }
        if !sync.isConfigured { return "Connecte l’appli pour partager tes fiches avec le site." }
        var parts: [String] = []
        if let last = sync.lastSync { parts.append("Dernière synchro \(last.formatted(date: .omitted, time: .shortened))") }
        if sync.pendingCount > 0 { parts.append("\(sync.pendingCount) en attente d’envoi") }
        else if let summary = sync.lastSummary { parts.append(summary) }
        return parts.joined(separator: " · ")
    }
}

/// Petit voyant de synchro (accueil).
struct SiteSyncBadge: View {
    @ObservedObject private var sync = SiteSync.shared

    var body: some View {
        NavigationLink { SiteSyncSettingsView() } label: {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                    .shadow(color: color.opacity(0.8), radius: 4)
                Text(text).font(.system(size: 11, weight: .bold)).tracking(0.8)
            }
            .foregroundStyle(.white.opacity(0.85))
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color.white.opacity(0.06), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Synchronisation avec le site : \(text)")
    }

    private var color: Color {
        if !sync.isConfigured { return GymStyle.muted }
        if sync.lastError != nil { return GymStyle.danger }
        if sync.syncing || sync.pendingCount > 0 { return GymStyle.warning }
        return GymStyle.success
    }
    private var text: String {
        if !sync.isConfigured { return "SITE NON CONNECTÉ" }
        if sync.lastError != nil { return "SITE INJOIGNABLE" }
        if sync.syncing { return "SYNCHRO…" }
        if sync.pendingCount > 0 { return "\(sync.pendingCount) À ENVOYER" }
        return "SITE À JOUR"
    }
}
