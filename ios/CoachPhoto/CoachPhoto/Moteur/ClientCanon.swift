import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct AdresseCanon: Codable, Equatable, Sendable {
    public var hote: String
    public var port: Int
    public var https: Bool
    public init(hote: String, port: Int = 8080, https: Bool = false) {
        self.hote = hote; self.port = port; self.https = https
    }
    /// Accepte « 192.168.1.2 », « 192.168.1.2:8080 » ou « https://192.168.1.2/ccapi ».
    public init?(texte: String) {
        var t = texte.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        if !t.contains("://") { t = "http://" + t }
        guard let u = URLComponents(string: t), let h = u.host, !h.isEmpty else { return nil }
        let s = u.scheme?.lowercased() == "https" || u.port == 443
        self.init(hote: h, port: u.port ?? (s ? 443 : 8080), https: s)
    }
    public var base: URL { URL(string: "\(https ? "https" : "http")://\(hote):\(port)")! }

    /// Adresses probables : le partage de connexion de l'iPhone, puis le Wi-Fi créé par l'appareil.
    public static var probables: [AdresseCanon] {
        ((2...14).map { "172.20.10.\($0)" } + ["192.168.1.2"]).map { AdresseCanon(hote: $0) }
    }
}

public enum ErreurCanon: LocalizedError, Equatable {
    case injoignable, occupe(String), refuse, motDePasse, absent(String), reponse(Int, String)
    public var errorDescription: String? {
        switch self {
        case .injoignable: return "L'appareil ne répond pas. Vérifie qu'il est allumé et sur le même réseau que l'iPhone."
        case .occupe(let m): return "L'appareil est occupé. Réessaie dans un instant." + (m.isEmpty ? "" : " (\(m))")
        case .refuse: return "L'appareil refuse la connexion. Un autre téléphone ou ordinateur est peut-être déjà relié."
        case .motDePasse: return "L'appareil demande un identifiant et un mot de passe. Renseigne-les dans Réglages."
        case .absent(let f): return "Cet appareil ne propose pas la fonction « \(f) »."
        case .reponse(let c, let m): return "L'appareil a répondu par une erreur \(c). \(m)"
        }
    }
}

public struct ReglageCanon: Equatable, Sendable {
    public var valeur: String
    public var choix: [String]
}

public struct Evenement: Equatable, Sendable {
    public var ajouts: [String] = []
    /// Valeurs réellement utilisées, clés « tv », « av », « iso ».
    public var effectifs: [String: String] = [:]
}

/// Client de la Camera Control API de Canon (HTTP sur le réseau local).
public final class ClientCanon: @unchecked Sendable {
    public let adresse: AdresseCanon
    private let session: URLSession
    private var versions: [String: Int] = [:]

    public init(adresse: AdresseCanon, identifiant: String = "", motDePasse: String = "") {
        self.adresse = adresse
        let c = URLSessionConfiguration.ephemeral
        c.httpMaximumConnectionsPerHost = 2
        session = URLSession(configuration: c, delegate: Garde(hote: adresse.hote, identifiant: identifiant, motDePasse: motDePasse), delegateQueue: nil)
    }

    public func fermer() { session.invalidateAndCancel() }

    /// Cherche l'appareil sur toutes les adresses en même temps, garde la première qui répond.
    public static func chercher(_ adresses: [AdresseCanon], identifiant: String, motDePasse: String, delai: Double = 3) async -> (ClientCanon, String)? {
        await withTaskGroup(of: (ClientCanon, String)?.self) { groupe in
            for a in adresses {
                groupe.addTask {
                    let c = ClientCanon(adresse: a, identifiant: identifiant, motDePasse: motDePasse)
                    if let nom = try? await c.connecter(delai: delai) { return (c, nom) }
                    c.fermer(); return nil
                }
            }
            for await r in groupe { if let r { groupe.cancelAll(); return r } }
            return nil
        }
    }

