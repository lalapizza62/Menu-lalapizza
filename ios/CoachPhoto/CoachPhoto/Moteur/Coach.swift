import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct Avis: Codable, Equatable, Sendable {
    public struct Probleme: Codable, Equatable, Sendable { public var constat: String, solution: String }
    public struct Prochain: Codable, Equatable, Sendable {
        public var mode: String, vitesse: String, ouverture: String, iso: String, correction: String, autofocus: String, objectif: String
    }
    public var scene: String, verdict: String
    public var reussi: [String], problemes: [Probleme]
    public var reglages: Prochain
    public var placement: String, idee: String
}

public enum ModeleIA: String, Codable, CaseIterable, Sendable {
    case precis = "claude-opus-5-6", rapide = "claude-haiku-5-5"
}

public enum ErreurCoach: LocalizedError, Equatable {
    case cle, credit(String), trop, surcharge, reseau, refus, incomplet, autre(String)
    public var errorDescription: String? {
        switch self {
        case .cle: return "La clé API est refusée. Vérifie-la dans Réglages."
        case .credit(let m): return "L'analyse a été refusée : \(m)"
        case .trop: return "Trop de photos d'un coup. L'analyse reprendra dans une minute."
        case .surcharge: return "Le service est très demandé. Relance l'analyse dans un instant."
        case .reseau: return "Pas d'accès à Internet. L'analyse immédiate de l'iPhone reste active."
        case .refus: return "Cette photo n'a pas pu être commentée."
        case .incomplet: return "La réponse est arrivée incomplète. Relance l'analyse."
        case .autre(let m): return m
        }
    }
}

/// Analyse détaillée par Claude. Aucune liste de scènes : il décrit ce qu'il voit.
public struct Coach: Sendable {
    public var cle: String, modele: ModeleIA, materiel: String
    var url = URL(string: "https://api.anthropic.com/v1/messages")!
    public init(cle: String, modele: ModeleIA, materiel: String) { self.cle = cle; self.modele = modele; self.materiel = materiel }

    static let consigne = """
    Tu es un photographe professionnel, exigeant et bienveillant. Tu te tiens à côté d'un débutant motivé qui vient de déclencher, et tu lui dis tout de suite quoi changer pour la photo suivante. Tutoie-le, en français simple, avec des phrases courtes et sans flatterie.
    Reconnais toi-même la scène, quelle qu'elle soit : sport, animal, plage, portrait, paysage, nuit, enfants, objet, rue ou autre.
    Juge ce qui se voit : netteté du sujet, flou de bougé ou de mise au point, lumière, cadrage, fond, moment. La photo reçue est réduite, donc dis-le si un point ne peut pas être jugé. Les mesures de l'iPhone sont approximatives : fie-toi d'abord à l'image. N'invente aucun réglage absent des données.
    Un effet voulu n'est pas un défaut : filé, silhouette, noir profond, grain.
    Si l'avis précédent est fourni et que la scène est la même, dis si la photo progresse.
    Champs :
    - scene : 2 à 5 mots.
    - verdict : le conseil le plus utile, 15 mots au plus, prêt à être lu à voix haute. Si la photo est réussie, dis-le et propose le pas suivant.
    - reussi : 0 à 2 éléments. problemes : 0 à 3 éléments, le plus grave d'abord.
    - reglages : les valeurs à mettre pour la prochaine photo de cette scène, cohérentes entre elles avec la lumière présente et possibles avec l'objectif. vitesse comme "1/2000", ouverture comme "2.8", iso comme "auto" ou "3200", correction comme "+0.3". Mets une chaîne vide quand il n'y a rien à changer. Pour mode : "M", "Av", "Tv" ou vide.
    - placement : où se mettre, hauteur, distance, direction de la lumière.
    - idee : une image plus originale à tenter ici et maintenant.
    """

