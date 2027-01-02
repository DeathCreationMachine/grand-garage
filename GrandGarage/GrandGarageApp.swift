import SwiftUI

@main
struct GrandGarageApp: App {
    @StateObject private var store = Store()
    @StateObject private var monetization = Monetization()
    @AppStorage("appearanceMotive") private var appearanceRaw = Appearance.dark.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(monetization)
                .preferredColorScheme((Appearance(rawValue: appearanceRaw) ?? .dark).colorScheme)
                .environment(\.layoutDirection,
                             store.data.settings.language == "ar" ? .rightToLeft : .leftToRight)
                .onAppear {
                    Theme.configureAppearance()
                    monetization.store = store
                    if store.data.settings.notificationsEnabled {
                        store.requestNotifications()
                    }
                    store.scheduleNotifications()
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if store.data.onboarded {
            MainTabs()
        } else {
            OnboardingView()
        }
    }
}

enum AddKind: String, Identifiable {
    case fuel, charge, service, expense, income, reminder, vehicle
    var id: String { rawValue }
}

struct MainTabs: View {
    @EnvironmentObject var store: Store
    @State private var tab = 0
    @State private var showAddMenu = false
    @State private var addKind: AddKind? = nil

    /// Motive tab bar: charcoal surface, Phosphor duotone icons,
    /// white selected / gray unselected (Theme.configureAppearance).
    var body: some View {
        TabView(selection: $tab) {
            HomeView(showAddMenu: $showAddMenu)
                .tabItem { Label(store.t("Home"), image: "PhHouse") }
                .tag(0)
            GarageView()
                .tabItem { Label(store.t("Garage"), image: "PhWarehouse") }
                .tag(1)
            ActivityView()
                .tabItem { Label(store.t("Activity"), image: "PhListBullets") }
                .tag(2)
            InsightsView()
                .tabItem { Label(store.t("Insights"), image: "PhChartLine") }
                .tag(3)
            SettingsView()
                .tabItem { Label(store.t("Settings"), image: "PhGear") }
                .tag(4)
        }
        .tint(Theme.ink)
        .onChange(of: tab) { _, _ in Haptics.selection() }
        .sheet(isPresented: $showAddMenu) {
            AddMenuView { kind in
                showAddMenu = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { addKind = kind }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $addKind) { kind in
            AddSheet(kind: kind)
        }
    }
}

struct AddMenuView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    @State private var showPaywall = false
    let pick: (AddKind) -> Void

    private var items: [(icon: String, title: String, kind: AddKind)] {
        var list: [(String, String, AddKind)] = [
            ("fuelpump", store.t("Add fuel"), .fuel),
            ("bolt", store.t("Add charge"), .charge),
            ("wrench.and.screwdriver", store.t("Add service"), .service),
            ("receipt", store.t("Add expense"), .expense),
        ]
        if store.data.settings.incomeEnabled {
            list.append(("banknote", store.t("Add income"), .income))
        }
        list.append(("calendar", store.t("Add reminder"), .reminder))
        list.append(("car", store.t("Add vehicle"), .vehicle))
        return list
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    Wordmark(size: 26)
                    Text(store.t("Add"))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.secondary)

                }
                VStack(spacing: 0) {
                    ForEach(items, id: \.kind) { item in
                        Button {
                            if item.kind == .vehicle && store.data.vehicles.count >= 1
                                && !monetization.can(.unlimitedVehicles) {
                                showPaywall = true
                            } else { pick(item.kind) }
                        } label: {
                            HStack(spacing: Theme.Space.m) {
                                ReadyIcon(systemName: item.icon, size: 26)
                                    .foregroundStyle(Theme.ink)
                                    .frame(width: 32)
                                Text(item.title)
                                    .font(Theme.headline(17, arabic: store.data.settings.language == "ar"))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Theme.secondary)
                            }
                            .padding(.vertical, 14)
                            .overlay(alignment: .bottom) { Hairline() }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(Theme.Space.m)
        }
        .background(AppBackground())
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }
}

