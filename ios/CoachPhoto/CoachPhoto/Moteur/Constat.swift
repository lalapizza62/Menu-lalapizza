import Foundation

public struct Conseil: Codable, Equatable, Identifiable, Sendable {
    public enum Gravite: String, Codable, Sendable { case bien, attention, probleme }
    public var id: String { titre }
    public var gravite: Gravite, titre: String, action: String
}

/// Zone en proportions de l'image, origine en haut à gauche.
public struct Zone: Codable, Equatable, Sendable {
    public var x: Double, y: Double, l: Double, h: Double
    public init(x: Double, y: Double, l: Double, h: Double) { self.x = x; self.y = y; self.l = l; self.h = h }
}

public struct Mesures: Codable, Equatable, Sendable {
    public var brules = 0.0      // part de pixels blancs sans détail
    public var bouches = 0.0     // part de pixels noirs sans détail
    public var moyenne = 0.0     // 0 à 255
    public var netteteSujet = 0.0
    public var netteteReste = 0.0
}

/// Analyse immédiate, faite dans l'iPhone sans Internet.
public enum Constat {
    /// `gris` : un octet par pixel, ligne après ligne.
    public static func mesurer(gris: [UInt8], largeur: Int, hauteur: Int, sujet: Zone?) -> Mesures {
        var m = Mesures()
        guard largeur > 32, hauteur > 32, gris.count >= largeur * hauteur else { return m }
        let n = largeur * hauteur
        var somme = 0, clair = 0, noir = 0
        for i in 0..<n { let v = Int(gris[i]); somme += v; if v >= 253 { clair += 1 }; if v <= 3 { noir += 1 } }
        m.moyenne = Double(somme) / Double(n); m.brules = Double(clair) / Double(n); m.bouches = Double(noir) / Double(n)
        let z = sujet ?? Zone(x: 0.3, y: 0.3, l: 0.4, h: 0.4)
        var dedans: [Double] = [], dehors: [Double] = []
        let c = 16
        for by in stride(from: 1, to: hauteur - c - 1, by: c) {
            for bx in stride(from: 1, to: largeur - c - 1, by: c) {
                var s = 0.0, s2 = 0.0
                for y in by..<(by + c) {
                    for x in bx..<(bx + c) {
                        let i = y * largeur + x
                        let l = Double(4 * Int(gris[i]) - Int(gris[i - 1]) - Int(gris[i + 1]) - Int(gris[i - largeur]) - Int(gris[i + largeur]))
                        s += l; s2 += l * l
                    }
                }
                let k = Double(c * c), v = s2 / k - (s / k) * (s / k)
                let cx = Double(bx + c / 2) / Double(largeur), cy = Double(by + c / 2) / Double(hauteur)
                if cx >= z.x, cx <= z.x + z.l, cy >= z.y, cy <= z.y + z.h { dedans.append(v) } else { dehors.append(v) }
            }
        }
        m.netteteSujet = centile(dedans); m.netteteReste = centile(dehors)
        return m
    }

    // Les zones les plus détaillées suffisent : un pelage lisse n'est pas flou pour autant.
    private static func centile(_ v: [Double]) -> Double {
        guard !v.isEmpty else { return 0 }
        return v.sorted()[min(v.count - 1, Int(Double(v.count) * 0.9))]
    }

    public static func conseils(_ m: Mesures, _ p: PriseDeVue, sujetTrouve: Bool) -> [Conseil] {
        var r: [Conseil] = []
        let lent = p.vitesse.map { $0 > min(1 / 250, 1 / max(p.focale ?? 50, 1)) * 1.05 } ?? false
        if m.netteteSujet < 40 {
            let rapide = p.vitesse.map { Reglages.vitesseStandard($0 / 4) }
            if lent, let rapide {
                r.append(.init(gravite: .probleme, titre: "Le sujet semble bougé", action: "Passe à \(rapide) ou plus rapide."))
            } else if m.netteteReste > 120 {
                r.append(.init(gravite: .probleme, titre: "La netteté est partie dans le décor", action: "Réduis la zone AF et place-la sur le sujet."))
            } else {
                r.append(.init(gravite: .attention, titre: "Le sujet semble doux", action: "Zoome sur l'œil pour vérifier. Reste en Servo AF."))
            }
        } else if sujetTrouve, m.netteteReste > m.netteteSujet * 4, m.netteteReste > 400 {
            r.append(.init(gravite: .attention, titre: "Le décor est plus net que le sujet", action: "Vérifie que le collimateur suit bien l'œil."))
        }
        if m.brules > 0.05 {
            r.append(.init(gravite: .probleme, titre: "\(Int((m.brules * 100).rounded())) % de l'image est brûlée", action: "Baisse la correction d'exposition de 1 cran."))
        } else if m.brules > 0.015 {
            r.append(.init(gravite: .attention, titre: "Des zones claires sont brûlées", action: "Baisse la correction de 1/3 à 2/3."))
        }
        if m.moyenne < 45, m.brules < 0.005 {
            r.append(.init(gravite: .attention, titre: "La photo est sombre", action: "Si ce n'est pas voulu, monte la correction de 1 cran."))
        } else if m.bouches > 0.2 {
            r.append(.init(gravite: .attention, titre: "De grandes zones sont noires", action: "Tourne autour du sujet pour chercher la lumière."))
        }
        if let i = p.iso, i >= 12800 {
            r.append(.init(gravite: .attention, titre: "ISO \(i), le grain se verra", action: "Ouvre le diaphragme ou rapproche-toi de la lumière."))
        }
        if r.isEmpty { r.append(.init(gravite: .bien, titre: "Technique correcte", action: "Exposition et netteté sans défaut visible.")) }
        return r
    }
}

extension Reglages {
    static let vitesses = [30, 60, 125, 250, 500, 1000, 2000, 4000, 8000]
    static func vitesseStandard(_ s: Double) -> String {
        "1/\(vitesses.first { Double($0) >= 1 / s * 0.95 } ?? 8000)"
    }
}
