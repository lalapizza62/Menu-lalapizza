import SwiftUI

enum ErgoFamily: String, CaseIterable, Identifiable {
    case rowErg = "Rameur"
    case bikeErg = "BikeErg"
    case skiErg = "SkiErg"
    case assaultBike = "AssaultBike"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .rowErg: "figure.rower"
        case .bikeErg, .assaultBike: "bicycle"
        case .skiErg: "figure.skiing.downhill"
        }
    }
    var subtitle: String {
        switch self {
        case .rowErg: "Concept2 RowErg, Model C, D et E"
        case .bikeErg: "Concept2 BikeErg"
        case .skiErg: "Concept2 SkiErg2"
        case .assaultBike: "Classic, Pro, Elite et Pro X selon le guide"
        }
    }
}

enum ErgoVideoKind: String, CaseIterable, Identifiable {
    case maintenance = "Entretien"
    case replacement = "Remplacement"
    case adjustment = "Réglage"
    case assembly = "Montage"
    case transport = "Transport"
    var id: String { rawValue }
}

struct ErgoMaintenanceVideo: Identifiable {
    let id: String
    let family: ErgoFamily
    let kind: ErgoVideoKind
    let frenchTitle: String
    let originalTitle: String
    let explanation: String
    let sourceName: String
    let videoURL: URL
}

enum ErgoMaintenanceCatalog {
    private static func video(_ id: String, _ family: ErgoFamily, _ kind: ErgoVideoKind,
                              _ frenchTitle: String, _ originalTitle: String,
                              _ explanation: String, _ source: String = "Concept2") -> ErgoMaintenanceVideo {
        ErgoMaintenanceVideo(id: id, family: family, kind: kind, frenchTitle: frenchTitle,
                             originalTitle: originalTitle, explanation: explanation,
                             sourceName: source,
                             videoURL: URL(string: "https://www.youtube.com/watch?v=\(id)")!)
    }

