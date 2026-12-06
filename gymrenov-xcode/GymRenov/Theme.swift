import SwiftUI
import UIKit

// MARK: - Couleurs et style communs (mêmes teintes que l'appli GymRénov sur Claude)

extension GymStyle {
    /// Écran façon moniteur de rameur (#C7D0C0 sur le site)
    static let lcd = Color(red: 0.78, green: 0.816, blue: 0.753)
    static let lcdInk = Color(red: 0.086, green: 0.098, blue: 0.082)
    /// Surfaces du site : fond #0B0C0E, cartes #16181B, filets #2A2D32
    static let bezel = Color(red: 0.086, green: 0.094, blue: 0.106)
    static let background = Color(red: 0.043, green: 0.047, blue: 0.055)
    static let line = Color(red: 0.165, green: 0.176, blue: 0.196)
    /// Orange profond de la marque (#E4501B) et dégradé des boutons du site
    static let orangeDeep = Color(red: 0.894, green: 0.314, blue: 0.106)
    static let brandGradient = LinearGradient(colors: [Color(red: 1, green: 0.416, blue: 0.18), Color(red: 0.894, green: 0.314, blue: 0.106)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing)
    static let success = Color(red: 0.357, green: 0.816, blue: 0.541)    // #5BD08A
    static let warning = Color(red: 0.941, green: 0.753, blue: 0.384)    // #F0C062
    static let danger = Color(red: 1, green: 0.482, blue: 0.447)         // #FF7B72
}

/// Fond des écrans, comme le site : anthracite, quadrillage discret et halo orange.
struct GymBackdrop: View {
    var body: some View {
        ZStack {
            GymStyle.background
            Canvas { context, size in
                var path = Path()
                let step: CGFloat = 36
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y <= size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
                context.stroke(path, with: .color(Color.white.opacity(0.04)), lineWidth: 1)
            }
            .mask { LinearGradient(colors: [Color.black, Color.black.opacity(0)], startPoint: .top, endPoint: .bottom) }
            RadialGradient(colors: [GymStyle.orangeDeep.opacity(0.22), Color.clear], center: .topTrailing, startRadius: 0, endRadius: 420)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Titre de rubrique du site : petite barre orange et capitales condensées.
struct GymSectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5).fill(GymStyle.brandGradient).frame(width: 3, height: 14)
            Text(text.uppercased())
                .font(.system(size: 13, weight: .bold).width(.condensed))
                .tracking(1.2)
                .foregroundStyle(Color.white.opacity(0.85))
        }
    }
}

/// Afficheur LCD façon moniteur de rameur (même rendu que les compteurs du site).
struct GymMonitorPanel: View {
    let label: String
    let value: String
    var detail: String = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased()).font(.system(size: 11, weight: .bold)).tracking(1.4).opacity(0.75)
            Text(value)
                .font(.system(size: 30, weight: .bold, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.6)
            if !detail.isEmpty {
                Text(detail).font(.system(size: 13, weight: .medium)).opacity(0.8)
            }
        }
        .foregroundStyle(GymStyle.lcdInk)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(GymStyle.lcd, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.35), lineWidth: 1))
        .padding(6)
        .background(Color(red: 0.02, green: 0.02, blue: 0.024), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(GymStyle.line, lineWidth: 1))
    }
}

/// Bouton principal du site : dégradé orange avec halo.
struct GymPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(GymStyle.brandGradient, in: RoundedRectangle(cornerRadius: 12))
            .shadow(color: GymStyle.orangeDeep.opacity(configuration.isPressed ? 0.2 : 0.45), radius: 14, y: 6)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

extension View {
    /// Formulaires et listes sur le fond du site.
    func gymFormStyle() -> some View {
        scrollContentBackground(.hidden).background(GymBackdrop())
    }
}

