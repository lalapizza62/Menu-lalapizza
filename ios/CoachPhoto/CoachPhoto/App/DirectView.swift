import PhotosUI
import SwiftUI

struct DirectView: View {
    @EnvironmentObject private var studio: Studio
    @State private var choix: PhotosPickerItem?
    @State private var aide = false

    var body: some View {
        NavigationStack {
            Group {
                if let p = studio.photos.first {
                    ScrollView { FichePhoto(photo: p).padding(.bottom, 24) }
                } else {
                    ContentUnavailableView {
                        Label("Prends une photo", systemImage: "camera")
                    } description: {
                        Text("Relie le Canon et déclenche : l'avis s'affiche ici tout seul. Tu peux aussi choisir une photo de l'iPhone.")
                    } actions: {
                        Button("Relier le Canon") { studio.relier() }.buttonStyle(.borderedProminent)
                        Button("Comment faire ?") { aide = true }
                    }
                }
            }
            .navigationTitle("Coach photo").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    PhotosPicker(selection: $choix, matching: .images) { Image(systemName: "photo.badge.plus") }
                        .accessibilityLabel("Choisir une photo de l'iPhone")
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { aide = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("Aide à la connexion")
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { Etat() }
            .sheet(isPresented: $aide) { AideView() }
            .onChange(of: choix) { _, c in
                guard let c else { return }
                choix = nil
                Task {
                    if let d = try? await c.loadTransferable(type: Data.self) { await studio.importer(d) }
                    else { studio.message = "Cette photo n'a pas pu être ouverte." }
                }
            }
            .alert("Coach photo", isPresented: Binding(get: { studio.message != nil }, set: { if !$0 { studio.message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(studio.message ?? "") }
        }
    }
}

private struct Etat: View {
    @EnvironmentObject private var studio: Studio
    var body: some View {
        HStack(spacing: 10) {
            switch studio.lien {
            case .coupe: Text("Canon non relié")
            case .cherche: ProgressView().tint(.white); Text("Recherche du Canon…")
            case .relie(let n): Image(systemName: "checkmark.circle.fill"); Text(n)
            case .erreur(let m): Image(systemName: "exclamationmark.triangle.fill"); Text(m).font(.footnote)
            }
            Spacer(minLength: 8)
            Button(studio.lien == .coupe ? "Relier" : "Couper") { studio.lien == .coupe ? studio.relier() : studio.couper() }
                .buttonStyle(.bordered).tint(.white)
        }
        .font(.subheadline.weight(.medium)).foregroundStyle(.white)
        .padding(.horizontal).padding(.vertical, 8).background(Color.petrole)
    }
}

struct FichePhoto: View {
    @EnvironmentObject private var studio: Studio
    let photo: Photo
    @State private var envoi = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let i = studio.image(photo) {
                Image(uiImage: i).resizable().scaledToFit().overlay { cadre }.accessibilityLabel("Photo analysée")
            }
            VStack(alignment: .leading, spacing: 20) {
                if !photo.prise.resume.isEmpty {
                    HStack { ForEach(photo.prise.resume, id: \.self) { Text($0).frame(maxWidth: .infinity) } }
                        .font(.headline.monospacedDigit())
                }
                if let a = photo.avis { Text(a.verdict).font(.title.bold()).fixedSize(horizontal: false, vertical: true) }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(photo.conseils) { c in
                        Label {
                            VStack(alignment: .leading) { Text(c.titre).font(.headline); Text(c.action).foregroundStyle(.secondary) }
                        } icon: { Image(systemName: icone(c.gravite)).foregroundStyle(couleur(c.gravite)) }
                    }
                }
                suite
            }.padding(.horizontal)
        }
    }

    @ViewBuilder private var suite: some View {
        if let a = photo.avis { detail(a) }
        else if studio.enCours == photo.id { HStack(spacing: 10) { ProgressView(); Text("Le coach regarde la photo…") } }
        else if studio.cle.isEmpty { Text("Ajoute ta clé API dans Réglages pour recevoir l'avis détaillé du coach.").foregroundStyle(.secondary) }
        else {
            if let e = studio.erreurs[photo.id] { Text(e).foregroundStyle(.secondary) }
            Button("Demander l'avis du coach") { studio.demander(photo.id) }.buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder private func detail(_ a: Avis) -> some View {
        let r = a.reglages
        let lignes = [("Mode", r.mode), ("Vitesse", r.vitesse), ("Ouverture", r.ouverture.isEmpty ? "" : "f/" + r.ouverture.replacingOccurrences(of: "f/", with: "")),
                      ("ISO", r.iso), ("Correction", r.correction), ("Autofocus", r.autofocus), ("Objectif", r.objectif)].filter { !$0.1.isEmpty }
        if !lignes.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Pour la prochaine").font(.title3.bold())
                ForEach(lignes, id: \.0) { l in
                    HStack(alignment: .firstTextBaseline) { Text(l.0).foregroundStyle(.secondary); Spacer(); Text(l.1).fontWeight(.semibold).multilineTextAlignment(.trailing) }
                }
                if !(r.vitesse + r.ouverture + r.iso).isEmpty {
                    Button {
                        envoi = true; Task { await studio.appliquer(r); envoi = false }
                    } label: { Text(envoi ? "Envoi…" : "Régler le Canon").frame(maxWidth: .infinity) }
                        .buttonStyle(.borderedProminent).controlSize(.large).disabled(!studio.relie || envoi)
                    if !studio.relie { Text("Relie le Canon pour envoyer ces valeurs.").font(.footnote).foregroundStyle(.secondary) }
                }
            }
        }
        if !a.problemes.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("À corriger").font(.title3.bold())
                ForEach(Array(a.problemes.enumerated()), id: \.offset) { _, p in
                    VStack(alignment: .leading) { Text(p.constat).fontWeight(.semibold); Text(p.solution).foregroundStyle(.secondary) }
                }
            }
        }
        if !a.reussi.isEmpty { bloc("Réussi", a.reussi.joined(separator: "\n")) }
        if !a.placement.isEmpty { bloc("Où te mettre", a.placement) }
        if !a.idee.isEmpty { bloc("Pour sortir de l'ordinaire", a.idee) }
    }

    private func bloc(_ t: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 4) { Text(t).font(.title3.bold()); Text(s) }
    }

    @ViewBuilder private var cadre: some View {
        if let z = photo.sujet, let n = photo.nomSujet {
            GeometryReader { g in
                RoundedRectangle(cornerRadius: 4).stroke(.white, lineWidth: 2)
                    .overlay(alignment: .topLeading) { Text(n).font(.caption.bold()).padding(4).background(.black.opacity(0.6)).foregroundStyle(.white) }
                    .frame(width: z.l * g.size.width, height: z.h * g.size.height)
                    .offset(x: z.x * g.size.width, y: z.y * g.size.height)
            }
        }
    }
    private func icone(_ g: Conseil.Gravite) -> String {
        switch g { case .bien: return "checkmark.circle.fill"; case .attention: return "exclamationmark.circle.fill"; case .probleme: return "xmark.octagon.fill" }
    }
    private func couleur(_ g: Conseil.Gravite) -> Color {
        switch g { case .bien: return .green; case .attention: return .orange; case .probleme: return .red }
    }
}