    /// Lit la liste des fonctions, puis le nom de l'appareil.
    @discardableResult
    public func connecter(delai: Double = 6) async throws -> String {
        var racine: Data
        do { racine = try await envoyer("GET", "/ccapi/ver100/topurlfordev", delai: delai) }
        catch ErreurCanon.reponse(let c, _) where [400, 404, 405].contains(c) { racine = try await envoyer("GET", "/ccapi", delai: delai) }
        versions = Self.lireVersions(racine)
        guard !versions.isEmpty else { throw ErreurCanon.absent("CCAPI") }
        guard let chemin = try? chemin("deviceinformation"),
              let d = try? await envoyer("GET", chemin, delai: delai),
              let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return "Canon" }
        return o["productname"] as? String ?? "Canon"
    }

    static func lireVersions(_ data: Data) -> [String: Int] {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        var r: [String: Int] = [:]
        for (cle, liste) in o {
            guard cle.hasPrefix("ver"), let v = Int(cle.dropFirst(3)), let l = liste as? [[String: Any]] else { continue }
            for e in l {
                guard let lieu = (e["path"] ?? e["url"]) as? String, let z = lieu.range(of: "/ccapi/\(cle)/") else { continue }
                let nom = lieu[z.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                r[nom] = max(r[nom] ?? 0, v)
            }
        }
        return r
    }

    private func chemin(_ nom: String) throws -> String {
        guard let v = versions[nom] else { throw ErreurCanon.absent(nom) }
        return "/ccapi/ver\(v)/\(nom)"
    }

    /// Attend qu'il se passe quelque chose. Rend nil si rien n'a bougé.
    public func attendre() async throws -> Evenement? {
        let c = try chemin("event/polling")
        let q = (versions["event/polling"] ?? 100) >= 110 ? "?timeout=long" : "?continue=on"
        do { return Self.lireEvenement(try await envoyer("GET", c + q, delai: 45)) }
        catch let e as URLError where e.code == .timedOut { return nil }
    }

    static func lireEvenement(_ data: Data) -> Evenement? {
        guard let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any], !o.isEmpty else { return nil }
        var e = Evenement()
        e.ajouts = o["addedcontents"] as? [String] ?? []
        for k in ["tv", "av", "iso"] {
            if let v = (o["effective_value_\(k)"] as? [String: Any])?["value"] as? String { e.effectifs[k] = v }
        }
        return e
    }

    /// Image prête à regarder. L'appareil fournit une version réduite, bien plus rapide que l'originale.
    public func image(_ lieu: String) async throws -> Data {
        let p = Self.cheminSeul(lieu)
        do { return try await insister { try await self.envoyer("GET", p + "?kind=display", delai: 12) } }
        catch ErreurCanon.reponse where Self.estJPEG(lieu) { return try await envoyer("GET", p, delai: 30) }
    }

    /// Début du fichier JPEG, qui contient les réglages de prise de vue.
    public func entete(_ lieu: String) async throws -> Data {
        try await insister { try await self.envoyer("GET", Self.cheminSeul(lieu), delai: 12, plage: "bytes=0-131071") }
    }

    public func reglage(_ nom: String) async throws -> ReglageCanon {
        let d = try await envoyer("GET", try chemin("shooting/settings/\(nom)"), delai: 6)
        guard let o = try JSONSerialization.jsonObject(with: d) as? [String: Any], let v = o["value"] as? String else { throw ErreurCanon.absent(nom) }
        return ReglageCanon(valeur: v, choix: o["ability"] as? [String] ?? [])
    }

    public func regler(_ nom: String, _ valeur: String) async throws {
        let corps = try JSONSerialization.data(withJSONObject: ["value": valeur])
        let c = try chemin("shooting/settings/\(nom)")
        _ = try await insister { try await self.envoyer("PUT", c, corps: corps, delai: 6) }
    }

    static func estJPEG(_ lieu: String) -> Bool { ["jpg", "jpeg"].contains((cheminSeul(lieu) as NSString).pathExtension.lowercased()) }
    static func cheminSeul(_ lieu: String) -> String {
        lieu.hasPrefix("http") ? (URLComponents(string: lieu)?.percentEncodedPath ?? lieu) : lieu
    }

    /// Dans une rafale, garde la dernière photo, et le JPEG plutôt que le RAW.
    public static func plusRecente(_ ajouts: [String]) -> String? {
        let photos = ajouts.filter { ["jpg", "jpeg", "cr3", "hif", "heic"].contains((cheminSeul($0) as NSString).pathExtension.lowercased()) }
        guard let d = photos.last else { return nil }
        return photos.last { nomSansExtension($0) == nomSansExtension(d) && estJPEG($0) } ?? d
    }
    public static func nomSansExtension(_ lieu: String) -> String { (cheminSeul(lieu) as NSString).deletingPathExtension }

    private func insister<T>(_ action: () async throws -> T) async throws -> T {
        for essai in 0..<4 {
            do { return try await action() }
            catch ErreurCanon.occupe where essai < 3 { try await Task.sleep(nanoseconds: 400_000_000) }
        }
        throw ErreurCanon.occupe("")
    }

    private func envoyer(_ methode: String, _ chemin: String, corps: Data? = nil, delai: Double, plage: String? = nil) async throws -> Data {
        guard let url = URL(string: adresse.base.absoluteString + chemin) else { throw ErreurCanon.injoignable }
        var r = URLRequest(url: url, timeoutInterval: delai)
        r.httpMethod = methode
        if let corps { r.httpBody = corps; r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        if let plage { r.setValue(plage, forHTTPHeaderField: "Range") }
        let (data, rep) = try await session.data(for: r)
        let code = (rep as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(code) { return data }
        let message = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["message"] as? String ?? ""
        switch code {
        case 401: throw ErreurCanon.motDePasse
        case 403: throw ErreurCanon.refuse
        case 503: throw ErreurCanon.occupe(message)
        default: throw ErreurCanon.reponse(code, message)
        }
    }
}

/// Mot de passe éventuel, et certificat de l'appareil (il le signe lui-même).
private final class Garde: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let hote: String, identifiant: String, motDePasse: String
    init(hote: String, identifiant: String, motDePasse: String) { self.hote = hote; self.identifiant = identifiant; self.motDePasse = motDePasse }

    func urlSession(_ session: URLSession, task: URLSessionTask, didReceive defi: URLAuthenticationChallenge,
                    completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let zone = defi.protectionSpace
        guard zone.host == hote else { return completionHandler(.performDefaultHandling, nil) }
        #if !os(Linux)
        if zone.authenticationMethod == NSURLAuthenticationMethodServerTrust, let t = zone.serverTrust {
            return completionHandler(.useCredential, URLCredential(trust: t))
        }
        #endif
        if zone.authenticationMethod == NSURLAuthenticationMethodHTTPDigest, defi.previousFailureCount == 0, !identifiant.isEmpty {
            return completionHandler(.useCredential, URLCredential(user: identifiant, password: motDePasse, persistence: .forSession))
        }
        completionHandler(.performDefaultHandling, nil)
    }
}