enum GymTheme {
    /// Applique le style à toute l'appli : titres condensés, barre anthracite avec filet orange, segments orange.
    static func apply() {
        let ink = UIColor(red: 0.067, green: 0.071, blue: 0.082, alpha: 0.96)
        let orange = UIColor(red: 1, green: 0.416, blue: 0.18, alpha: 1)
        let largeTitle = UIFont.systemFont(ofSize: 36, weight: .heavy, width: .condensed)
        let title = UIFont.systemFont(ofSize: 19, weight: .bold, width: .condensed)

        let bar = UINavigationBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = ink
        bar.shadowColor = orange.withAlphaComponent(0.55)
        bar.largeTitleTextAttributes = [.font: largeTitle, .foregroundColor: UIColor.white]
        bar.titleTextAttributes = [.font: title, .foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = bar
        UINavigationBar.appearance().scrollEdgeAppearance = bar
        UINavigationBar.appearance().compactAppearance = bar

        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(red: 0.067, green: 0.071, blue: 0.082, alpha: 0.97)
        tab.shadowColor = orange.withAlphaComponent(0.45)
        let item = UITabBarItemAppearance()
        item.normal.iconColor = UIColor(white: 0.62, alpha: 1)
        item.normal.titleTextAttributes = [.foregroundColor: UIColor(white: 0.62, alpha: 1),
                                           .font: UIFont.systemFont(ofSize: 11, weight: .medium, width: .condensed)]
        item.selected.iconColor = orange
        item.selected.titleTextAttributes = [.foregroundColor: orange,
                                             .font: UIFont.systemFont(ofSize: 11, weight: .bold, width: .condensed)]
        tab.stackedLayoutAppearance = item
        tab.inlineLayoutAppearance = item
        tab.compactInlineLayoutAppearance = item
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        UISegmentedControl.appearance().selectedSegmentTintColor = orange
        UISegmentedControl.appearance().backgroundColor = UIColor(red: 0.086, green: 0.094, blue: 0.106, alpha: 1)
        UISwitch.appearance().onTintColor = orange
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 14, weight: .semibold)], for: .selected)
    }
}

// MARK: - Parcours client : Client · Devis · Intervention · Envoi

enum ClientStep: Int, CaseIterable, Identifiable {
    case client, quote, intervention, send, windows
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .client: return "Client"
        case .quote: return "Devis"
        case .intervention: return "Intervention"
        case .send: return "Envoi"
        case .windows: return "Vitres"
        }
    }
    /// L'onglet Vitres est à part : pas d'étape suivante après Envoi.
    var next: ClientStep? { self == .send || self == .windows ? nil : ClientStep(rawValue: rawValue + 1) }
    var nextTitle: String {
        switch self {
        case .client: return "Vers le devis"
        case .quote: return "Vers l’intervention"
        case .intervention: return "Vers l’envoi"
        case .send, .windows: return ""
        }
    }
}

enum BillingMode { case all, quote, send }

/// Offre et facturation d'un client, partagées entre les étapes et l'écran moniteur.
final class BillingModel: ObservableObject {
    @Published var billing: ClientBilling { didSet { BillingStorage.save(billing) } }
    init(facilityID: UUID) { billing = BillingStorage.load(facilityID) }
}

struct StepHeader: View {
    @Binding var step: ClientStep
    let subtitles: [ClientStep: String]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ClientStep.allCases) { item in
                Button {
                    withAnimation(.snappy) { step = item }
                } label: {
                    VStack(spacing: 2) {
                        Text(item.title.uppercased())
                            .font(.system(size: 15, weight: .bold, design: .default).width(.condensed))
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text(subtitles[item] ?? " ")
                            .font(.system(size: 11))
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .opacity(0.8)
                        Rectangle()
                            .fill(step == item ? GymStyle.orange : Color.clear)
                            .frame(height: 3)
                            .padding(.top, 4)
                    }
                    .foregroundStyle(step == item ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(step == item ? .isSelected : [])
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(GymStyle.brandGradient).frame(height: 3).shadow(color: GymStyle.orangeDeep.opacity(0.6), radius: 6) }
        .background(GymStyle.background)
    }
}

