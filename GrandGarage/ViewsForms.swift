import SwiftUI
import PhotosUI

struct FormShell<Content: View>: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let title: String
    let onSave: () -> Void
    @ViewBuilder let content: Content
    var body: some View {
        NavigationStack {
            Form { content }
                .scrollContentBackground(.hidden)
                .background(Theme.bg)
                .tint(Theme.accentText)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(store.t("Cancel")) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(store.t("Save")) { onSave(); dismiss() }
                            .fontWeight(.semibold)
                            .foregroundStyle(Theme.accentText)
                    }
                }
        }
    }
}

struct VehiclePickerRow: View {
    @EnvironmentObject var store: Store
    @Binding var vehicleId: String
    var body: some View {
        Picker(store.t("Vehicle"), selection: $vehicleId) {
            ForEach(store.data.vehicles) { v in
                Text(v.displayName).tag(v.id)
            }
        }
    }
}

struct ReceiptRow: View {
    @EnvironmentObject var store: Store
    @Binding var fileName: String?
    @State private var item: PhotosPickerItem? = nil
    var body: some View {
        HStack {
            Text(store.t("Receipt"))
            Spacer()
            if let image = store.image(named: fileName) {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: 44, height: 44).clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                Button(role: .destructive) {
                    store.deleteFile(fileName); fileName = nil
                } label: { Image(systemName: "trash") }
            }
            PhotosPicker(selection: $item, matching: .images) {
                Image(systemName: "photo.on.rectangle").foregroundStyle(Theme.accentText)
            }
        }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    fileName = store.saveImage(image, prefix: "receipt")
                }
            }
        }
    }
}

@MainActor
func defaultVehicleId(_ store: Store) -> String {
    store.selectedVehicle?.id ?? store.data.vehicles.first?.id ?? ""
}

// MARK: - Vehicle form