    static var schema: [String: Any] {
        let t: [String: Any] = ["type": "string"]
        func objet(_ p: [String: Any]) -> [String: Any] { ["type": "object", "properties": p, "required": p.keys.sorted(), "additionalProperties": false] }
        return objet([
            "scene": t, "verdict": t, "reussi": ["type": "array", "items": t],
            "problemes": ["type": "array", "items": objet(["constat": t, "solution": t])],
            "reglages": objet(["mode": t, "vitesse": t, "ouverture": t, "iso": t, "correction": t, "autofocus": t, "objectif": t]),
            "placement": t, "idee": t,
        ])
    }

    func requete(jpeg: Data, prise: PriseDeVue, mesures: Mesures, precedent: String?) throws -> URLRequest {
        var donnees = "Matériel : \(materiel)\nRéglages lus : \(prise.resume.isEmpty ? "inconnus" : prise.resume.joined(separator: ", "))"
        if let o = prise.objectif, !o.isEmpty { donnees += "\nObjectif monté : \(o)" }
        if let c = prise.correction { donnees += "\nCorrection d'exposition : \(String(format: "%+.1f", c))" }
        donnees += String(format: "\nMesures : %.1f %% brûlé, %.1f %% bouché, luminosité moyenne %.0f sur 255", mesures.brules * 100, mesures.bouches * 100, mesures.moyenne)
        if let precedent { donnees += "\nAvis précédent : \(precedent)" }
        donnees += "\nDonne ton avis sur cette photo."
        var corps: [String: Any] = [
            "model": modele.rawValue, "max_tokens": 8000, "system": Self.consigne,
            "output_config": ["effort": "low", "format": ["type": "json_schema", "schema": Self.schema]] as [String: Any],
            "messages": [["role": "user", "content": [
                ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpeg.base64EncodedString()]],
                ["type": "text", "text": donnees],
            ] as [[String: Any]]] as [String: Any]],
        ]
        var r = URLRequest(url: url, timeoutInterval: 90)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(cle, forHTTPHeaderField: "x-api-key")
        r.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        if modele == .precis {
            corps["fallbacks"] = "default"
            r.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
        r.httpBody = try JSONSerialization.data(withJSONObject: corps)
        return r
    }

    public func analyser(jpeg: Data, prise: PriseDeVue, mesures: Mesures, precedent: String?) async throws -> Avis {
        let r = try requete(jpeg: jpeg, prise: prise, mesures: mesures, precedent: precedent)
        do { return try await envoyer(r) } catch ErreurCoach.incomplet { return try await envoyer(r) }
    }

    private func envoyer(_ r: URLRequest) async throws -> Avis {
        let data: Data, rep: URLResponse
        do { (data, rep) = try await URLSession.shared.data(for: r) }
        catch let e as URLError { if e.code == .cancelled { throw CancellationError() }; throw ErreurCoach.reseau }
        return try Self.lire(data, code: (rep as? HTTPURLResponse)?.statusCode ?? 0)
    }

    static func lire(_ data: Data, code: Int) throws -> Avis {
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard code == 200 else {
            let m = (o["error"] as? [String: Any])?["message"] as? String ?? "Erreur \(code)."
            switch code {
            case 401, 403: throw ErreurCoach.cle
            case 400, 402: throw ErreurCoach.credit(m)
            case 429: throw ErreurCoach.trop
            case 500...: throw ErreurCoach.surcharge
            default: throw ErreurCoach.autre(m)
            }
        }
        switch o["stop_reason"] as? String {
        case "end_turn": break
        case "refusal": throw ErreurCoach.refus
        default: throw ErreurCoach.incomplet
        }
        let blocs = o["content"] as? [[String: Any]] ?? []
        guard let t = blocs.last(where: { $0["type"] as? String == "text" })?["text"] as? String,
              let a = try? JSONDecoder().decode(Avis.self, from: Data(t.utf8)) else { throw ErreurCoach.incomplet }
        return a
    }
}