struct AddSheet: View {
    let kind: AddKind
    var body: some View {
        switch kind {
        case .fuel: FuelFormView(existing: nil)
        case .charge: ChargeFormView(existing: nil)
        case .service: MaintenanceFormView(existing: nil)
        case .expense: ExpenseFormView(existing: nil)
        case .income: IncomeFormView(existing: nil)
        case .reminder: ReminderFormView(existing: nil)
        case .vehicle: VehicleFormView(existing: nil)
        }
    }
}

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var step = 0
    @State private var name = ""
    @State private var make = ""
    @State private var model = ""
    @State private var odometer = ""
    @State private var fuelType = "Petrol 91"
    @State private var showFullForm = false
    private var arabic: Bool { store.data.settings.language == "ar" }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
        || (!make.trimmingCharacters(in: .whitespaces).isEmpty
            && !model.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if step == 0 { welcome } else { quickAdd }
            }
            .padding(.horizontal, 20)
            .padding(.top, Theme.Space.s)
            .padding(.bottom, Theme.Space.xl)
            .contentColumn()
            .animation(.easeInOut(duration: 0.25), value: step)
        }
        .background(AppBackground())
        .sheet(isPresented: $showFullForm, onDismiss: finishIfVehicle) {
            VehicleFormView(existing: nil)
        }
    }

    private var header: some View {
        HStack {
            Wordmark(size: 28)
            Spacer()
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { i in
                    Capsule().fill(i <= step ? Theme.accent : Theme.line)
                        .frame(width: i == step ? 28 : 10, height: 6)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 10) {
                Text(store.t("Know what your car really costs."))
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(store.t("Fuel, service, expenses and reminders — one calm garage, no ads."))
                    .font(.system(size: 17))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 12)
            VehiclePoster(photo: nil, vehicle: nil,
                          fallbackAsset: PosterArt.sunset, height: 272,
                          radius: Theme.Radius.large)
            VStack(spacing: 0) {
                featureRow("fuelpump", store.t("Fuel economy"))
                featureRow("calendar.badge.clock", store.t("Service alerts"))
                featureRow("chart.bar", store.t("Real costs"))
            }
            VStack(alignment: .leading, spacing: 12) {
                Text(store.t("Language"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Picker(store.t("Language"),
                       selection: Binding(get: { arabic ? "ar" : "en" },
                                          set: { store.setLanguage($0) })) {
                    Text("English").tag("en")
                    Text("العربية").tag("ar")
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 52)
                Picker(store.t("Region"),
                       selection: Binding(get: { store.data.settings.region == "Saudi Arabia" },
                                          set: { applyRegion(saudi: $0) })) {
                    Text(store.t("Saudi Arabia")).tag(true)
                    Text("US").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 52)
            }
            VStack(spacing: 6) {
                PrimaryButton(title: store.t("Add my car")) { step = 1 }
                Button(store.t("Skip for now")) { store.data.onboarded = true; store.save() }
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private func featureRow(_ icon: String, _ title: String) -> some View {
        HStack(spacing: 14) {
            IconTile(name: icon, size: 44)
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func valueCard(_ icon: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            IconTile(name: icon, size: 42)
            Text(title).font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .panel(padding: 14)
    }

    private var quickAdd: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(store.t("Add your car in under a minute."))
                    .font(Theme.display(30, arabic: arabic)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(store.t("Only the basics now. Details, photos and documents can wait."))
                    .font(.system(size: 16)).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 14) {
                field(store.t("Car name"), text: $name, icon: "car.fill")
                HStack(spacing: 12) {
                    field(store.t("Make"), text: $make, icon: "building.2")
                    field(store.t("Model"), text: $model, icon: "tag")
                }
                HStack(spacing: 12) {
                    field(store.t("Odometer"), text: $odometer, icon: "gauge.with.dots.needle.33percent", keyboard: .numberPad)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.t("Fuel type")).font(Theme.caption).foregroundStyle(Theme.secondary)
                        Picker(store.t("Fuel type"), selection: $fuelType) {
                            ForEach(Catalog.fuelTypes, id: \.self) { Text(store.t($0)).tag($0) }
                        }
                        .pickerStyle(.menu).tint(Theme.accentText)
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        .padding(.horizontal, 12).background(Theme.surfaceMuted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }.panel(padding: 18)
            PrimaryButton(title: store.t("Start my garage")) { saveQuick() }
                .opacity(canSave ? 1 : 0.45).disabled(!canSave)
            HStack {
                Button(store.t("Back")) { step = 0 }
                Spacer()
                Button(store.t("More details")) { showFullForm = true }
                Spacer()
                Button(store.t("Skip for now")) { store.data.onboarded = true; store.save() }
            }
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.accentText)
            .frame(minHeight: 44)
        }
    }

    private func field(_ title: String, text: Binding<String>, icon: String,
                       keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.caption).foregroundStyle(Theme.secondary)
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(Theme.accentText).frame(width: 20)
                TextField(title, text: text).keyboardType(keyboard)
                    .font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 12).frame(minHeight: 50)
            .background(Theme.surfaceMuted, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func saveQuick() {
        var v = Vehicle()
        v.name = name.trimmingCharacters(in: .whitespaces)
        v.make = make.trimmingCharacters(in: .whitespaces)
        v.model = model.trimmingCharacters(in: .whitespaces)
        v.fuelType = fuelType
        v.kind = fuelType == "Electric" ? .electric : (fuelType == "Hybrid" ? .hybrid : .car)
        let display = Double(odometer.filter { $0.isNumber || $0 == "." }) ?? 0
        v.odometerKm = Fmt.km(fromDisplay: display, store.settings)
        store.data.vehicles.append(v)
        store.data.selectedVehicleId = v.id
        store.data.onboarded = true
        store.save()
    }

    private func finishIfVehicle() {
        if !store.data.vehicles.isEmpty { store.data.onboarded = true; store.save() }
    }

    private func applyRegion(saudi: Bool) {
        if saudi {
            store.data.settings.region = "Saudi Arabia"; store.data.settings.currency = "SAR"
            store.data.settings.distanceUnit = "km"; store.data.settings.volumeUnit = "litres"
        } else {
            store.data.settings.region = "United States"; store.data.settings.currency = "USD"
            store.data.settings.distanceUnit = "mi"; store.data.settings.volumeUnit = "gallonsUS"
        }
        store.save()
    }
}