struct VehicleFormView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    let existing: Vehicle?
    @State private var draft: Vehicle
    @State private var vin = ""
    @State private var yearText = ""
    @State private var odometerDisplay: Double = 0
    @State private var photoItem: PhotosPickerItem? = nil
    @State private var showPaywall = false
    @State private var hasPurchase = false
    @State private var hasInsurance = false
    @State private var hasRegistration = false
    @State private var hasInspection = false

    init(existing: Vehicle?) {
        self.existing = existing
        _draft = State(initialValue: existing ?? Vehicle())
    }

    var body: some View {
        FormShell(title: store.t(existing == nil ? "Add vehicle" : "Edit vehicle")) {
            save()
        } content: {
            Section {
                HStack {
                    if let image = store.image(named: draft.photoFile) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 72, height: 72).clipped()
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    } else {
                        ZStack(alignment: .bottomTrailing) {
                            HeroImage(height: 72, asset: PosterArt.sunset)
                            Image(systemName: draft.kind.icon)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Theme.onAccent)
                                .frame(width: 28, height: 28)
                                .background(Theme.accent)
                                .clipShape(Circle())
                                .padding(5)
                        }
                        .frame(width: 96, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                            .stroke(Theme.line, lineWidth: 1))
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Text(store.t("Photo")).foregroundStyle(Theme.accentDeep)
                    }
                }
                TextField(store.t("Name"), text: $draft.name)
                Picker(store.t("Type"), selection: $draft.kind) {
                    ForEach(VehicleKind.allCases) { kind in
                        Text(store.t(kind.labelKey)).tag(kind)
                    }
                }
                TextField(store.t("Make"), text: $draft.make)
                TextField(store.t("Model"), text: $draft.model)
                TextField(store.t("Year"), text: $yearText).keyboardType(.numberPad)
                TextField(store.t("Trim"), text: $draft.trim)
            }
            Section {
                TextField(store.t("Plate"), text: $draft.plate)
                TextField(store.t("Registration"), text: $draft.registration)
                TextField(store.t("VIN"), text: $vin)
                    .textInputAutocapitalization(.characters)
                Text(store.t("VIN is stored securely in the Keychain and excluded from exports and sync."))
                    .font(.caption).foregroundStyle(Theme.secondary)
                Picker(store.t("Fuel type"), selection: $draft.fuelType) {
                    ForEach(Catalog.fuelTypes, id: \.self) { Text(store.t($0)).tag($0) }
                }
                TextField(store.t("Engine"), text: $draft.engine)
                TextField(store.t("Transmission"), text: $draft.transmission)
                HStack {
                    Text(store.t("Odometer"))
                    Spacer()
                    TextField("0", value: $odometerDisplay, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120)
                    Text(store.settings.distanceUnit == "mi" ? store.t("mi") : store.t("km"))
                        .foregroundStyle(Theme.secondary)
                }
                Picker(store.t("Ownership"), selection: $draft.ownership) {
                    ForEach(Catalog.ownershipOptions, id: \.self) { Text(store.t($0)).tag($0) }
                }
            }
            Section {
                Toggle(store.t("Purchase date"), isOn: $hasPurchase)
                if hasPurchase {
                    DatePicker(store.t("Purchase date"),
                               selection: Binding(get: { draft.purchaseDate ?? Date() },
                                                  set: { draft.purchaseDate = $0 }),
                               displayedComponents: .date)
                }
                HStack {
                    Text(store.t("Purchase price")); Spacer()
                    TextField("0", value: Binding(
                        get: { draft.purchasePrice ?? 0 },
                        set: { draft.purchasePrice = $0 > 0 ? $0 : nil }), format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120)
                }
                HStack {
                    Text(store.t("Estimated value")); Spacer()
                    TextField("0", value: Binding(
                        get: { draft.estimatedValue ?? 0 },
                        set: { draft.estimatedValue = $0 > 0 ? $0 : nil }), format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120)
                }
                TextField(store.t("Insurance provider"), text: $draft.insuranceProvider)
                Toggle(store.t("Insurance expiry"), isOn: $hasInsurance)
                if hasInsurance {
                    DatePicker(store.t("Insurance expiry"),
                               selection: Binding(get: { draft.insuranceExpiry ?? Date() },
                                                  set: { draft.insuranceExpiry = $0 }),
                               displayedComponents: .date)
                }
                Toggle(store.t("Registration expiry"), isOn: $hasRegistration)
                if hasRegistration {
                    DatePicker(store.t("Registration expiry"),
                               selection: Binding(get: { draft.registrationExpiry ?? Date() },
                                                  set: { draft.registrationExpiry = $0 }),
                               displayedComponents: .date)
                }
                Toggle(store.t("Inspection expiry"), isOn: $hasInspection)
                if hasInspection {
                    DatePicker(store.t("Inspection expiry"),
                               selection: Binding(get: { draft.inspectionExpiry ?? Date() },
                                                  set: { draft.inspectionExpiry = $0 }),
                               displayedComponents: .date)
                }
                TextField(store.t("Notes"), text: $draft.notes, axis: .vertical)
            }
        }
        .onAppear {
            vin = store.vin(for: draft.id)
            yearText = draft.year.map(String.init) ?? ""
            odometerDisplay = Fmt.displayDistance(km: draft.odometerKm, store.settings)
            hasPurchase = draft.purchaseDate != nil
            hasInsurance = draft.insuranceExpiry != nil
            hasRegistration = draft.registrationExpiry != nil
            hasInspection = draft.inspectionExpiry != nil
        }
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    draft.photoFile = store.saveImage(image, prefix: "vehicle")
                }
            }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private func save() {
        if existing == nil && store.data.vehicles.count >= 1
            && !monetization.can(.unlimitedVehicles) {
            showPaywall = true
            return
        }
        draft.year = Int(yearText)
        draft.odometerKm = Fmt.km(fromDisplay: odometerDisplay, store.settings)
        if !hasPurchase { draft.purchaseDate = nil }
        if !hasInsurance { draft.insuranceExpiry = nil }
        if !hasRegistration { draft.registrationExpiry = nil }
        if !hasInspection { draft.inspectionExpiry = nil }
        draft.updatedAt = Date()
        if let i = store.data.vehicles.firstIndex(where: { $0.id == draft.id }) {
            store.data.vehicles[i] = draft
        } else {
            store.data.vehicles.append(draft)
            store.data.selectedVehicleId = draft.id
        }
        store.setVIN(vin, for: draft.id)
        // Expiry dates become reminders automatically (deduplicated by title+vehicle).
        ensureExpiryReminder(title: "\(draft.displayName) — \(store.t("Insurance expiry"))",
                             category: "Insurance", date: draft.insuranceExpiry)
        ensureExpiryReminder(title: "\(draft.displayName) — \(store.t("Registration expiry"))",
                             category: "Registration", date: draft.registrationExpiry)
        ensureExpiryReminder(title: "\(draft.displayName) — \(store.t("Inspection expiry"))",
                             category: "Inspection", date: draft.inspectionExpiry)
        store.save()
    }

    private func ensureExpiryReminder(title: String, category: String, date: Date?) {
        guard let date else { return }
        if let i = store.data.reminders.firstIndex(where: {
            $0.vehicleId == draft.id && $0.category == category && !$0.completed
                && $0.title.hasSuffix(store.t(category == "Insurance" ? "Insurance expiry"
                    : category == "Registration" ? "Registration expiry" : "Inspection expiry"))
        }) {
            store.data.reminders[i].dueDate = date
            store.data.reminders[i].title = title
        } else {
            var r = Reminder()
            r.vehicleId = draft.id; r.title = title; r.category = category
            r.dueDate = date; r.notifyDaysBefore = 14; r.repeatMonths = 12
            store.data.reminders.append(r)
        }
    }
}

