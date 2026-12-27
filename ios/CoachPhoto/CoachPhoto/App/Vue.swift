import UIKit
import Vision

/// Ce que l'iPhone voit tout seul dans la photo, en une fraction de seconde.
enum Vue {
    struct Resultat: Sendable { var mesures: Mesures; var sujet: Zone?; var nom: String? }

    static func analyser(_ jpeg: Data) -> Resultat? {
        guard let image = reduire(jpeg, cote: 1600)?.cgImage else { return nil }
        let l = image.width, h = image.height
        var gris = [UInt8](repeating: 0, count: l * h)
        let ok = gris.withUnsafeMutableBytes { m -> Bool in
            guard let c = CGContext(data: m.baseAddress, width: l, height: h, bitsPerComponent: 8, bytesPerRow: l,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            c.draw(image, in: CGRect(x: 0, y: 0, width: l, height: h)); return true
        }
        guard ok else { return nil }
        let (zone, nom) = sujet(image)
        return Resultat(mesures: Constat.mesurer(gris: gris, largeur: l, hauteur: h, sujet: zone), sujet: zone, nom: nom)
    }

    private static func sujet(_ image: CGImage) -> (Zone?, String?) {
        let visages = VNDetectFaceRectanglesRequest(), animaux = VNRecognizeAnimalsRequest()
        let personnes = VNDetectHumanRectanglesRequest(), regard = VNGenerateAttentionBasedSaliencyImageRequest()
        personnes.upperBodyOnly = false
        let main = VNImageRequestHandler(cgImage: image, options: [:])
        for r in [visages, animaux, personnes, regard] as [VNRequest] { try? main.perform([r]) }
        func aire(_ r: CGRect) -> CGFloat { r.width * r.height }
        if let v = visages.results?.max(by: { aire($0.boundingBox) < aire($1.boundingBox) }) { return (zone(v.boundingBox), "Visage") }
        if let a = animaux.results?.max(by: { aire($0.boundingBox) < aire($1.boundingBox) }) {
            return (zone(a.boundingBox), a.labels.first?.identifier == "Cat" ? "Chat" : "Chien")
        }
        if let p = personnes.results?.max(by: { aire($0.boundingBox) < aire($1.boundingBox) }) { return (zone(p.boundingBox), "Personne") }
        if let s = regard.results?.first?.salientObjects?.first { return (zone(s.boundingBox), nil) }
        return (nil, nil)
    }

    private static func zone(_ r: CGRect) -> Zone { Zone(x: r.minX, y: 1 - r.maxY, l: r.width, h: r.height) }

    static func reduire(_ data: Data, cote: CGFloat) -> UIImage? {
        guard let s = CGImageSourceCreateWithData(data as CFData, nil),
              let i = CGImageSourceCreateThumbnailAtIndex(s, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: cote] as CFDictionary) else { return nil }
        return UIImage(cgImage: i)
    }
}
