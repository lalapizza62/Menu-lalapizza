import AVFoundation
import SwiftUI

struct Photo: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date()
    var prise = PriseDeVue()
    var mesures = Mesures()
    var sujet: Zone?
    var nomSujet: String?
    var conseils: [Conseil] = []
    var avis: Avis?
}

/// Chef d'orchestre : l'appareil déclenche, l'iPhone regarde, Claude conseille.
@MainActor
final class Studio: ObservableObject {
    enum Lien: Equatable { case coupe, cherche, relie(String), erreur(String) }

    @Published private(set) var lien = Lien.coupe
    @Published private(set) var photos: [Photo] = []
    @Published private(set) var enCours: UUID?
    @Published private(set) var erreurs: [UUID: String] = [:]
    @Published var message: String?

    @Published var cle: String { didSet { Coffre.ecrire("cle", cle.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    @Published var motDePasse: String { didSet { Coffre.ecrire("mdp", motDePasse) } }
    @AppStorage("identifiant") var identifiant = ""
    @AppStorage("adresse") var adresse = ""
    @AppStorage("modele") var modele = ModeleIA.precis
    @AppStorage("auto") var auto = true
    @AppStorage("voix") var voix = false
    @AppStorage("limite") var limite = 100
    @AppStorage("materiel") var materiel = "Canon EOS R6 Mark II ; objectifs 70-200 mm, 24-70 mm et 35 mm"
    @AppStorage("compteJour") private var compteJour = ""
    @AppStorage("compte") private(set) var compte = 0

    private var client: ClientCanon?
    private var ecoute: Task<Void, Never>?
    private var veutLien = false
    private var attente: UUID?
    private var travail: Task<Void, Never>?
    private let bouche = AVSpeechSynthesizer()
    private let dossier = URL.applicationSupportDirectory.appending(path: "Photos", directoryHint: .isDirectory)

    init() {
        cle = Coffre.lire("cle"); motDePasse = Coffre.lire("mdp")
        try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        if let d = try? Data(contentsOf: dossier.appending(path: "journal.json")), let p = try? JSONDecoder().decode([Photo].self, from: d) { photos = p }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo") { demo() }
        #endif
    }

    // MARK: Appareil

    func relier() {
        ecoute?.cancel(); client?.fermer(); client = nil
        veutLien = true
        UIApplication.shared.isIdleTimerDisabled = true
        ecoute = Task { await ecouter() }
    }

    func couper() {
        veutLien = false
        ecoute?.cancel(); ecoute = nil; client?.fermer(); client = nil; lien = .coupe
        UIApplication.shared.isIdleTimerDisabled = false
    }

    /// iOS coupe le réseau quand l'app passe derrière : on se relie en revenant.
    func reprendre() { if veutLien { relier() } }

    private func ecouter() async {
        var vus = Set<String>()
        while !Task.isCancelled {
            if client == nil { lien = .cherche }
            let cibles = AdresseCanon(texte: adresse).map { [$0] } ?? []
            guard let (c, nom) = await ClientCanon.chercher(cibles + AdresseCanon.probables, identifiant: identifiant, motDePasse: motDePasse) else {
                if Task.isCancelled { return }
                lien = .erreur(await raison(cibles.first))
                try? await Task.sleep(for: .seconds(4)); continue
            }
            if Task.isCancelled { c.fermer(); return }
            client = c; lien = .relie(nom)
            var echecs = 0
            while !Task.isCancelled, echecs < 3 {
                do {
                    let e = try await c.attendre()
                    echecs = 0
                    if let e, let lieu = ClientCanon.plusRecente(e.ajouts), vus.insert(ClientCanon.nomSansExtension(lieu)).inserted {
                        await recevoir(lieu, de: c, effectifs: e.effectifs)
                    } else if e == nil { try? await Task.sleep(for: .milliseconds(150)) }
                } catch {
                    if Task.isCancelled { return }
                    echecs += 1
                    try? await Task.sleep(for: .seconds(1))
                }
            }
            c.fermer(); client = nil
        }
    }

    private func raison(_ a: AdresseCanon?) async -> String {
        guard let a else { return "Aucun appareil trouvé. Vérifie la connexion, ou entre son adresse dans Réglages." }
        let c = ClientCanon(adresse: a, identifiant: identifiant, motDePasse: motDePasse)
        defer { c.fermer() }
        do { try await c.connecter(delai: 3); return "Connexion interrompue." }
        catch let e as ErreurCanon { return e.localizedDescription }
        catch { return ErreurCanon.injoignable.localizedDescription }
    }

    private func recevoir(_ lieu: String, de c: ClientCanon, effectifs: [String: String]) async {
        do {
            let image = try await c.image(lieu)
            var prise = PriseDeVue(jpeg: image)
            if prise.vitesse == nil, let t = try? await c.entete(lieu) { prise = PriseDeVue(jpeg: t) }
            prise.completer(effectifs)
            await ajouter(image, prise: prise)
        } catch { if !Task.isCancelled { message = "Une photo n'a pas pu être lue : \(error.localizedDescription)" } }
    }

    // MARK: Photos

    /// Photo choisie dans la pellicule, sans appareil relié.
    func importer(_ data: Data) async { await ajouter(data, prise: PriseDeVue(jpeg: data)) }

    private func ajouter(_ data: Data, prise: PriseDeVue) async {
        let r = await Task.detached(priority: .userInitiated) { () -> (Data, Vue.Resultat)? in
            guard let j = Vue.reduire(data, cote: 1600)?.jpegData(compressionQuality: 0.85), let v = Vue.analyser(data) else { return nil }
            return (j, v)
        }.value
        guard let (jpeg, vu) = r else { message = "Cette image ne s'ouvre pas."; return }
        var p = Photo()
        p.prise = prise; p.mesures = vu.mesures; p.sujet = vu.sujet; p.nomSujet = vu.nom
        p.conseils = Constat.conseils(vu.mesures, prise, sujetTrouve: vu.nom != nil)
        try? jpeg.write(to: fichier(p.id))
        photos.insert(p, at: 0)
        for vieux in photos.dropFirst(200) { try? FileManager.default.removeItem(at: fichier(vieux.id)) }
        photos = Array(photos.prefix(200)); sauver()
        UINotificationFeedbackGenerator().notificationOccurred(p.conseils.contains { $0.gravite == .probleme } ? .warning : .success)
        if auto, !cle.isEmpty { demander(p.id, delai: 1) }
        else if let c = p.conseils.first { dire(c.titre + ". " + c.action) }
    }

    func image(_ p: Photo) -> UIImage? { UIImage(contentsOfFile: fichier(p.id).path) }
    private func fichier(_ id: UUID) -> URL { dossier.appending(path: "\(id).jpg") }
    private func sauver() { if let d = try? JSONEncoder().encode(photos) { try? d.write(to: dossier.appending(path: "journal.json"), options: .atomic) } }

    func supprimer(_ ids: [UUID]) {
        for id in ids { try? FileManager.default.removeItem(at: fichier(id)) }
        photos.removeAll { ids.contains($0.id) }; sauver()
    }

    // MARK: Claude

    /// En rafale, seule la dernière photo part à l'analyse.
    func demander(_ id: UUID, delai: Double = 0) {
        attente = id; erreurs[id] = nil
        guard travail == nil else { return }
        travail = Task {
            var pause = delai
            while let id = attente {
                if pause > 0 { try? await Task.sleep(for: .seconds(pause)); if attente != id { continue } }
                attente = nil; pause = 1
                await analyser(id)
            }
            travail = nil
        }
    }

    private func analyser(_ id: UUID) async {
        guard let i = photos.firstIndex(where: { $0.id == id }), let jpeg = try? Data(contentsOf: fichier(id)) else { return }
        let jour = Date.now.formatted(.iso8601.year().month().day())
        if compteJour != jour { compteJour = jour; compte = 0 }
        guard compte < limite else { erreurs[id] = "Limite de \(limite) analyses atteinte aujourd'hui. Tu peux la changer dans Réglages."; return }
        compte += 1; enCours = id
        defer { enCours = nil }
        let p = photos[i]
        let avant = photos.dropFirst(i + 1).first { $0.avis != nil && p.date.timeIntervalSince($0.date) < 1800 }
        let rappel = avant.map { "\($0.prise.resume.joined(separator: ", ")). \($0.avis!.scene). \($0.avis!.verdict)" }
        do {
            let a = try await Coach(cle: cle.trimmingCharacters(in: .whitespacesAndNewlines), modele: modele, materiel: materiel)
                .analyser(jpeg: jpeg, prise: p.prise, mesures: p.mesures, precedent: rappel)
            guard let j = photos.firstIndex(where: { $0.id == id }) else { return }
            photos[j].avis = a; sauver()
            if j == 0 { dire(a.verdict) }
        } catch { erreurs[id] = error.localizedDescription }
    }

    private func dire(_ t: String) {
        guard voix else { return }
        bouche.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers)
        let u = AVSpeechUtterance(string: t); u.voice = AVSpeechSynthesisVoice(language: "fr-FR")
        bouche.speak(u)
    }

    // MARK: Envoyer les réglages

    var relie: Bool { if case .relie = lien { return true }; return false }

    func appliquer(_ r: Avis.Prochain) async {
        guard let c = client else { message = "Relie d'abord l'appareil."; return }
        var faits: [String] = [], rates: [String] = []
        for (nom, titre, voulu) in [("tv", "vitesse", r.vitesse), ("av", "ouverture", r.ouverture), ("iso", "ISO", r.iso)] where !voulu.isEmpty {
            do {
                let actuel = try await c.reglage(nom)
                guard let v = Reglages.plusProche(nom, voulu, dans: actuel.choix) else { rates.append(titre); continue }
                if v != actuel.valeur { try await c.regler(nom, v) }
                faits.append("\(titre) \(v)")
            } catch { rates.append(titre) }
        }
        var lignes: [String] = []
        if !faits.isEmpty { lignes.append("Réglé sur l'appareil : \(faits.joined(separator: ", ")).") }
        if !rates.isEmpty { lignes.append("Non réglé : \(rates.joined(separator: ", ")). Mets la molette sur M, puis réessaie.") }
        message = lignes.joined(separator: "\n")
    }

    #if DEBUG
    private func demo() {
        photos = []
        let taille = CGSize(width: 1200, height: 800)
        let image = UIGraphicsImageRenderer(size: taille).image { c in
            UIColor(Color.petrole).setFill(); c.fill(CGRect(origin: .zero, size: taille))
            UIColor.systemOrange.setFill(); c.cgContext.fillEllipse(in: CGRect(x: 430, y: 220, width: 340, height: 420))
        }
        var p = Photo()
        p.prise.vitesse = 1 / 500; p.prise.ouverture = 2.8; p.prise.iso = 800; p.prise.focale = 200
        p.sujet = Zone(x: 0.36, y: 0.27, l: 0.28, h: 0.53); p.nomSujet = "Chien"
        p.conseils = [.init(gravite: .probleme, titre: "Le sujet semble bougé", action: "Passe à 1/2000 ou plus rapide.")]
        p.avis = Avis(scene: "Chien qui court", verdict: "Passe à 1/2000 et attends qu'il soit à dix mètres.", reussi: ["Tu es à sa hauteur, le fond est propre."],
                      problemes: [.init(constat: "Les pattes avant sont floues.", solution: "Quatre fois plus vite suffit pour les figer.")],
                      reglages: .init(mode: "M", vitesse: "1/2000", ouverture: "2.8", iso: "auto", correction: "", autofocus: "Servo, animaux", objectif: ""),
                      placement: "Reste couché, soleil dans son dos.", idee: "Garde du sable flou tout près de l'objectif.")
        try? image.jpegData(compressionQuality: 0.9)?.write(to: fichier(p.id))
        photos = [p]; lien = .relie("Canon EOS R6 Mark II")
    }
    #endif
}