// MARK: - Fuel form (with OCR)

struct FuelFormView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    let existing: FuelRecord?
    @State private var draft: FuelRecord
    @State private var odometerDisplay: Double = 0
    @State private var quantityDisplay: Double = 0
    @State private var warning = ""
    @State private var scanItem: PhotosPickerItem? = nil
    @State private var ocr: OCRResult? = nil
    @State private var showPaywall = false
    @State private var scanning = false

    init(existing: FuelRecord?) {
        self.existing = existing
        _draft = State(initialValue: existing ?? FuelRecord())
    }

    var body: some View {
        FormShell(title: store.t(existing == nil ? "Add fuel" : "Edit fuel")) { save() } content: {
            if store.data.vehicles.isEmpty {
                Text(store.t("No vehicles yet")).foregroundStyle(Theme.secondary)
            }
            Section {
                PhotosPicker(selection: $scanItem, matching: .images) {
                    HStack(spacing: 14) {
                        ReadyIcon(systemName: "doc.viewfinder", size: 30)
                            .foregroundStyle(Theme.brand)
                            .frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.t("Scan receipt"))
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(store.t("Pump or receipt — we fill the numbers"))
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.secondary)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 18).padding(.vertical, 14)
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .background(Theme.surface,
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Theme.brand, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 6, bottom: 6, trailing: 6))
                .listRowBackground(Color.clear)
                if scanning {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                }
                if !warning.isEmpty {
                    Text(warning).font(.caption).foregroundStyle(Theme.amber)
                }
            }
            Section {
                VehiclePickerRow(vehicleId: $draft.vehicleId)
                DatePicker(store.t("Date"), selection: $draft.date, displayedComponents: .date)
                CentredValueField(label: store.t("Odometer"),
                    value: $odometerDisplay,
                    unit: store.settings.distanceUnit == "mi"
                        ? store.t("mi") : store.t("km"))
                Picker(store.t("Fuel type"), selection: $draft.fuelType) {
                    ForEach(Catalog.fuelTypes, id: \.self) { Text(store.t($0)).tag($0) }
                }
                CentredValueField(label: store.t("Quantity"),
                    value: $quantityDisplay,
                    unit: store.settings.volumeUnit == "litres"
                        ? store.t("L") : store.t("gal"))
                CentredValueField(label: store.t("Total cost"),
                    value: $draft.totalCost, unit: store.settings.currency)
                if quantityDisplay > 0 && draft.totalCost > 0 {
                    HStack {
                        Text(store.t("Price per unit")).foregroundStyle(Theme.secondary)
                        Spacer()
                        Text(Fmt.money(draft.totalCost / quantityDisplay, store.settings))
                            .monospacedDigit()
                    }
                }
                TextField(store.t("Station"), text: $draft.station)
                Toggle(store.t("Full tank"), isOn: $draft.isFull)
                if draft.isFull && quantityDisplay > 0 && odometerDisplay > 0 {
                    StatusPill(text: store.t("Economy updates after save"),
                               dot: Theme.green)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16,
                                                  bottom: 6, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                Text(store.t("Scanning is a Pro feature · manual entry is free"))
                    .font(.footnote).foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 24)
                TextField(store.t("Notes"), text: $draft.notes, axis: .vertical)
                ReceiptRow(fileName: $draft.receiptFile)
            }
        }
        .onAppear {
            if draft.vehicleId.isEmpty { draft.vehicleId = defaultVehicleId(store) }
            if let v = store.data.vehicles.first(where: { $0.id == draft.vehicleId }),
               existing == nil {
                draft.fuelType = v.fuelType
                odometerDisplay = Fmt.displayDistance(km: v.odometerKm, store.settings)
            } else {
                odometerDisplay = Fmt.displayDistance(km: draft.odometerKm, store.settings)
            }
            quantityDisplay = Fmt.displayVolume(litres: draft.quantityLitres, store.settings)
            checkDuplicate()
        }
        .onChange(of: odometerDisplay) { _, _ in checkDuplicate() }
        .onChange(of: scanItem) { _, newItem in
            guard let newItem else { return }
            if !monetization.can(.ocr) { showPaywall = true; return }
            scanning = true
            Task {
                defer { scanning = false }
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    ocr = await ReceiptOCR.recognize(image)
                }
            }
        }
        .sheet(item: Binding(get: { ocr.map { OCRBox(result: $0) } },
                             set: { if $0 == nil { ocr = nil } })) { box in
            OCRConfirmView(result: box.result) { confirmed in
                if let total = confirmed.total { draft.totalCost = total }
                if let qty = confirmed.quantity { quantityDisplay = qty }
                if let odo = confirmed.odometer { odometerDisplay = odo }
                ocr = nil
            }
        }
        .sheet(isPresented: $showPaywall) { PaywallView() }
    }

    private func checkDuplicate() {
        let km = Fmt.km(fromDisplay: odometerDisplay, store.settings)
        let duplicate = store.data.fuels.contains {
            $0.id != draft.id && $0.vehicleId == draft.vehicleId
                && abs($0.odometerKm - km) < 0.5
                && Calendar.current.isDate($0.date, inSameDayAs: draft.date)
        }
        warning = duplicate
            ? store.t("A record with this odometer already exists for this vehicle.") : ""
    }

    private func save() {
        guard !draft.vehicleId.isEmpty else { return }
        draft.odometerKm = Fmt.km(fromDisplay: odometerDisplay, store.settings)
        draft.quantityLitres = Fmt.litres(fromDisplay: quantityDisplay, store.settings)
        draft.pricePerLitre = draft.quantityLitres > 0
            ? draft.totalCost / draft.quantityLitres : 0
        let duplicate = store.data.fuels.contains {
            $0.id != draft.id && $0.vehicleId == draft.vehicleId
                && abs($0.odometerKm - draft.odometerKm) < 0.5
                && Calendar.current.isDate($0.date, inSameDayAs: draft.date)
        }
        if duplicate { warning = store.t("A record with this odometer already exists for this vehicle.") }
        if let i = store.data.fuels.firstIndex(where: { $0.id == draft.id }) {
            store.data.fuels[i] = draft
        } else {
            store.data.fuels.append(draft)
        }
        store.bumpOdometer(vehicleId: draft.vehicleId, km: draft.odometerKm)
        store.save()
    }
}

