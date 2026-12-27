import Foundation

/// Réglages utilisés pour une photo.
public struct PriseDeVue: Codable, Equatable, Sendable {
    public var boitier: String?, objectif: String?
    public var vitesse: Double?      // secondes
    public var ouverture: Double?
    public var iso: Int?
    public var focale: Double?
    public var correction: Double?
    public init() {}

    public var texteVitesse: String? { vitesse.map(Self.texte(vitesse:)) }
    public static func texte(vitesse v: Double) -> String { v >= 0.3 ? "\(Self.court(v)) s" : "1/\(Int((1 / v).rounded()))" }
    public static func court(_ x: Double) -> String { x == x.rounded() ? String(Int(x)) : String(format: "%.1f", x) }
    public var resume: [String] {
        [texteVitesse, ouverture.map { "f/" + Self.court($0) }, iso.map { "ISO \($0)" }, focale.map { "\(Int($0.rounded())) mm" }].compactMap { $0 }
    }

    /// Complète avec les valeurs que l'appareil annonce lui-même.
    public mutating func completer(_ e: [String: String]) {
        if vitesse == nil, let t = e["tv"] { vitesse = Reglages.secondes(t) }
        if ouverture == nil, let a = e["av"] { ouverture = Reglages.nombre(a) }
        if iso == nil, let i = e["iso"] { iso = Reglages.nombre(i).map(Int.init) }
    }

    /// Lit les données EXIF d'un JPEG, même incomplet.
    public init(jpeg: Data) {
        self.init()
        let b = [UInt8](jpeg)
        func ok(_ i: Int, _ n: Int) -> Bool { i >= 0 && n >= 0 && i <= b.count - n }
        guard ok(0, 4), b[0] == 0xFF, b[1] == 0xD8 else { return }
        var p = 2
        while ok(p, 10), b[p] == 0xFF, b[p + 1] != 0xDA {
            let n = Int(b[p + 2]) << 8 | Int(b[p + 3])
            if b[p + 1] == 0xE1, Array(b[(p + 4)..<(p + 8)]) == Array("Exif".utf8) { lireTIFF(b, p + 10, ok); return }
            p += 2 + max(n, 2)
        }
    }

    private mutating func lireTIFF(_ b: [UInt8], _ base: Int, _ ok: (Int, Int) -> Bool) {
        guard ok(base, 8) else { return }
        let petit = b[base] == 0x49
        func u(_ i: Int, _ n: Int) -> Int {
            guard ok(i, n) else { return 0 }
            return (0..<n).reduce(0) { $0 | Int(b[i + $1]) << (8 * (petit ? $1 : n - 1 - $1)) }
        }
        func dossier(_ debut: Int, _ niveau: Int) {
            guard niveau < 3, ok(debut, 2) else { return }
            for k in 0..<u(debut, 2) {
                let e = debut + 2 + 12 * k
                guard ok(e, 12) else { return }
                let type = u(e + 2, 2), nb = u(e + 4, 4), ptr = base + u(e + 8, 4)
                var fraction: Double? {
                    guard ok(ptr, 8) else { return nil }
                    let h = type == 10 ? Double(Int32(truncatingIfNeeded: u(ptr, 4))) : Double(u(ptr, 4))
                    let d = Double(u(ptr + 4, 4)); return d == 0 ? nil : h / d
                }
                var chaine: String? {
                    let s = nb > 4 ? ptr : e + 8
                    guard nb < 200, ok(s, nb) else { return nil }
                    return String(decoding: b[s..<(s + nb)].prefix { $0 != 0 }, as: UTF8.self).trimmingCharacters(in: .whitespaces)
                }
                switch u(e, 2) {
                case 0x0110: boitier = chaine
                case 0x829A: vitesse = fraction.flatMap { $0 > 0 ? $0 : nil }
                case 0x829D: ouverture = fraction.flatMap { $0 > 0 ? $0 : nil }
                case 0x8827: iso = type == 4 ? u(e + 8, 4) : u(e + 8, 2)
                case 0x9204: correction = fraction
                case 0x920A: focale = fraction.flatMap { $0 > 0 ? $0 : nil }
                case 0xA434: objectif = chaine
                case 0x8769: dossier(ptr, niveau + 1)
                default: break
                }
            }
        }
        dossier(base + u(base + 4, 4), 0)
    }
}

/// Passage entre l'écriture humaine (1/2000, 2.8) et celle du Canon (1/2000, 0"5, f2.8).
public enum Reglages {
    public static func nombre(_ t: String) -> Double? {
        Double(t.lowercased().replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." })
    }
    public static func secondes(_ t: String) -> Double? {
        let s = t.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: ".").lowercased()
        if let r = s.range(of: "1/") { return Double(s[r.upperBound...].prefix { $0.isNumber || $0 == "." }).flatMap { $0 > 0 ? 1 / $0 : nil } }
        if s.contains("\"") { return Double(s.replacingOccurrences(of: "\"", with: ".").trimmingCharacters(in: CharacterSet(charactersIn: "."))) }
        return Double(s.replacingOccurrences(of: "s", with: ""))
    }
    /// Choisit, parmi ce que l'appareil accepte, la valeur la plus proche de celle demandée.
    public static func plusProche(_ nom: String, _ voulu: String, dans choix: [String]) -> String? {
        if nom == "iso", voulu.lowercased().contains("auto") { return choix.first { $0.lowercased() == "auto" } }
        let lire: (String) -> Double? = nom == "tv" ? secondes : nombre
        guard let v = lire(voulu), v > 0 else { return nil }
        let candidats = choix.compactMap { c in lire(c).flatMap { $0 > 0 ? (c, abs(log($0 / v))) : nil } }
        guard let m = candidats.min(by: { $0.1 < $1.1 }), m.1 < 0.5 else { return nil }
        return m.0
    }
}