/// Bandeau du bas façon moniteur de rameur : total en direct et bouton d'étape suivante.
struct MonitorBar: View {
    let label: String
    let value: String
    let detail: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(label).font(.system(size: 12, weight: .medium)).lineLimit(1)
                    Text(value)
                        .font(.system(size: 26, weight: .bold, design: .monospaced))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 6)
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .multilineTextAlignment(.trailing)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            .foregroundStyle(GymStyle.lcdInk)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(GymStyle.lcd, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.black.opacity(0.3), lineWidth: 1))

            if let actionTitle, let action, !actionTitle.isEmpty {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12).padding(.vertical, 12)
                        .background(GymStyle.brandGradient, in: RoundedRectangle(cornerRadius: 10))
                        .shadow(color: GymStyle.orangeDeep.opacity(0.45), radius: 10, y: 4)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(GymStyle.bezel)
    }
}

// MARK: - Étape Intervention

struct InterventionStepView: View {
    @EnvironmentObject private var business: BusinessStore
    let facilityID: UUID
    @ObservedObject var model: BillingModel
    var onInvoice: () -> Void = {}
    @State private var addingVisit = false

    private var ergos: [ClientAsset] {
        business.assets.filter { $0.facilityID == facilityID && $0.category == .erg }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
    private var others: [ClientAsset] {
        business.assets.filter { $0.facilityID == facilityID && $0.category != .erg }
    }
    private var visits: [PlannedVisit] {
        business.visits.filter { $0.facilityID == facilityID }.sorted { $0.date > $1.date }
    }

    var body: some View {
        List {
            Section {
                Button { addingVisit = true } label: {
                    Label("Programmer une intervention", systemImage: "calendar.badge.plus")
                }
                ForEach(visits) { visit in
                    NavigationLink { VisitDetailView(visitID: visit.id) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(visit.date, format: .dateTime.weekday().day().month().year().hour().minute())
                            Text(visit.completedAt == nil ? "Programmée · \(visit.items.count) tâches" : "Terminée · \(visit.items.count) tâches")
                                .font(.caption)
                                .foregroundStyle(visit.completedAt == nil ? Color.orange : Color.green)
                        }
                    }
                }
            } header: { Text("Interventions · \(visits.count)") }

            Section {
                PendingChargesEditor(model: model)
            } header: { Text("À facturer ce mois-ci") } footer: {
                Text("Note ici les piles, pièces ou autres utilisées : elles seront ajoutées à la prochaine facture.")
            }

            Section {
                Button(action: onInvoice) {
                    Label("Intervention terminée : préparer la facture", systemImage: "eurosign.square.fill")
                        .font(.headline).foregroundStyle(GymStyle.orange)
                }
            } footer: {
                Text("Ouvre l’étape Envoi avec la facture prête : lignes du devis + ce qui est noté ci-dessus.")
            }

            Section {
                NavigationLink { FloorChecklistView(facilityID: facilityID) } label: {
                    Label("Cases à cocher du floor et comptes rendus", systemImage: "checklist.checked")
                }
                NavigationLink { ClientSuppliedChecklistsView(facilityID: facilityID) } label: {
                    Label("Listes envoyées par cette salle", systemImage: "tray.and.arrow.down")
                }
                NavigationLink { FacilityBoxInventoryView(facilityID: facilityID) } label: {
                    Label("Inventaire détaillé du matériel", systemImage: "list.bullet.clipboard")
                }
            } header: { Text("Sur place") }

            Section {
                if ergos.isEmpty {
                    Text("Aucun ergo dans cette fiche. Ajoute-les depuis l’étape Client.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(ergos) { asset in
                    NavigationLink { AssetDetailView(assetID: asset.id) } label: { AssetInventoryRow(asset: asset) }
                }
            } header: { Text("Fiches des ergos · \(ergos.count)") } footer: {
                Text("Ouvre un ergo pour cocher l’entretien réalisé, noter son état et prendre une photo.")
            }

            if !others.isEmpty {
                Section {
                    ForEach(others) { asset in
                        NavigationLink { AssetDetailView(assetID: asset.id) } label: { AssetInventoryRow(asset: asset) }
                    }
                } header: { Text("Autres équipements · \(others.count)") }
            }
        }
        .sheet(isPresented: $addingVisit) { VisitEditor(facilityID: facilityID, existing: nil) }
    }
}

// MARK: - Tableau de bord facturation (accueil)

struct BillingDashboardCard: View {
    @EnvironmentObject private var business: BusinessStore
    @AppStorage("billing.vatRate") private var vatRate = 0.2
    @State private var all: [ClientBilling] = []
    @State private var refreshing = false