struct OCRBox: Identifiable {
    let id = UUID()
    let result: OCRResult
}

struct OCRConfirmView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let result: OCRResult
    let apply: (OCRResult) -> Void
    @State private var total: Double = 0
    @State private var quantity: Double = 0
    @State private var odometer: Double = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(store.t("Check the values before saving. Nothing is saved automatically."))
                        .font(.caption).foregroundStyle(Theme.secondary)
                    if result.rawText.isEmpty {
                        Text(store.t("No text found in this image."))
                            .foregroundStyle(Theme.accentText)
                    }
                    HStack { Text(store.t("Total cost")); Spacer()
                        TextField("0", value: $total, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            .frame(width: 120) }
                    HStack { Text(store.t("Quantity")); Spacer()
                        TextField("0", value: $quantity, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            .frame(width: 120) }
                    HStack { Text(store.t("Odometer")); Spacer()
                        TextField("0", value: $odometer, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            .frame(width: 120) }
                }
            }
            .scrollContentBackground(.hidden).background(Theme.bg)
            .navigationTitle(store.t("Confirm scanned values"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(store.t("Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.t("Apply")) {
                        var confirmed = result
                        confirmed.total = total > 0 ? total : nil
                        confirmed.quantity = quantity > 0 ? quantity : nil
                        confirmed.odometer = odometer > 0 ? odometer : nil
                        apply(confirmed)
                        dismiss()
                    }.fontWeight(.semibold)
                }
            }
            .onAppear {
                total = result.total ?? 0
                quantity = result.quantity ?? 0
                odometer = result.odometer ?? 0
            }
        }
    }
}

// MARK: - Charge form