    static let videos: [ErgoMaintenanceVideo] = [
        video("B6L1lT1Lvwg", .rowErg, .maintenance, "Entretien régulier du rameur", "RowErg Maintenance", "Nettoyage du rail, huilage de la chaîne, inspection périodique, réglage du retour et dépoussiérage du volant."),
        video("jyG_KEumnk4", .rowErg, .assembly, "Monter le RowErg à pieds standard", "RowErg with Standard Legs Assembly", "Pose des pieds avant et contrôle du montage d'un RowErg standard."),
        video("8hwm17i7UYw", .rowErg, .assembly, "Monter le RowErg à pieds hauts", "RowErg with Tall Legs Assembly", "Montage de la version surélevée avec les pieds avant et arrière."),
        video("_mNfhPz0M3U", .rowErg, .assembly, "Assembler le rail et le bloc volant", "Connecting the Monorail End with the Flywheel End", "Connexion correcte des deux parties avec le mécanisme Framelock."),
        video("HaeTjlyM0Bo", .rowErg, .assembly, "Installer le support de téléphone", "RowErg Device Holder Assembly", "Montage du support d'appareil intégré au bras du moniteur."),
        video("caSRrVw0BoI", .rowErg, .transport, "Démonter et remettre le rameur en carton", "Reboxing a RowErg", "Démontage et emballage pour un transport ou une expédition."),
        video("PVn3VgKatXM", .rowErg, .replacement, "Changer chaîne, axe, pignon et sandow", "Drivetrain Assembly RowErg/C/D/E", "Démontage de la transmission et remplacement de la chaîne, de l'axe, du pignon et du cordon de rappel."),
        video("w6piXXhgEII", .rowErg, .replacement, "Changer les sangles de pieds", "Foot Strap Replacement", "Dépose et remplacement des deux sangles de maintien des pieds."),
        video("RF0ljyiM5Ys", .rowErg, .replacement, "Changer les repose-pieds", "Foot Stretcher and Foot Belly Replacement", "Remplacement des repose-pieds réglables et de leurs supports."),
        video("2r88ZYelSyc", .rowErg, .replacement, "Changer la bobine génératrice", "Generator Coil Replacement", "Dépose de la bobine, passage du câble et raccordement au moniteur."),
        video("dbUnspG_rRU", .rowErg, .replacement, "Changer les roulettes du siège", "Seat Roller Replacement", "Remplacement des roulettes supérieures et inférieures du siège."),
        video("sc3X7te2xfg", .rowErg, .adjustment, "Régler la tension du sandow", "Shock Cord Adjustment", "Retendre le cordon de rappel lorsque la poignée ne revient plus correctement."),
        video("6AUpuzlCTyE", .rowErg, .replacement, "Changer le sandow de rappel", "Shock Cord Replacement", "Remplacement complet du cordon élastique de retour."),

        video("kHgtaHQVjAo", .bikeErg, .maintenance, "Entretien régulier du BikeErg", "BikeErg Maintenance", "Nettoyage, contrôle des pédales et manivelles, visserie, volant et calibration après dépoussiérage."),
        video("iPxb6WO6O4c", .bikeErg, .assembly, "Monter un BikeErg", "BikeErg Assembly", "Montage des pieds, du guidon, du moniteur et de la manivelle."),
        video("Ux0HUbZJewI", .bikeErg, .replacement, "Changer l'axe de pédalier", "Crank Axle Replacement", "Remplacement de l'ancien axe ; concerne surtout les machines fabriquées avant le 10 décembre 2018."),
        video("JKUfScSmnxU", .bikeErg, .assembly, "Ajouter le support de téléphone/tablette", "Device Holder Retrofit", "Installation du support récent sur un BikeErg plus ancien."),
        video("wQrrsh3bj-E", .bikeErg, .replacement, "Remplacer le support par le bras central du PM", "Replacing Device Holder with Monitor Mount", "Retrait du support d'appareil et recentrage du moniteur."),
        video("7Cs3yrIQJak", .bikeErg, .transport, "Démonter et remettre le BikeErg en carton", "Reboxing a BikeErg", "Démontage et emballage pour le déplacement ou l'expédition."),

        video("JXBIQlifcbc", .skiErg, .maintenance, "Entretien régulier du SkiErg", "SkiErg2 Maintenance", "Détordre et inspecter les cordes, contrôler poulies et fixations, nettoyer poignées et volant."),
        video("ucXU3BfnnFM", .skiErg, .assembly, "Monter le SkiErg sur son socle", "How To Assemble a SkiErg and Floor Stand", "Assemblage du SkiErg2 avec son support autoportant."),
        video("s4YD4DyrUg8", .skiErg, .assembly, "Monter et fixer le SkiErg au mur", "How To Assemble and Wall Mount a SkiErg", "Assemblage et fixation murale ; adapter les fixations au type de mur."),
        video("mfItEV68TxY", .skiErg, .replacement, "Changer les cordes et les poignées", "Handle Cord Replacement", "Remplacement des cordes de traction et remontage des poignées."),
        video("PbRMyDFaozg", .skiErg, .replacement, "Changer les sandows de rappel", "Shock Cord Replacement", "Remplacement des cordons élastiques internes qui ramènent les poignées."),
        video("f_FkVQF0w1Q", .skiErg, .replacement, "Changer la bobine du capteur", "Sensor Coil Replacement", "Remplacement du capteur qui transmet le mouvement du volant au moniteur."),
        video("5xs1HMZmX8E", .skiErg, .replacement, "Changer le volant et les poulies d'enroulement", "Flywheel and Spool Replacement", "Dépose du bloc volant et remplacement de l'ensemble volant/bobines."),
        video("f4vswGL0fB4", .skiErg, .transport, "Démonter et remettre le SkiErg en carton", "Reboxing a SkiErg", "Démontage et emballage du SkiErg2 pour le transport."),

        video("ape1oXNYMLA", .assaultBike, .maintenance, "Nettoyer et entretenir les chaînes", "Proper AssaultBike Chain Maintenance", "Méthode officielle pour nettoyer, lubrifier et préserver les chaînes.", "Assault Fitness"),
        video("tLHPC72odwA", .assaultBike, .replacement, "Régler et remplacer la chaîne du Classic", "AirBike Classic Chain Replacement", "Dépose du carter, réglage de tension puis retrait et remplacement de la chaîne.", "Assault Fitness"),
        video("cJGKMYqq740", .assaultBike, .maintenance, "Entretien général de l'Assault AirBike", "Assault AirBike Maintenance", "Contrôles périodiques, nettoyage, serrage et entretien général d'un AssaultBike à chaînes.", "D8 Fitness")
    ]

    static let officialPages: [(String, URL)] = [
        ("Chaîne YouTube Concept2 USA", URL(string: "https://www.youtube.com/@concept2usa")!),
        ("Assistance RowErg Concept2", URL(string: "https://www.concept2.com/support/indoor-rowers/rowerg/how-to-videos")!),
        ("Assistance BikeErg Concept2", URL(string: "https://www.concept2.com/support/bikeerg/how-to-videos")!),
        ("Assistance SkiErg2 Concept2", URL(string: "https://www.concept2.com/support/skierg/skierg2/how-to-videos")!),
        ("Notices et pièces Assault Fitness", URL(string: "https://assaultfitness.de/gb/content/13/manuals")!),
        ("Guide chaîne longue AssaultBike", URL(string: "https://sportsmith.com/support/guides/assault-airbike-how-to-replace-the-long-chain-hub-to-fan-left-side/")!),
        ("Guide chaîne courte AssaultBike", URL(string: "https://sportsmith.com/support/guides/assault-airbike-how-to-replace-the-short-chain-crank-to-hub-right-side/")!),
        ("Guide boîtier de pédalier AssaultBike", URL(string: "https://sportsmith.com/support/guides/assault-airbike-replacing-the-bottom-bracket/")!)
    ]
}

