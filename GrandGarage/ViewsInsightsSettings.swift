import SwiftUI
import AuthenticationServices
import UniformTypeIdentifiers

// MARK: - Insights

struct InsightsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    @State private var showPaywall = false
    @State private var exportURL: URL? = nil
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    totalsCard
                    monthlyChart
                    categoryCard
                    if monetization.can(.advancedReports) {
                        comparisonCard
                        efficiencyCard
                    } else {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(store.t("Advanced reports are part of Pro. Basic totals above are free."))
                                .font(.subheadline).foregroundStyle(Theme.secondary)
                            PrimaryButton(title: store.t("Upgrade to Pro"), icon: "crown") {
                                showPaywall = true
                            }
                        }
                        .panel(padding: Theme.Space.m)
                    }
                    if store.data.settings.incomeEnabled { profitCard }
                    exportCard
                }.padding(Theme.Space.m)
            }
            .screenBackground()
            .navigationTitle(store.t("Insights"))
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showShare) {
                if let exportURL {
                    ShareSheet(items: [exportURL])
                }
            }
        }
    }

    private var allCostThisMonth: Double { store.monthCost(vehicleId: nil) }
    private var allCostTotal: Double {
        store.data.vehicles.reduce(0) { $0 + store.totalCost(vehicleId: $1.id) }
    }
    private var allCostThisYear: Double {
        let cal = Calendar.current
        func inYear(_ d: Date) -> Bool { cal.isDate(d, equalTo: Date(), toGranularity: .year) }
        return store.data.fuels.filter { inYear($0.date) }.reduce(0) { $0 + $1.totalCost }
        + store.data.charges.filter { inYear($0.date) }.reduce(0) { $0 + $1.cost }
        + store.data.maintenances.filter { inYear($0.date) }.reduce(0) { $0 + $1.cost }
        + store.data.expenses.filter { inYear($0.date) }.reduce(0) { $0 + $1.amount }
    }

    private var totalsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.t("This month"))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.secondary)
            Text(Fmt.money(allCostThisMonth, store.settings))
                .font(Theme.tabular(46, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
            monthComparisonPill
            HStack(spacing: 8) {
                CentredStatBox(label: store.t("This year"),
                               value: Fmt.money(allCostThisYear, store.settings))
                CentredStatBox(label: store.t("Total ownership cost"),
                               value: Fmt.money(allCostTotal, store.settings))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 18)
    }

    /// This month vs last month, plain words, centred pill.
    /// Green when spending fell, amber when it rose.
    private var monthComparisonPill: some View {
        let last = store.monthCost(vehicleId: nil, monthsAgo: 1)
        let diff = allCostThisMonth - last
        let text: String
        let color: Color
        if abs(diff) < 0.5 {
            text = store.t("Same as last month"); color = Theme.secondary
        } else if diff > 0 {
            text = String(format: store.t("%@ more than last month"),
                          Fmt.money(diff, store.settings)); color = Theme.amber
        } else {
            text = String(format: store.t("%@ less than last month"),
                          Fmt.money(-diff, store.settings)); color = Theme.green
        }
        return HStack(spacing: 8) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.ink)
                .monospacedDigit().multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text("· \(store.t("Last month")) \(Fmt.money(last, store.settings))")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .monospacedDigit().multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 46)
        .background(Theme.surfaceMuted, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    private var monthlyChart: some View {
        let months = store.monthlySpending(vehicleId: nil)
        let maxValue = max(months.map(\.value).max() ?? 0, 1)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: store.t("Monthly spending"))
                Spacer()
                Text(store.t("Last 6 months"))
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
            }
            if months.allSatisfy({ $0.value == 0 }) {
                Text(store.t("No data for this period."))
                    .font(.subheadline).foregroundStyle(Theme.secondary)
            } else {
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(months.enumerated()), id: \.offset) { index, month in
                        let isCurrent = index == months.count - 1
                        VStack(alignment: .center, spacing: 7) {
                            Text(Fmt.money(month.value, store.settings))
                                .font(Theme.tabular(11, weight: .bold))
                                .foregroundStyle(isCurrent ? Theme.ink : Theme.secondary)
                                .monospacedDigit().multilineTextAlignment(.center)
                                .lineLimit(1).minimumScaleFactor(0.5)
                                .padding(.horizontal, 2)
                                .frame(maxWidth: .infinity, minHeight: 17)
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isCurrent ? AnyShapeStyle(Theme.brand)
                                                : AnyShapeStyle(Theme.surfaceMuted))
                                .frame(height: max(6, 124 * month.value / maxValue))
                            Text(month.label)
                                .font(.system(size: 12, weight: isCurrent ? .bold : .medium))
                                .foregroundStyle(isCurrent ? Theme.ink : Theme.secondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(1).minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity, minHeight: 18)
                        }.frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .panel(padding: Theme.Space.m)
    }

    private var categoryCard: some View {
        var totals: [String: Double] = [:]
        totals["Fuel", default: 0] += store.data.fuels.reduce(0) { $0 + $1.totalCost }
        totals["Charging", default: 0] += store.data.charges.reduce(0) { $0 + $1.cost }
        totals["Maintenance", default: 0] += store.data.maintenances.reduce(0) { $0 + $1.cost }
        for e in store.data.expenses { totals[e.category, default: 0] += e.amount }
        let rows = totals.filter { $0.value > 0 }.sorted { $0.value > $1.value }
        let grandTotal = max(rows.reduce(0) { $0 + $1.value }, 1)
        func icon(_ key: String) -> String {
            switch key {
            case "Fuel": return "fuelpump"
            case "Charging": return "bolt"
            case "Maintenance", "Repairs": return "wrench.and.screwdriver"
            case "Insurance": return "shield"
            case "Tires": return "circle.dashed"
            default: return "receipt"
            }
        }
        return VStack(alignment: .leading, spacing: 16) {
            SectionTitle(text: store.t("Category breakdown"))
            if rows.isEmpty {
                Text(store.t("No data for this period."))
                    .font(.subheadline).foregroundStyle(Theme.secondary)
            }
            ForEach(rows, id: \.key) { row in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: Theme.Space.s) {
                        IconTile(name: icon(row.key), size: 38)
                        Text(store.t(row.key))
                            .font(Theme.headline(16, arabic: store.data.settings.language == "ar"))
                            .foregroundStyle(Theme.ink).lineLimit(1)
                        Spacer()
                        Text("\(Int((row.value / grandTotal * 100).rounded()))%")
                            .font(Theme.tabular(12)).foregroundStyle(Theme.secondary)
                        Text(Fmt.money(row.value, store.settings))
                            .font(Theme.tabular(13, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .monospacedDigit().multilineTextAlignment(.center)
                            .lineLimit(1).minimumScaleFactor(0.55)
                            .padding(.horizontal, 8)
                            .frame(minWidth: 104, minHeight: 36)
                            .background(Theme.surfaceMuted, in: Capsule())
                    }
                    ProgressTrack(fraction: row.value / grandTotal, height: 7)
                }
            }
        }
        .panel(padding: Theme.Space.m)
    }

    private var comparisonCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionTitle(text: store.t("Vehicle comparison")).padding(.bottom, 6)
            ForEach(store.data.vehicles) { v in
                let dist = store.recordedDistanceKm(vehicleId: v.id)
                let total = store.totalCost(vehicleId: v.id)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(v.displayName)
                            .font(Theme.headline(16, arabic: store.data.settings.language == "ar"))
                            .foregroundStyle(Theme.ink)
                        Text("\(store.t("This month")): \(Fmt.money(store.monthCost(vehicleId: v.id), store.settings))")
                            .font(.footnote).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(Fmt.money(total, store.settings))
                            .font(Theme.tabular(13, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        if dist > 0 {
                            Text("\(Fmt.money(total / dist, store.settings)) / \(store.t("km"))")
                                .font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                }.frame(minHeight: 52)
                Hairline()
            }
        }
        .panel(padding: Theme.Space.m)
    }

    private var efficiencyCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionTitle(text: store.t("Fuel economy")).padding(.bottom, 6)
            ForEach(store.data.vehicles) { v in
                let fuels = store.data.fuels.filter { $0.vehicleId == v.id }
                let charges = store.data.charges.filter { $0.vehicleId == v.id }
                HStack {
                    Text(v.displayName)
                        .font(Theme.headline(16, arabic: store.data.settings.language == "ar"))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    if let avg = Calc.averageLitresPer100Km(fuels) {
                        Text(Fmt.economy(litresPer100Km: avg, store.settings))
                            .fontWeight(.medium).monospacedDigit()
                            .foregroundStyle(Theme.ink)
                    } else if let kwh = Calc.averageKWhPer100Km(charges) {
                        Text("\(Fmt.number(kwh, digits: 1, lang: store.settings.language)) \(store.t("kWh/100 km"))")
                            .fontWeight(.medium).monospacedDigit()
                            .foregroundStyle(Theme.ink)
                    } else {
                        Text(store.t("More data needed"))
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                }.frame(minHeight: 44)
                Hairline()
                bestWorstEconomy(v)
            }
        }
        .panel(padding: Theme.Space.m)
    }

    /// Best and worst full-to-full fill-up economy, centred boxes.
    @ViewBuilder
    private func bestWorstEconomy(_ v: Vehicle) -> some View {
        let intervals = Calc.fuelIntervals(
            store.data.fuels.filter { $0.vehicleId == v.id })
        if intervals.count >= 2,
           let best = intervals.min(by: { $0.litresPer100Km < $1.litresPer100Km }),
           let worst = intervals.max(by: { $0.litresPer100Km < $1.litresPer100Km }) {
            HStack(spacing: 8) {
                CentredStatBox(label: store.t("Best economy"),
                    value: Fmt.economy(litresPer100Km: best.litresPer100Km,
                                       store.settings),
                    valueColor: Theme.green)
                CentredStatBox(label: store.t("Worst economy"),
                    value: Fmt.economy(litresPer100Km: worst.litresPer100Km,
                                       store.settings),
                    valueColor: Theme.amber)
            }
            .padding(.vertical, 8)
        }
    }

    private var profitCard: some View {
        let income = store.data.incomes.reduce(0) { $0 + $1.amount }
        let monthIncome = Calc.monthTotal(store.data.incomes, date: { $0.date }, amount: { $0.amount })
        return VStack(alignment: .leading, spacing: 16) {
            SectionTitle(text: store.t("Profit"))
            HStack(alignment: .top, spacing: 20) {
                StatBlock(label: "\(store.t("Income")) · \(store.t("This month"))",
                          value: Fmt.money(monthIncome, store.settings))
                StatBlock(label: store.t("Net profit"),
                          value: Fmt.money(income - allCostTotal, store.settings))
            }
        }
        .panel(padding: Theme.Space.m)
    }

    private var exportCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionTitle(text: store.t("Reports"))
            HStack(spacing: 12) {
                Button {
                    if monetization.can(.export) {
                        exportURL = store.exportCSV(); showShare = exportURL != nil
                    } else { showPaywall = true }
                } label: {
                    Label(store.t("Export CSV"), systemImage: "tablecells")
                        .font(.system(size: 15, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.surface).foregroundStyle(Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                            .strokeBorder(Theme.line, lineWidth: 1))
                }
                Button {
                    if monetization.can(.export) {
                        exportURL = store.exportPDF(); showShare = exportURL != nil
                    } else { showPaywall = true }
                } label: {
                    Label(store.t("Export PDF"), systemImage: "doc.richtext")
                        .font(.system(size: 15, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.surface).foregroundStyle(Theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                            .strokeBorder(Theme.line, lineWidth: 1))
                }
            }
        }
        .panel(padding: Theme.Space.m)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - Paywall

struct PaywallView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    @Environment(\.dismiss) var dismiss

    private var arabic: Bool { store.data.settings.language == "ar" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    VehiclePoster(photo: store.selectedVehicle.flatMap {
                                      store.image(named: $0.photoFile) },
                                  vehicle: store.selectedVehicle,
                                  fallbackAsset: PosterArt.sunset, height: 220,
                                  radius: Theme.Radius.large)
                        .padding(.top, Theme.Space.m)
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        StatusPill(text: "Pro", selected: true)
                            .frame(width: 84)
                        Text(store.t("Grand Garage Pro"))
                            .font(Theme.display(38, arabic: arabic))
                            .foregroundStyle(Theme.ink)
                        Text(store.t("Unlimited vehicles, advanced reports, exports and receipt scanning."))
                            .font(.system(size: 17))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                                        VStack(spacing: 0) {
                        featureRow(store.t("Unlimited vehicles"))
                        featureRow(store.t("Advanced reports"))
                        featureRow(store.t("Export PDF"))
                        featureRow(store.t("Scan receipt"))
                    }
                    .overlay(alignment: .top) { Hairline() }
                    if monetization.isPro {
                        Label(store.t("Pro active"), systemImage: "checkmark.seal")
                            .foregroundStyle(Theme.green)
                            .font(Theme.headline(18, arabic: arabic))
                    } else {
                        VStack(spacing: 10) {
                            planButton(ProductIDs.proYearly, label: store.t("per year"))
                            planButton(ProductIDs.proMonthly, label: store.t("per month"))
                        }
                        Text(store.t("3-day free trial for eligible users, then auto-renews. Cancel anytime in Apple subscription settings."))
                            .font(Theme.caption).foregroundStyle(Theme.secondary)
                        Text(store.t("Prices are shown by the App Store for your region."))
                            .font(Theme.caption).foregroundStyle(Theme.secondary)
                    }
                    Button(store.t("Restore purchases")) {
                        Task { await monetization.restore() }
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    if !monetization.message.isEmpty {
                        Text(monetization.message).font(Theme.small)
                            .foregroundStyle(Theme.secondary)
                    }
                    SectionTitle(text: store.t("Terms & Privacy"))
                    Link(store.t("Privacy Policy"), destination: URL(string: "https://deathcreationmachine.github.io/grand-garage/privacy.html")!)
                        Link(store.t("Terms of Use"), destination: URL(string: "https://deathcreationmachine.github.io/grand-garage/terms.html")!)
                        .font(Theme.small).foregroundStyle(Theme.secondary)
                    Text("© SQUiDSAiF").font(Theme.caption).foregroundStyle(Theme.secondary)
                }.padding(.horizontal, 20).padding(.bottom, Theme.Space.l)
            }
            .screenBackground()
            .navigationTitle(store.t("Grand Garage Pro"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Close")) { dismiss() }
                }
            }
            .task { await monetization.load() }
        }
    }

    private func featureRow(_ title: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.onPrimary)
                .frame(width: 30, height: 30)
                .background(Theme.primary, in: Circle())
            Text(title)
                .font(Theme.headline(18, arabic: arabic))
                .foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.75)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 54)
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func planButton(_ productId: String, label: String) -> some View {
        let yearly = productId == ProductIDs.proYearly
        return Button {
            Task { await monetization.purchase(productId) }
        } label: {
            HStack {
                Image(systemName: yearly ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
                    .foregroundStyle(yearly ? Theme.onPrimary : Theme.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(yearly ? store.t("Yearly") : store.t("Monthly"))
                        .font(Theme.headline(20, arabic: arabic))
                        .foregroundStyle(yearly ? Theme.onPrimary : Theme.ink)
                    if yearly {
                        Text(store.t("Best value"))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.onPrimary.opacity(0.62))
                    }
                }
                Spacer()
                VStack(alignment: .center, spacing: 2) {
                    Text(monetization.price(productId) ?? "—")
                        .font(Theme.display(23, arabic: arabic))
                        .monospacedDigit().multilineTextAlignment(.center)
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .frame(maxWidth: .infinity, minHeight: 30)
                    Text(label).font(Theme.caption)
                        .multilineTextAlignment(.center)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 17)
                        .foregroundStyle(yearly ? Theme.onPrimary.opacity(0.62)
                                                : Theme.secondary)
                }
                .padding(.horizontal, 8).padding(.vertical, 8)
                .frame(width: 128)
                .background((yearly ? Theme.onPrimary : Theme.surfaceMuted)
                                .opacity(yearly ? 0.08 : 1),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                if monetization.busy { ProgressView() }
            }
            .padding(20)
            .background(yearly ? Theme.primary : Theme.surface,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(monetization.busy)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    @AppStorage("appearanceMotive") private var appearanceRaw = Appearance.dark.rawValue
    @State private var showPaywall = false
    @State private var email = ""
    @State private var password = ""
    @State private var remindersList = false
    @State private var showImporter = false
    @State private var importPreview: ImportPreview? = nil
    @State private var importMessage = ""
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            Form {
                // Motive settings: charcoal grouped cards, white
                // selected values, sentence-case section headers.
                Section(store.t("Appearance")) {
                    Picker(store.t("Theme"), selection: $appearanceRaw) {
                        Text(store.t("Light")).tag(Appearance.light.rawValue)
                        Text(store.t("Dark")).tag(Appearance.dark.rawValue)
                        Text(store.t("System")).tag(Appearance.system.rawValue)
                    }
                }

                Section(store.t("Notifications")) {
                    Toggle(store.t("Service & expiry alerts"), isOn: Binding(
                        get: { store.data.settings.notificationsEnabled },
                        set: {
                            store.data.settings.notificationsEnabled = $0
                            if $0 { store.requestNotifications() }
                            store.save()
                        }))
                    Text(store.t("Get a notification when service, insurance, registration or inspection is due."))
                        .font(.footnote).foregroundStyle(Theme.secondary)
                    Button {
                        remindersList = true
                    } label: {
                        HStack {
                            Text(store.t("Reminders")).foregroundStyle(Theme.ink)
                            Spacer()
                            Text("\(store.data.reminders.filter { !$0.completed }.count)")
                                .foregroundStyle(Theme.secondary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                }

                Section(store.t("Grand Garage Pro")) {
                    Button {
                        showPaywall = true
                    } label: {
                        Text(monetization.isPro ? store.t("Pro active")
                                                 : store.t("Get Grand Garage Pro"))
                            .foregroundStyle(Theme.accentText)
                    }
                    Button {
                        Task { await monetization.restore() }
                    } label: {
                        Text(store.t("Restore purchases"))
                            .foregroundStyle(Theme.accentText)
                    }
                }

                Section(store.t("Language")) {
                    Picker(store.t("Language"), selection: Binding(
                        get: { store.data.settings.language },
                        set: { store.setLanguage($0) })) {
                        Text("English").tag("en")
                        Text("العربية").tag("ar")
                    }.pickerStyle(.segmented)
                    Picker(store.t("Region"), selection: Binding(
                        get: { store.data.settings.region },
                        set: { applyRegion($0) })) {
                        Text(store.t("Saudi Arabia")).tag("Saudi Arabia")
                        Text(store.t("United States")).tag("United States")
                    }
                    Picker(store.t("Currency"), selection: Binding(
                        get: { store.data.settings.currency },
                        set: { store.data.settings.currency = $0; store.save() })) {
                        ForEach(Catalog.currencies, id: \.self) { Text($0).tag($0) }
                    }
                    Picker(store.t("Distance unit"), selection: Binding(
                        get: { store.data.settings.distanceUnit },
                        set: { store.data.settings.distanceUnit = $0; store.save() })) {
                        Text(store.t("Kilometres")).tag("km")
                        Text(store.t("Miles")).tag("mi")
                    }
                    Picker(store.t("Volume unit"), selection: Binding(
                        get: { store.data.settings.volumeUnit },
                        set: { store.data.settings.volumeUnit = $0; store.save() })) {
                        Text(store.t("Litres")).tag("litres")
                        Text(store.t("US gallons")).tag("gallonsUS")
                        Text(store.t("Imperial gallons")).tag("gallonsImp")
                    }
                    Toggle(store.t("Income tracking"), isOn: Binding(
                        get: { store.data.settings.incomeEnabled },
                        set: { store.data.settings.incomeEnabled = $0; store.save() }))
                }

                Section(store.t("Import CSV")) {
                    Text(store.t("Import records from Drivvo or a spreadsheet. You preview everything before saving."))
                        .font(.footnote).foregroundStyle(Theme.secondary)
                    if store.selectedVehicle == nil {
                        Text(store.t("Add a vehicle before importing."))
                            .font(.footnote).foregroundStyle(Theme.amber)
                    } else {
                        Button {
                            showImporter = true
                        } label: {
                            HStack(spacing: 12) {
                                ReadyIcon(systemName: "receipt", size: 24)
                                    .foregroundStyle(Theme.ink)
                                Text(store.t("Choose CSV file"))
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: 48)
                        }
                    }
                    if !importMessage.isEmpty {
                        Text(importMessage).font(.footnote)
                            .foregroundStyle(Theme.green)
                    }
                }

                Section(store.t("Account & cloud")) {
                    if store.isSignedIn {
                        Text("\(store.t("Signed in as")) \(store.data.settings.accountEmail)")
                            .font(.subheadline).foregroundStyle(Theme.secondary)
                        Button(store.t("Sync now")) { Task { await store.syncNow() } }
                        if !store.syncStatus.isEmpty {
                            Text(store.syncStatus).font(.caption)
                                .foregroundStyle(Theme.secondary)
                        }
                        Button(role: .destructive) { store.signOut() } label: {
                            Text(store.t("Sign out"))
                        }
                    } else {
                        Text(store.t("Guest mode")).fontWeight(.medium)
                        Text(store.t("Your data stays on this device."))
                            .font(.footnote).foregroundStyle(Theme.secondary)
                        if !store.cloudConfigured {
                            Text(store.t("Cloud sync is not configured yet. The app works fully offline."))
                                .font(.caption).foregroundStyle(Theme.accentText)
                        }
                        TextField(store.t("Email"), text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                        SecureField(store.t("Password"), text: $password)
                        HStack {
                            Button(store.t("Sign in")) {
                                Task { await store.emailAuth(email: email, password: password, register: false) }
                            }
                            Spacer()
                            Button(store.t("Create account")) {
                                Task { await store.emailAuth(email: email, password: password, register: true) }
                            }
                        }
                        SignInWithAppleButton(.signIn) { request in
                            request.requestedScopes = [.email, .fullName]
                        } onCompletion: { result in
                            if case .success(let auth) = result,
                               let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                               let tokenData = credential.identityToken,
                               let token = String(data: tokenData, encoding: .utf8) {
                                Task { await store.appleAuth(identityToken: token) }
                            }
                        }
                        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                        .frame(height: 44)
                        if !store.authMessage.isEmpty {
                            Text(store.authMessage).font(.caption)
                                .foregroundStyle(Theme.accentText)
                        }
                    }
                }

                Section {
                    DocumentsSection(vehicleId: nil)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section(store.t("About")) {
                    Link(destination: URL(string: "mailto:squidsaifsupport@gmail.com")!) {
                        HStack {
                            Text(store.t("Support")).foregroundStyle(Theme.ink)
                            Spacer()
                            Text("squidsaifsupport@gmail.com")
                                .font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                    Link(store.t("Privacy Policy"), destination: URL(string: "https://deathcreationmachine.github.io/grand-garage/privacy.html")!)
                    Link(store.t("Terms of Use"), destination: URL(string: "https://deathcreationmachine.github.io/grand-garage/terms.html")!)
                    HStack {
                        Text(store.t("Version")).foregroundStyle(Theme.secondary)
                        Spacer()
                        Text("1.0").foregroundStyle(Theme.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.t("Credits")).font(.subheadline)
                            .foregroundStyle(Theme.ink)
                        Text(store.t("UI design: Motive by So6 Design (CC BY 4.0). Icons: Phosphor Icons (MIT). Photos: AJ Ahamad, Christian Alemu, Stephane Hurbe, Jae Park and Emre Öz via Pexels."))
                            .font(.footnote).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("© SQUiDSAiF").font(.caption).foregroundStyle(Theme.muted)
                }
            }
            .screenBackground()
            .tint(Theme.accentText)
            .navigationTitle(store.t("Settings"))
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $remindersList) { RemindersListView() }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [.commaSeparatedText, .plainText],
                          allowsMultipleSelection: false) { result in
                guard case .success(let urls) = result, let url = urls.first,
                      let vehicle = store.selectedVehicle else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    importPreview = CSVImport.parse(text, vehicleId: vehicle.id)
                    Haptics.tap()
                }
            }
            .sheet(item: $importPreview) { preview in
                ImportPreviewView(preview: preview) { added, skipped in
                    var message = String(format: store.t("Imported %@ records."),
                                         Fmt.number(Double(added), digits: 0,
                                                    lang: store.settings.language))
                    if skipped > 0 {
                        message += " " + String(
                            format: store.t("Skipped %@ duplicates."),
                            Fmt.number(Double(skipped), digits: 0,
                                       lang: store.settings.language))
                    }
                    importMessage = message
                }
            }
        }
    }

    private func applyRegion(_ region: String) {
        store.data.settings.region = region
        if region == "Saudi Arabia" {
            store.data.settings.currency = "SAR"
            store.data.settings.distanceUnit = "km"
            store.data.settings.volumeUnit = "litres"
        } else if region == "United States" {
            store.data.settings.currency = "USD"
            store.data.settings.distanceUnit = "mi"
            store.data.settings.volumeUnit = "gallonsUS"
        }
        store.save()
    }
}

struct RemindersListView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var showAdd = false
    @State private var editing: Reminder? = nil

    var body: some View {
        NavigationStack {
            List {
                let sorted = store.data.reminders.sorted {
                    ($0.completed ? 1 : 0) < ($1.completed ? 1 : 0)
                }
                if sorted.isEmpty {
                    EmptyState(icon: "calendar", title: store.t("No reminders yet"),
                        message: store.t("Service, insurance and registration reminders you add will appear here."))
                        .listRowInsets(EdgeInsets(top: 24, leading: 16, bottom: 24, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                ForEach(sorted) { reminder in
                    Button { editing = reminder } label: {
                        ReminderRow(reminder: reminder)
                    }.buttonStyle(.plain)
                }
                .onDelete { offsets in
                    let sortedIds = sorted.map(\.id)
                    for i in offsets {
                        store.data.reminders.removeAll { $0.id == sortedIds[i] }
                    }
                    store.save()
                }
            }
            .screenBackground()
            .tint(Theme.accentText)
            .navigationTitle(store.t("Reminders"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Close")) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showAdd) { ReminderFormView(existing: nil) }
            .sheet(item: $editing) { ReminderFormView(existing: $0) }
        }
    }
}


/// CSV import preview: counts, rejected rows with reasons, and
/// an explicit confirm. Nothing is saved before confirmation.
struct ImportPreviewView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let preview: ImportPreview
    let onDone: (Int, Int) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let vehicle = store.data.vehicles.first(
                        where: { $0.id == preview.vehicleId }) {
                        Text(String(format: store.t("Import into %@"),
                                    vehicle.displayName))
                            .font(Theme.headline(20, arabic: store.data.settings.language == "ar"))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    HStack(spacing: 8) {
                        CentredStatBox(label: store.t("Fuel records"),
                            value: Fmt.number(Double(preview.fuels.count), digits: 0,
                                              lang: store.settings.language))
                        CentredStatBox(label: store.t("Expense records"),
                            value: Fmt.number(Double(preview.expenses.count), digits: 0,
                                              lang: store.settings.language))
                        CentredStatBox(label: store.t("Rejected rows"),
                            value: Fmt.number(Double(preview.rejects.count), digits: 0,
                                              lang: store.settings.language),
                            valueColor: preview.rejects.isEmpty
                                ? Theme.ink : Theme.amber)
                    }
                    if !preview.rejects.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(preview.rejects.prefix(12)) { reject in
                                HStack(spacing: 12) {
                                    Text("\(reject.line)")
                                        .font(Theme.tabular(13, weight: .bold))
                                        .foregroundStyle(Theme.amber)
                                        .monospacedDigit().multilineTextAlignment(.center)
                                        .frame(width: 44, height: 34)
                                        .background(Theme.surfaceMuted, in: Capsule())
                                    Text(reject.reason)
                                        .font(.system(size: 14))
                                        .foregroundStyle(Theme.secondary)
                                        .lineLimit(2)
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: 48)
                                .overlay(alignment: .bottom) { Hairline() }
                            }
                        }
                        .panel(padding: 16)
                    }
                    Text(store.t("Nothing is saved until you confirm."))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 24)
                    PrimaryButton(title: store.t("Confirm import")) {
                        let result = store.applyImport(preview)
                        onDone(result.added, result.skipped)
                        dismiss()
                    }
                    .opacity(preview.total == 0 ? 0.45 : 1)
                    .disabled(preview.total == 0)
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle(store.t("Preview import"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel")) { dismiss() }
                }
            }
        }
    }
}