    private var currentMonth: String { BillingCalculator.monthLabel(Date()) }
    private var active: [ClientBilling] {
        all.filter { $0.offer == .monthly && ($0.quoteID != nil || $0.invoices.contains { $0.source != "vitres" } || $0.pastQuotes.contains { $0.source == nil }) && business.facility($0.facilityID) != nil }
    }
    private var recurring: Double {
        active.reduce(0) { $0 + BillingCalculator.compute($1, groups: BillingCalculator.groups(for: $1), vatRate: vatRate).ht }
    }
    private var toInvoice: [ClientBilling] { active.filter { billing in !billing.invoices.contains { $0.month == currentMonth } } }
    private var invoices: [InvoiceRef] { all.filter { business.facility($0.facilityID) != nil }.flatMap(\.invoices) }
    private var unpaid: [InvoiceRef] { invoices.filter { $0.status == "unpaid" || $0.status == "pending" } }
    private var late: [InvoiceRef] { unpaid.filter(\.isLate) }
    private var invoicedThisMonth: Double {
        invoices.filter { Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .month) && $0.status != "canceled" }
            .reduce(0) { $0 + ($1.amountHT ?? 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                GymSectionTitle("Facturation · \(currentMonth)")
                Spacer()
                Button {
                    Task { refreshing = true; await BillingSync.refreshAll(); all = BillingStorage.loadAll(); refreshing = false }
                } label: {
                    if refreshing { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                }
                .accessibilityLabel("Actualiser les paiements depuis Qonto")
            }
            HStack(alignment: .top, spacing: 12) {
                tile("Abonnés", "\(active.count)")
                tile("Par mois HT", recurring.formatted(.currency(code: "EUR").precision(.fractionLength(0))))
                tile("Facturé ce mois", invoicedThisMonth.formatted(.currency(code: "EUR").precision(.fractionLength(0))))
            }
            HStack(alignment: .top, spacing: 12) {
                tile("À facturer", "\(toInvoice.count)", highlight: !toInvoice.isEmpty)
                tile("Impayées", "\(unpaid.count)")
                tile("En retard", "\(late.count)", alert: !late.isEmpty)
            }
            if !toInvoice.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("À facturer ce mois-ci").font(.subheadline.bold())
                    ForEach(toInvoice) { billing in
                        if let facility = business.facility(billing.facilityID) {
                            NavigationLink { FacilityDetailView(id: facility.id) } label: {
                                HStack {
                                    Text(facility.name)
                                    Spacer()
                                    Text(BillingCalculator.compute(billing, groups: BillingCalculator.groups(for: billing), vatRate: vatRate).ht.formatted(.currency(code: "EUR")) + " HT")
                                        .font(.subheadline.monospacedDigit())
                                    Image(systemName: "chevron.right").font(.caption)
                                }
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(GymStyle.bezel, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(GymStyle.line, lineWidth: 1))
        .foregroundStyle(.white)
        .onAppear { all = BillingStorage.loadAll() }
    }

    private func tile(_ title: String, _ value: String, highlight: Bool = false, alert: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(alert ? Color.red : highlight ? GymStyle.orange : Color.white)
            Text(title.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(0.8).foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}