struct ErgoMaintenanceHomeView: View {
    var body: some View {
        List {
            Section {
                Text("Vidéos classées par appareil, avec le titre traduit et le but de chaque intervention. Le lien ouvre la vidéo originale dans YouTube ou Safari.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Section("Appareils") {
                ForEach(ErgoFamily.allCases) { family in
                    NavigationLink { ErgoVideoListView(family: family) } label: {
                        HStack(spacing: 14) {
                            Image(systemName: family.symbol).font(.title2).frame(width: 44, height: 44)
                                .foregroundStyle(.white).background(GymStyle.orange.gradient, in: RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(family.rawValue).font(.headline)
                                Text(family.subtitle).font(.caption).foregroundStyle(.secondary)
                                Text("\(ErgoMaintenanceCatalog.videos.filter { $0.family == family }.count) vidéos")
                                    .font(.caption2.bold()).foregroundStyle(GymStyle.orange)
                            }
                        }.padding(.vertical, 5)
                    }
                }
            }
            Section("Documentation complémentaire") {
                ForEach(ErgoMaintenanceCatalog.officialPages.indices, id: \.self) { index in
                    Link(destination: ErgoMaintenanceCatalog.officialPages[index].1) {
                        Label(ErgoMaintenanceCatalog.officialPages[index].0, systemImage: "arrow.up.right.square")
                    }
                }
            }
            Section {
                Label("Toujours identifier le modèle et son numéro de série avant de commander une pièce. Les versions d'un même appareil peuvent utiliser des procédures différentes.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote).foregroundStyle(.orange)
            }
        }
        .navigationTitle("Entretien ergos")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ErgoVideoListView: View {
    let family: ErgoFamily
    @State private var search = ""
    @State private var selectedKind: ErgoVideoKind?

    private var filtered: [ErgoMaintenanceVideo] {
        ErgoMaintenanceCatalog.videos.filter { video in
            video.family == family && (selectedKind == nil || video.kind == selectedKind) &&
            (search.isEmpty || video.frenchTitle.localizedCaseInsensitiveContains(search) ||
             video.originalTitle.localizedCaseInsensitiveContains(search) ||
             video.explanation.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        filterButton("Toutes", kind: nil)
                        ForEach(ErgoVideoKind.allCases) { kind in
                            if ErgoMaintenanceCatalog.videos.contains(where: { $0.family == family && $0.kind == kind }) {
                                filterButton(kind.rawValue, kind: kind)
                            }
                        }
                    }.padding(.vertical, 2)
                }
            }
            Section("\(filtered.count) vidéo\(filtered.count > 1 ? "s" : "")") {
                ForEach(filtered) { video in ErgoVideoRow(video: video) }
            }
        }
        .navigationTitle(family.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Chaîne, axe, sandow…")
    }

    private func filterButton(_ title: String, kind: ErgoVideoKind?) -> some View {
        let selected = selectedKind == kind
        return Button(title) { selectedKind = kind }
            .font(.caption.bold()).padding(.horizontal, 13).padding(.vertical, 8)
            .foregroundStyle(selected ? .white : GymStyle.orange)
            .background(selected ? GymStyle.orange : Color.secondary.opacity(0.14), in: Capsule())
            .buttonStyle(.plain)
    }
}

private struct ErgoVideoRow: View {
    let video: ErgoMaintenanceVideo
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text(video.frenchTitle).font(.headline)
                Spacer(minLength: 8)
                Text(video.kind.rawValue).font(.caption2.bold()).padding(.horizontal, 8).padding(.vertical, 4)
                    .foregroundStyle(GymStyle.orange).background(GymStyle.orange.opacity(0.12), in: Capsule())
            }
            Text(video.originalTitle).font(.caption).foregroundStyle(.secondary)
            Text(video.explanation).font(.subheadline)
            Link(destination: video.videoURL) {
                Label("Voir la vidéo · \(video.sourceName)", systemImage: "play.rectangle.fill")
                    .font(.subheadline.bold()).foregroundStyle(.white).frame(maxWidth: .infinity)
                    .padding(.vertical, 11).background(Color.red, in: RoundedRectangle(cornerRadius: 11))
            }
        }.padding(.vertical, 7)
    }
}
