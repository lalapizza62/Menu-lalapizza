import SwiftUI

struct JournalView: View {
    @EnvironmentObject private var studio: Studio
    var body: some View {
        NavigationStack {
            List {
                ForEach(studio.photos) { p in
                    NavigationLink(value: p.id) {
                        HStack(spacing: 12) {
                            if let i = studio.image(p)?.preparingThumbnail(of: CGSize(width: 240, height: 160)) {
                                Image(uiImage: i).resizable().scaledToFill().frame(width: 84, height: 58).clipShape(.rect(cornerRadius: 6))
                            }
                            VStack(alignment: .leading) {
                                Text(p.avis?.scene ?? p.conseils.first?.titre ?? "Photo").font(.headline)
                                Text(p.date.formatted(.dateTime.day().month().hour().minute().locale(Locale(identifier: "fr_FR")))).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { l in studio.supprimer(l.map { studio.photos[$0].id }) }
            }
            .overlay { if studio.photos.isEmpty { ContentUnavailableView("Aucune photo", systemImage: "photo.stack", description: Text("Tes 200 dernières photos analysées se rangent ici.")) } }
            .navigationTitle("Journal")
            .navigationDestination(for: UUID.self) { id in
                if let p = studio.photos.first(where: { $0.id == id }) {
                    ScrollView { FichePhoto(photo: p).padding(.bottom, 24) }.navigationTitle(p.avis?.scene ?? "Photo").navigationBarTitleDisplayMode(.inline)
                }
            }
        }
    }
}

struct ReglagesView: View {
    @EnvironmentObject private var studio: Studio
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Clé API", text: $studio.cle).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Picker("Coach", selection: $studio.modele) {
                        Text("Précis").tag(ModeleIA.precis); Text("Rapide").tag(ModeleIA.rapide)
                    }
                    Toggle("Analyser chaque photo", isOn: $studio.auto)
                    Toggle("Dire le conseil à voix haute", isOn: $studio.voix)
                    Stepper("Limite : \(studio.limite) par jour", value: $studio.limite, in: 10...1000, step: 10)
                } header: { Text("Coach") } footer: {
                    Text("Chaque analyse envoie la photo réduite à Claude et coûte de l'argent sur ton compte API. « Rapide » est moins cher et moins fin. Aujourd'hui : \(studio.compte).")
                }
                Section {
                    TextField("Appareil et objectifs", text: $studio.materiel, axis: .vertical)
                } header: { Text("Mon matériel") } footer: { Text("Ajoute l'ouverture maximale de chaque objectif, par exemple 70-200 mm f/2.8.") }
                Section {
                    TextField("Adresse (facultatif)", text: $studio.adresse).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Identifiant (si demandé)", text: $studio.identifiant).textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Mot de passe (si demandé)", text: $studio.motDePasse)
                } header: { Text("Canon") } footer: { Text("L'app cherche l'appareil toute seule. Entre l'adresse affichée par le Canon seulement si elle ne le trouve pas.") }
            }
            .navigationTitle("Réglages")
        }
    }
}

struct AideView: View {
    @Environment(\.dismiss) private var fermer
    private let etapes = [
        ("Active le pilotage une seule fois", "Canon demande d'activer la Camera Control API (CCAPI) depuis un ordinateur, avec son outil pour développeurs et un câble USB."),
        ("Allume le partage de connexion", "Sur l'iPhone : Réglages, Partage de connexion. L'iPhone garde ainsi Internet pour le coach."),
        ("Connecte le Canon à l'iPhone", "Dans le menu réseau du Canon, choisis la Camera Control API, puis le Wi-Fi de ton iPhone."),
        ("Touche Relier", "Accepte l'accès au réseau local. Garde l'app ouverte à l'écran pendant la séance."),
        ("Déclenche", "Le premier constat arrive dès que la photo est reçue, l'avis du coach suit. En rafale, seule la dernière photo est commentée."),
    ]
    var body: some View {
        NavigationStack {
            List(Array(etapes.enumerated()), id: \.offset) { n, e in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(n + 1)").font(.title2.bold()).foregroundStyle(Color.corail)
                    VStack(alignment: .leading, spacing: 4) { Text(e.0).font(.headline); Text(e.1).foregroundStyle(.secondary) }
                }.padding(.vertical, 4)
            }
            .navigationTitle("Relier le Canon").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Fermer") { fermer() } }
        }
    }
}