struct ChargeFormView: View {
    @EnvironmentObject var store: Store
    let existing: ChargeRecord?
    @State private var draft: ChargeRecord
    @State private var odometerDisplay: Double = 0
    init(existing: ChargeRecord?) {
        self.existing = existing
        _draft = State(initialValue: existing ?? ChargeRecord())
    }
    var body: some View {
        FormShell(title: store.t(existing == nil ? "Add charge" : "Edit charge")) { save() } content: {
            Section {
                VehiclePickerRow(vehicleId: $draft.vehicleId)
                DatePicker(store.t("Date"), selection: $draft.date, displayedComponents: .date)
                HStack { Text(store.t("Odometer")); Spacer()
                    TextField("0", value: $odometerDisplay, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120) }
                HStack { Text(store.t("Battery start %")); Spacer()
                    TextField("0", value: $draft.startPercent, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 80) }
                HStack { Text(store.t("Battery end %")); Spacer()
                    TextField("0", value: $draft.endPercent, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 80) }
                HStack { Text(store.t("Energy (kWh)")); Spacer()
                    TextField("0", value: $draft.kWh, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 100) }
                HStack { Text(store.t("Cost")); Spacer()
                    TextField("0", value: $draft.cost, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120)
                    Text(store.settings.currency).foregroundStyle(Theme.secondary) }
                if let per = draft.costPerKWh {
                    HStack { Text("kWh").foregroundStyle(Theme.secondary); Spacer()
                        Text(Fmt.money(per, store.settings)).monospacedDigit() }
                }
                TextField(store.t("Location"), text: $draft.location)
                Picker(store.t("Charger type"), selection: $draft.chargerType) {
                    ForEach(Catalog.chargerTypes, id: \.self) {
                        Text($0 == "Home" ? store.t("Home charger") : store.t($0)).tag($0)
                    }
                }
                HStack { Text(store.t("Duration (minutes)")); Spacer()
                    TextField("0", value: $draft.durationMinutes, format: .number)
                        .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        .frame(width: 80) }
                TextField(store.t("Notes"), text: $draft.notes, axis: .vertical)
                ReceiptRow(fileName: $draft.receiptFile)
            }
        }
        .onAppear {
            if draft.vehicleId.isEmpty { draft.vehicleId = defaultVehicleId(store) }
            odometerDisplay = Fmt.displayDistance(km: draft.odometerKm, store.settings)
        }
    }
    private func save() {
        guard !draft.vehicleId.isEmpty else { return }
        draft.odometerKm = Fmt.km(fromDisplay: odometerDisplay, store.settings)
        draft.startPercent = min(max(draft.startPercent, 0), 100)
        draft.endPercent = min(max(draft.endPercent, 0), 100)
        if let i = store.data.charges.firstIndex(where: { $0.id == draft.id }) {
            store.data.charges[i] = draft
        } else { store.data.charges.append(draft) }
        store.bumpOdometer(vehicleId: draft.vehicleId, km: draft.odometerKm)
        store.save()
    }
}

// MARK: - Maintenance form

