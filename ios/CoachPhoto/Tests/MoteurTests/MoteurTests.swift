import XCTest
@testable import Moteur

final class MoteurTests: XCTestCase {
    func testAdresse() {
        XCTAssertEqual(AdresseCanon(texte: " 192.168.1.2 "), AdresseCanon(hote: "192.168.1.2"))
        XCTAssertEqual(AdresseCanon(texte: "http://10.0.0.4:8081/ccapi"), AdresseCanon(hote: "10.0.0.4", port: 8081))
        XCTAssertEqual(AdresseCanon(texte: "https://10.0.0.4"), AdresseCanon(hote: "10.0.0.4", port: 443, https: true))
        XCTAssertNil(AdresseCanon(texte: "  "))
    }
    func testReglagesProches() {
        let tv = ["30\"", "0\"5", "1/250", "1/2000", "1/8000"]
        XCTAssertEqual(Reglages.plusProche("tv", "1/1600", dans: tv), "1/2000")
        XCTAssertEqual(Reglages.plusProche("tv", "0.5 s", dans: tv), "0\"5")
        XCTAssertEqual(Reglages.secondes("30\""), 30)
        XCTAssertNil(Reglages.plusProche("tv", "1/60", dans: tv), "trop loin : ne rien régler")
        XCTAssertEqual(Reglages.plusProche("av", "f/2.8", dans: ["f2.8", "f4.0"]), "f2.8")
        XCTAssertEqual(Reglages.plusProche("iso", "Auto", dans: ["auto", "100"]), "auto")
        XCTAssertNil(Reglages.plusProche("av", "", dans: ["f2.8"]))
        XCTAssertNil(Reglages.plusProche("tv", "1/2000", dans: []))
    }
    func testRafale() {
        XCTAssertEqual(ClientCanon.plusRecente(["/a/1.JPG", "/a/2.JPG", "/a/2.CR3"]), "/a/2.JPG")
        XCTAssertEqual(ClientCanon.plusRecente(["/a/1.CR3"]), "/a/1.CR3")
        XCTAssertNil(ClientCanon.plusRecente(["/a/1.MP4"]))
    }
    func testExifAbime() {
        for n in [0, 3, 12, 40] { XCTAssertNil(PriseDeVue(jpeg: Data([0xFF, 0xD8, 0xFF, 0xE1, 0xFF, 0xFF, 0x45, 0x78, 0x69, 0x66, 0, 0, 0x49, 0x49] + [UInt8](repeating: 255, count: n))).iso) }
    }
    private func damier(_ flou: Bool, base: Int = 90) -> [UInt8] {
        (0..<(320 * 240)).map { i in let x = i % 320, y = i / 320; return UInt8(flou ? base + (x + y) / 12 : ((x / 3 + y / 3) % 2 == 0 ? base : base + 70)) }
    }
    func testConstat() {
        var p = PriseDeVue(); p.vitesse = 1 / 60; p.focale = 200; p.iso = 400
        var m = Constat.mesurer(gris: damier(true), largeur: 320, hauteur: 240, sujet: nil)
        XCTAssertTrue(Constat.conseils(m, p, sujetTrouve: true)[0].action.contains("1/250"))
        p.vitesse = 1 / 2000
        m = Constat.mesurer(gris: damier(false), largeur: 320, hauteur: 240, sujet: nil)
        XCTAssertEqual(Constat.conseils(m, p, sujetTrouve: true).map(\.gravite), [.bien])
        m = Constat.mesurer(gris: [UInt8](repeating: 255, count: 320 * 240), largeur: 320, hauteur: 240, sujet: nil)
        XCTAssertTrue(Constat.conseils(m, p, sujetTrouve: false).contains { $0.titre.contains("brûlée") })
    }
    func testCoach() throws {
        let c = Coach(cle: "k", modele: .precis, materiel: "R6")
        let r = try c.requete(jpeg: Data([1, 2]), prise: PriseDeVue(), mesures: Mesures(), precedent: nil)
        let o = try JSONSerialization.jsonObject(with: r.httpBody!) as! [String: Any]
        XCTAssertEqual(o["model"] as? String, "claude-opus-5-6"); XCTAssertEqual(o["fallbacks"] as? String, "default")
        let avis = #"{"scene":"Chien","verdict":"Plus vite","reussi":[],"problemes":[{"constat":"a","solution":"b"}],"reglages":{"mode":"M","vitesse":"1/2000","ouverture":"2.8","iso":"auto","correction":"","autofocus":"","objectif":""},"placement":"","idee":""}"#
        func rep(_ s: String) -> Data { try! JSONSerialization.data(withJSONObject: ["stop_reason": s, "content": [["type": "thinking", "thinking": ""], ["type": "text", "text": avis]]] as [String: Any]) }
        XCTAssertEqual(try Coach.lire(rep("end_turn"), code: 200).reglages.vitesse, "1/2000")
        XCTAssertThrowsError(try Coach.lire(rep("max_tokens"), code: 200)) { XCTAssertEqual($0 as? ErreurCoach, .incomplet) }
        XCTAssertThrowsError(try Coach.lire(rep("refusal"), code: 200)) { XCTAssertEqual($0 as? ErreurCoach, .refus) }
        XCTAssertThrowsError(try Coach.lire(Data(), code: 401)) { XCTAssertEqual($0 as? ErreurCoach, .cle) }
    }
    /// Parcours complet contre faux_canon.py, si CANON_TEST donne ses adresses.
    func testParcoursComplet() async throws {
        guard let a = ProcessInfo.processInfo.environment["CANON_TEST"] else { throw XCTSkip("CANON_TEST absent") }
        for port in a.split(separator: ",").compactMap({ Int($0) }) {
            let t = await ClientCanon.chercher([.init(hote: "127.0.0.1", port: 9), .init(hote: "127.0.0.1", port: port)], identifiant: "admin", motDePasse: "secret")
            let (c, nom) = try XCTUnwrap(t); XCTAssertEqual(nom, "Canon EOS R6 Mark II")
            let vide = try await c.attendre(); XCTAssertNil(vide)
            let e = try await c.attendre()
            let lieu = try XCTUnwrap(ClientCanon.plusRecente(try XCTUnwrap(e).ajouts)); XCTAssertTrue(lieu.hasSuffix("IMG_0002.JPG"))
            let image = try await c.image(lieu); XCTAssertGreaterThan(image.count, 1000)
            let p = PriseDeVue(jpeg: try await c.entete(lieu))
            XCTAssertEqual(p.resume, ["1/500", "f/2.8", "ISO 1600", "135 mm"])
            let tv = try await c.reglage("tv")
            try await c.regler("tv", try XCTUnwrap(Reglages.plusProche("tv", "1/2000", dans: tv.choix)))
            let apres = try await c.reglage("tv"); XCTAssertEqual(apres.valeur, "1/2000")
            do { try await c.regler("tv", "1/3"); XCTFail("devait échouer") } catch { XCTAssertEqual(error as? ErreurCanon, .reponse(400, "Invalid parameter")) }
        }
    }
}