struct MaintenanceFormView: View {
    @EnvironmentObject var store: Store
    let existing: MaintenanceRecord?
    @State private var draft: MaintenanceRecord
    @State private var odometerDisplay: Double = 0
    @State private var nextOdometerDisplay: Double = 0
    @State private var hasNextDate = false
    @State private var hasNextMileage = false
    @State private var customCategory = ""
    init(existing: MaintenanceRecord?) {
        self.existing = existing
        _draft = State(initialValue: existing ?? MaintenanceRecord())
    }
    var categories: [String] {
        Catalog.maintenanceCategories + store.data.customMaintenanceCategories
    }
    var body: some View {
        FormShell(title: store.t(existing == nil ? "Add service" : "Edit service")) { save() } content: {
            Section {
                VehiclePickerRow(vehicleId: $draft.vehicleId)
                TextField(store.t("Title"), text: $draft.title)
                Picker(store.t("Category"), selection: $draft.category) {
                    ForEach(categories, id: \.self) { Text(store.t($0)).tag($0) }
                }
                HStack {
                    TextField(store.t("Custom category"), text: $customCategory)
                    Button(store.t("Add")) {
                        let name = customCategory.trimmingCharacters(in: .whitespaces)
                        guard !name.isEmpty else { return }
                        if !store.data.customMaintenanceCategories.contains(name) {
                            store.data.customMaintenanceCategories.append(name)
                        }
                        draft.category = name
                        customCategory = ""
                        store.save()
                    }
                }
                DatePicker(store.t("Date"), selection: $draft.date, displayedComponents: .date)
                HStack { Text(store.t("Odometer")); Spacer()
                    TextField("0", value: $odometerDisplay, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120) }
                HStack { Text(store.t("Cost")); Spacer()
                    TextField("0", value: $draft.cost, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120)
                    Text(store.settings.currency).foregroundStyle(Theme.secondary) }
                TextField(store.t("Workshop"), text: $draft.provider)
                TextField(store.t("Description"), text: $draft.descriptionText, axis: .vertical)
                TextField(store.t("Parts replaced"), text: $draft.parts, axis: .vertical)
                TextField(store.t("Notes"), text: $draft.notes, axis: .vertical)
                ReceiptRow(fileName: $draft.receiptFile)
            }
            Section {
                Toggle(store.t("Next service date"), isOn: $hasNextDate)
                if hasNextDate {
                    DatePicker(store.t("Next service date"),
                               selection: Binding(get: { draft.nextDate ?? Date() },
                                                  set: { draft.nextDate = $0 }),
                               displayedComponents: .date)
                }
                Toggle(store.t("Next service mileage"), isOn: $hasNextMileage)
                if hasNextMileage {
                    HStack { Text(store.t("Next service mileage")); Spacer()
                        TextField("0", value: $nextOdometerDisplay, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            .frame(width: 120) }
                }
            }
        }
        .onAppear {
            if draft.vehicleId.isEmpty { draft.vehicleId = defaultVehicleId(store) }
            odometerDisplay = Fmt.displayDistance(km: draft.odometerKm, store.settings)
            nextOdometerDisplay = Fmt.displayDistance(km: draft.nextOdometerKm ?? 0, store.settings)
            hasNextDate = draft.nextDate != nil
            hasNextMileage = draft.nextOdometerKm != nil
        }
    }
    private func save() {
        guard !draft.vehicleId.isEmpty else { return }
        draft.odometerKm = Fmt.km(fromDisplay: odometerDisplay, store.settings)
        draft.nextOdometerKm = hasNextMileage
            ? Fmt.km(fromDisplay: nextOdometerDisplay, store.settings) : nil
        if !hasNextDate { draft.nextDate = nil }
        if draft.title.isEmpty { draft.title = draft.category }
        if let i = store.data.maintenances.firstIndex(where: { $0.id == draft.id }) {
            store.data.maintenances[i] = draft
        } else { store.data.maintenances.append(draft) }
        store.bumpOdometer(vehicleId: draft.vehicleId, km: draft.odometerKm)
        // Next-service becomes a reminder (one active per vehicle+category).
        if draft.nextDate != nil || draft.nextOdometerKm != nil {
            let title = draft.title
            if let i = store.data.reminders.firstIndex(where: {
                $0.vehicleId == draft.vehicleId && $0.category == "Service"
                    && $0.title == title && !$0.completed
            }) {
                store.data.reminders[i].dueDate = draft.nextDate
                store.data.reminders[i].dueOdometerKm = draft.nextOdometerKm
            } else {
                var r = Reminder()
                r.vehicleId = draft.vehicleId; r.title = title; r.category = "Service"
                r.dueDate = draft.nextDate; r.dueOdometerKm = draft.nextOdometerKm
                store.data.reminders.append(r)
            }
        }
        store.save()
    }
}

// MARK: - Expense form

struct ExpenseFormView: View {
    @EnvironmentObject var store: Store
    let existing: ExpenseRecord?
    @State private var draft: ExpenseRecord
    @State private var customCategory = ""
    init(existing: ExpenseRecord?) {
        self.existing = existing
        _draft = State(initialValue: existing ?? ExpenseRecord())
    }
    var categories: [String] {
        Catalog.expenseCategories + store.data.customExpenseCategories
    }
    var body: some View {
        FormShell(title: store.t(existing == nil ? "Add expense" : "Edit expense")) { save() } content: {
            Section {
                VehiclePickerRow(vehicleId: $draft.vehicleId)
                TextField(store.t("Title"), text: $draft.title)
                Picker(store.t("Category"), selection: $draft.category) {
                    ForEach(categories, id: \.self) { Text(store.t($0)).tag($0) }
                }
                HStack {
                    TextField(store.t("Custom category"), text: $customCategory)
                    Button(store.t("Add")) {
                        let name = customCategory.trimmingCharacters(in: .whitespaces)
                        guard !name.isEmpty else { return }
                        if !store.data.customExpenseCategories.contains(name) {
                            store.data.customExpenseCategories.append(name)
                        }
                        draft.category = name
                        customCategory = ""
                        store.save()
                    }
                }
                DatePicker(store.t("Date"), selection: $draft.date, displayedComponents: .date)
                HStack { Text(store.t("Amount")); Spacer()
                    TextField("0", value: $draft.amount, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120)
                    Text(store.settings.currency).foregroundStyle(Theme.secondary) }
                Picker(store.t("Recurring"), selection: $draft.recurring) {
                    Text(store.t("None")).tag("None")
                    Text(store.t("Monthly")).tag("Monthly")
                    Text(store.t("Yearly")).tag("Yearly")
                }
                TextField(store.t("Notes"), text: $draft.notes, axis: .vertical)
                ReceiptRow(fileName: $draft.receiptFile)
            }
        }
        .onAppear {
            if draft.vehicleId.isEmpty { draft.vehicleId = defaultVehicleId(store) }
        }
    }
    private func save() {
        guard !draft.vehicleId.isEmpty else { return }
        if draft.title.isEmpty { draft.title = draft.category }
        if let i = store.data.expenses.firstIndex(where: { $0.id == draft.id }) {
            store.data.expenses[i] = draft
        } else { store.data.expenses.append(draft) }
        store.save()
    }
}

// MARK: - Income form

struct IncomeFormView: View {
    @EnvironmentObject var store: Store
    let existing: IncomeRecord?
    @State private var draft: IncomeRecord
    init(existing: IncomeRecord?) {
        self.existing = existing
        _draft = State(initialValue: existing ?? IncomeRecord())
    }
    var body: some View {
        FormShell(title: store.t(existing == nil ? "Add income" : "Edit income")) { save() } content: {
            Section {
                VehiclePickerRow(vehicleId: $draft.vehicleId)
                TextField(store.t("Title"), text: $draft.title)
                Picker(store.t("Source"), selection: $draft.source) {
                    ForEach(Catalog.incomeSources, id: \.self) { Text(store.t($0)).tag($0) }
                }
                DatePicker(store.t("Date"), selection: $draft.date, displayedComponents: .date)
                HStack { Text(store.t("Amount")); Spacer()
                    TextField("0", value: $draft.amount, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120)
                    Text(store.settings.currency).foregroundStyle(Theme.secondary) }
                TextField(store.t("Notes"), text: $draft.notes, axis: .vertical)
            }
        }
        .onAppear {
            if draft.vehicleId.isEmpty { draft.vehicleId = defaultVehicleId(store) }
        }
    }
    private func save() {
        guard !draft.vehicleId.isEmpty else { return }
        if draft.title.isEmpty { draft.title = draft.source }
        if let i = store.data.incomes.firstIndex(where: { $0.id == draft.id }) {
            store.data.incomes[i] = draft
        } else { store.data.incomes.append(draft) }
        store.save()
    }
}

// MARK: - Reminder form

struct ReminderFormView: View {
    @EnvironmentObject var store: Store
    let existing: Reminder?
    @State private var draft: Reminder
    @State private var hasDate = true
    @State private var hasMileage = false
    @State private var dueMileageDisplay: Double = 0
    @State private var repeatKmDisplay: Double = 0
    init(existing: Reminder?) {
        self.existing = existing
        _draft = State(initialValue: existing ?? Reminder())
    }
    var body: some View {
        FormShell(title: store.t(existing == nil ? "Add reminder" : "Edit reminder")) { save() } content: {
            Section {
                TextField(store.t("Title"), text: $draft.title)
                Picker(store.t("Category"), selection: $draft.category) {
                    ForEach(Catalog.reminderCategories, id: \.self) { Text(store.t($0)).tag($0) }
                }
                Picker(store.t("Vehicle"), selection: Binding(
                    get: { draft.vehicleId ?? "" },
                    set: { draft.vehicleId = $0.isEmpty ? nil : $0 })) {
                    Text(store.t("All")).tag("")
                    ForEach(store.data.vehicles) { v in Text(v.displayName).tag(v.id) }
                }
                Toggle(store.t("Due date"), isOn: $hasDate)
                if hasDate {
                    DatePicker(store.t("Due date"),
                               selection: Binding(get: { draft.dueDate ?? Date() },
                                                  set: { draft.dueDate = $0 }),
                               displayedComponents: .date)
                    Stepper("\(store.t("Notify days before")): \(draft.notifyDaysBefore)",
                            value: $draft.notifyDaysBefore, in: 0...90)
                }
                Toggle(store.t("Due mileage"), isOn: $hasMileage)
                if hasMileage {
                    HStack { Text(store.t("Due mileage")); Spacer()
                        TextField("0", value: $dueMileageDisplay, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                            .frame(width: 120) }
                    Text(store.t("Mileage reminders are checked in the app when you update the odometer."))
                        .font(.caption).foregroundStyle(Theme.secondary)
                }
                Stepper("\(store.t("Repeat every (months)")): \(draft.repeatMonths)",
                        value: $draft.repeatMonths, in: 0...60)
                HStack { Text(store.t("Repeat every (distance)")); Spacer()
                    TextField("0", value: $repeatKmDisplay, format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                        .frame(width: 120) }
                Text(store.t("Insurance, registration and inspection reminders are yours to set — no government service is connected."))
                    .font(.caption).foregroundStyle(Theme.secondary)
            }
        }
        .onAppear {
            if draft.vehicleId == nil && existing == nil {
                draft.vehicleId = defaultVehicleId(store)
            }
            hasDate = draft.dueDate != nil || existing == nil
            hasMileage = draft.dueOdometerKm != nil
            dueMileageDisplay = Fmt.displayDistance(km: draft.dueOdometerKm ?? 0, store.settings)
            repeatKmDisplay = Fmt.displayDistance(km: draft.repeatKm, store.settings)
            if draft.dueDate == nil {
                draft.dueDate = Calendar.current.date(byAdding: .month, value: 1, to: Date())
            }
        }
    }
    private func save() {
        if draft.title.isEmpty { draft.title = draft.category }
        if !hasDate { draft.dueDate = nil }
        draft.dueOdometerKm = hasMileage
            ? Fmt.km(fromDisplay: dueMileageDisplay, store.settings) : nil
        draft.repeatKm = Fmt.km(fromDisplay: repeatKmDisplay, store.settings)
        draft.snoozedUntil = nil
        if let i = store.data.reminders.firstIndex(where: { $0.id == draft.id }) {
            store.data.reminders[i] = draft
        } else { store.data.reminders.append(draft) }
        store.requestNotifications()
        store.save()
    }
}

// MARK: - Document form

struct DocumentFormView: View {
    @EnvironmentObject var store: Store
    let vehicleId: String?
    @State private var draft = DocumentRecord()
    @State private var hasExpiry = false
    @State private var item: PhotosPickerItem? = nil
    var body: some View {
        FormShell(title: store.t("Add document")) { save() } content: {
            Section {
                TextField(store.t("Title"), text: $draft.title)
                Picker(store.t("Type"), selection: $draft.kind) {
                    ForEach(Catalog.documentKinds, id: \.self) { Text(store.t($0)).tag($0) }
                }
                Picker(store.t("Vehicle"), selection: Binding(
                    get: { draft.vehicleId ?? "" },
                    set: { draft.vehicleId = $0.isEmpty ? nil : $0 })) {
                    Text(store.t("All")).tag("")
                    ForEach(store.data.vehicles) { v in Text(v.displayName).tag(v.id) }
                }
                HStack {
                    Text(store.t("Photo"))
                    Spacer()
                    if let image = store.image(named: draft.fileName) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 44, height: 44).clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    PhotosPicker(selection: $item, matching: .images) {
                        Image(systemName: "photo.on.rectangle").foregroundStyle(Theme.accentText)
                    }
                }
                Toggle(store.t("Expiry"), isOn: $hasExpiry)
                if hasExpiry {
                    DatePicker(store.t("Expiry"),
                               selection: Binding(get: { draft.expiryDate ?? Date() },
                                                  set: { draft.expiryDate = $0 }),
                               displayedComponents: .date)
                }
                TextField(store.t("Notes"), text: $draft.notes, axis: .vertical)
            }
        }
        .onAppear { draft.vehicleId = vehicleId }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    draft.fileName = store.saveImage(image, prefix: "document") ?? ""
                }
            }
        }
    }
    private func save() {
        if !hasExpiry { draft.expiryDate = nil }
        if draft.title.isEmpty { draft.title = draft.kind }
        store.data.documents.append(draft)
        if let expiry = draft.expiryDate {
            var r = Reminder()
            r.vehicleId = draft.vehicleId
            r.title = "\(draft.title) — \(store.t("Expiry"))"
            r.category = draft.kind == "Insurance" ? "Insurance"
                : draft.kind == "Registration" ? "Registration"
                : draft.kind == "Inspection" ? "Inspection" : "Custom"
            r.dueDate = expiry
            r.notifyDaysBefore = 14
            store.data.reminders.append(r)
        }
        store.save()
    }
}
