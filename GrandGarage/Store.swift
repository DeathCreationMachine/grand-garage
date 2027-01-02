import Foundation
import UIKit
import UserNotifications
import Security

enum Keychain {
    static func set(_ value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.abdulrahman.grandgarage",
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        if value.isEmpty { return }
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
    static func get(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.abdulrahman.grandgarage",
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

@MainActor
final class Store: ObservableObject {
    @Published var data = AppData()
    @Published var syncStatus = ""
    @Published var authMessage = ""

    private var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("grandgarage.json")
    }
    var filesDir: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("files", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    init() { load() }

    func t(_ key: String) -> String { L.t(key, data.settings.language) }
    var settings: AppSettings { data.settings }
    var selectedVehicle: Vehicle? {
        data.vehicles.first { $0.id == data.selectedVehicleId } ?? data.vehicles.first
    }

    func load() {
        guard let raw = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(AppData.self, from: raw) else { return }
        data = decoded
        // Until the user picks a language manually, follow the device
        // language on every launch (fresh installs already start there
        // via AppSettings' default). A manual pick is never overridden.
        // Not saved here — the next save() persists it; until then each
        // launch simply recomputes the same default.
        if !data.settings.languageManuallyChosen {
            data.settings.language = L.systemDefaultLanguage
        }
    }

    /// Manual language pick (onboarding chips / Settings picker).
    /// Marks the choice so later launches respect it instead of
    /// following the device language.
    func setLanguage(_ language: String) {
        data.settings.language = language
        data.settings.languageManuallyChosen = true
        save()
    }

    func save() {
        data.updatedAt = Date()
        if let raw = try? JSONEncoder().encode(data) {
            try? raw.write(to: fileURL, options: .atomic)
        }
        scheduleNotifications()
    }

    // MARK: VIN (Keychain only — never in JSON, export or sync)
    func vin(for vehicleId: String) -> String { Keychain.get(account: "vin-\(vehicleId)") }
    func setVIN(_ vin: String, for vehicleId: String) {
        Keychain.set(vin.trimmingCharacters(in: .whitespaces), account: "vin-\(vehicleId)")
    }

    // MARK: Files (vehicle photos, receipts, documents)
    @discardableResult
    func saveImage(_ image: UIImage, prefix: String) -> String? {
        let resized = image.resized(maxDimension: 1600)
        guard let jpeg = resized.jpegData(compressionQuality: 0.82) else { return nil }
        let name = "\(prefix)-\(UUID().uuidString).jpg"
        do { try jpeg.write(to: filesDir.appendingPathComponent(name)); return name }
        catch { return nil }
    }
    func image(named name: String?) -> UIImage? {
        guard let name, !name.isEmpty else { return nil }
        return UIImage(contentsOfFile: filesDir.appendingPathComponent(name).path)
    }
    func deleteFile(_ name: String?) {
        guard let name, !name.isEmpty else { return }
        try? FileManager.default.removeItem(at: filesDir.appendingPathComponent(name))
    }

    // MARK: Vehicle helpers
    func bumpOdometer(vehicleId: String, km: Double) {
        guard km > 0, let i = data.vehicles.firstIndex(where: { $0.id == vehicleId }),
              km > data.vehicles[i].odometerKm else { return }
        data.vehicles[i].odometerKm = km
        data.vehicles[i].updatedAt = Date()
    }

    func deleteVehicle(_ vehicle: Vehicle) {
        deleteFile(vehicle.photoFile)
        for f in data.fuels where f.vehicleId == vehicle.id { deleteFile(f.receiptFile) }
        for c in data.charges where c.vehicleId == vehicle.id { deleteFile(c.receiptFile) }
        for m in data.maintenances where m.vehicleId == vehicle.id { deleteFile(m.receiptFile) }
        for e in data.expenses where e.vehicleId == vehicle.id { deleteFile(e.receiptFile) }
        for d in data.documents where d.vehicleId == vehicle.id { deleteFile(d.fileName) }
        data.vehicles.removeAll { $0.id == vehicle.id }
        data.fuels.removeAll { $0.vehicleId == vehicle.id }
        data.charges.removeAll { $0.vehicleId == vehicle.id }
        data.maintenances.removeAll { $0.vehicleId == vehicle.id }
        data.expenses.removeAll { $0.vehicleId == vehicle.id }
        data.incomes.removeAll { $0.vehicleId == vehicle.id }
        data.reminders.removeAll { $0.vehicleId == vehicle.id }
        data.documents.removeAll { $0.vehicleId == vehicle.id }
        setVIN("", for: vehicle.id)
        if data.selectedVehicleId == vehicle.id {
            data.selectedVehicleId = data.vehicles.first?.id
        }
        save()
    }

    /// Total recorded cost for a vehicle (fuel + charging + service + expenses).
    func totalCost(vehicleId: String) -> Double {
        data.fuels.filter { $0.vehicleId == vehicleId }.reduce(0) { $0 + $1.totalCost }
        + data.charges.filter { $0.vehicleId == vehicleId }.reduce(0) { $0 + $1.cost }
        + data.maintenances.filter { $0.vehicleId == vehicleId }.reduce(0) { $0 + $1.cost }
        + data.expenses.filter { $0.vehicleId == vehicleId }.reduce(0) { $0 + $1.amount }
    }
    func monthCost(vehicleId: String?) -> Double {
        let cal = Calendar.current
        func inMonth(_ d: Date) -> Bool { cal.isDate(d, equalTo: Date(), toGranularity: .month) }
        func match(_ id: String) -> Bool { vehicleId == nil || vehicleId == id }
        return data.fuels.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.totalCost }
        + data.charges.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.cost }
        + data.maintenances.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.cost }
        + data.expenses.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.amount }
    }
    /// Cost in the month `offset` months ago (0 = this month).
    func monthCost(vehicleId: String?, monthsAgo offset: Int) -> Double {
        let cal = Calendar.current
        guard let target = cal.date(byAdding: .month, value: -offset, to: Date())
        else { return 0 }
        func inMonth(_ d: Date) -> Bool {
            cal.isDate(d, equalTo: target, toGranularity: .month)
        }
        func match(_ id: String) -> Bool { vehicleId == nil || vehicleId == id }
        return data.fuels.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.totalCost }
        + data.charges.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.cost }
        + data.maintenances.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.cost }
        + data.expenses.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.amount }
    }

    /// Total recorded cost per recorded kilometre. Nil when the
    /// records do not cover a distance yet — never guessed.
    func costPerKm(vehicleId: String) -> Double? {
        let dist = recordedDistanceKm(vehicleId: vehicleId)
        guard dist > 0 else { return nil }
        return totalCost(vehicleId: vehicleId) / dist
    }

    /// Total recorded cost per day since the first record (or
    /// purchase / vehicle creation, whichever is earliest).
    func costPerDay(vehicle: Vehicle) -> Double? {
        var dates = data.fuels.filter { $0.vehicleId == vehicle.id }.map(\.date)
        dates += data.charges.filter { $0.vehicleId == vehicle.id }.map(\.date)
        dates += data.maintenances.filter { $0.vehicleId == vehicle.id }.map(\.date)
        dates += data.expenses.filter { $0.vehicleId == vehicle.id }.map(\.date)
        if let purchase = vehicle.purchaseDate { dates.append(purchase) }
        guard let first = dates.min() else { return nil }
        let days = max(1, Calendar.current.dateComponents(
            [.day], from: Calendar.current.startOfDay(for: first),
            to: Calendar.current.startOfDay(for: Date())).day ?? 1)
        return totalCost(vehicleId: vehicle.id) / Double(days)
    }

    /// Nearest document expiry for a vehicle: insurance,
    /// registration and inspection dates plus document records.
    /// Free for everyone — safety reminders are never paywalled.
    func nearestExpiry(vehicle: Vehicle)
        -> (titleKey: String, date: Date, days: Int)? {
        var items: [(String, Date)] = []
        if let d = vehicle.insuranceExpiry { items.append(("Insurance expiry", d)) }
        if let d = vehicle.registrationExpiry { items.append(("Registration expiry", d)) }
        if let d = vehicle.inspectionExpiry { items.append(("Inspection expiry", d)) }
        for doc in data.documents where doc.vehicleId == vehicle.id {
            if let d = doc.expiryDate { items.append((doc.kind, d)) }
        }
        guard let nearest = items.min(by: { $0.1 < $1.1 }) else { return nil }
        let days = Calendar.current.dateComponents(
            [.day], from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: nearest.1)).day ?? 0
        return (nearest.0, nearest.1, days)
    }

    /// Save a confirmed CSV import, skipping exact duplicates.
    /// Returns how many records were added / skipped.
    @discardableResult
    func applyImport(_ preview: ImportPreview) -> (added: Int, skipped: Int) {
        var added = 0, skipped = 0
        for fuel in preview.fuels {
            let duplicate = data.fuels.contains {
                $0.vehicleId == fuel.vehicleId
                && Calendar.current.isDate($0.date, inSameDayAs: fuel.date)
                && abs($0.odometerKm - fuel.odometerKm) < 0.5
                && abs($0.totalCost - fuel.totalCost) < 0.01
            }
            if duplicate { skipped += 1 } else {
                data.fuels.append(fuel); added += 1
                bumpOdometer(vehicleId: fuel.vehicleId, km: fuel.odometerKm)
            }
        }
        for expense in preview.expenses {
            let duplicate = data.expenses.contains {
                $0.vehicleId == expense.vehicleId
                && Calendar.current.isDate($0.date, inSameDayAs: expense.date)
                && abs($0.amount - expense.amount) < 0.01
                && $0.title == expense.title
            }
            if duplicate { skipped += 1 } else {
                data.expenses.append(expense); added += 1
            }
        }
        if added > 0 { save(); Haptics.success() }
        return (added, skipped)
    }

    /// Distance span covered by records, for cost-per-distance.
    func recordedDistanceKm(vehicleId: String) -> Double {
        var readings = data.fuels.filter { $0.vehicleId == vehicleId }.map(\.odometerKm)
        readings += data.charges.filter { $0.vehicleId == vehicleId }.map(\.odometerKm)
        readings += data.maintenances.filter { $0.vehicleId == vehicleId }.map(\.odometerKm)
        readings = readings.filter { $0 > 0 }
        guard let lo = readings.min(), let hi = readings.max(), hi > lo else { return 0 }
        return hi - lo
    }

    // MARK: Reminders
    func reminderState(_ r: Reminder) -> String {
        if r.completed { return "Completed" }
        let vehicle = data.vehicles.first { $0.id == r.vehicleId }
        if let dueKm = r.dueOdometerKm, let vehicle, vehicle.odometerKm >= dueKm {
            return "Overdue"
        }
        if let due = r.snoozedUntil ?? r.dueDate {
            if due < Date() { return "Overdue" }
            if due.timeIntervalSinceNow < 14 * 86400 { return "Due soon" }
        }
        if let dueKm = r.dueOdometerKm, let vehicle, dueKm - vehicle.odometerKm <= 1000 {
            return "Due soon"
        }
        return "Upcoming"
    }

    func completeReminder(_ r: Reminder) {
        guard let i = data.reminders.firstIndex(where: { $0.id == r.id }) else { return }
        var next = data.reminders[i]
        next.history.append(ISO8601DateFormatter().string(from: Date()))
        if r.repeatMonths > 0 || r.repeatKm > 0 {
            if r.repeatMonths > 0 {
                let base = r.dueDate ?? Date()
                next.dueDate = Calendar.current.date(byAdding: .month, value: r.repeatMonths, to: base)
            }
            if r.repeatKm > 0, let vehicle = data.vehicles.first(where: { $0.id == r.vehicleId }) {
                next.dueOdometerKm = vehicle.odometerKm + r.repeatKm
            }
            next.completed = false
            next.snoozedUntil = nil
        } else {
            next.completed = true
        }
        data.reminders[i] = next
        save()
    }

    func requestNotifications() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
    }

    /// One notification per active date reminder (identifier = reminder id,
    /// so rescheduling replaces instead of duplicating). Mileage-only
    /// reminders have no date trigger and are surfaced in-app.
    func scheduleNotifications() {
        let center = UNUserNotificationCenter.current()
        let active = data.reminders.filter { !$0.completed && data.settings.notificationsEnabled }
        center.getPendingNotificationRequests { pending in
            let wanted = Set(active.map(\.id))
            let stale = pending.map(\.identifier).filter { !wanted.contains($0) }
            if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: stale) }
        }
        for r in active {
            guard let due = r.snoozedUntil ?? r.dueDate else { continue }
            let fire = due.addingTimeInterval(-Double(r.notifyDaysBefore) * 86400)
            guard fire > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.title = "Grand Garage"
            content.body = r.title
            content.sound = .default
            let comps = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: r.id, content: content, trigger: trigger))
        }
    }

    // MARK: Export (VIN and files excluded by design)
    func exportCSV() -> URL? {
        var lines = ["type,vehicle,date,odometer_km,category,title,amount,quantity_litres,notes"]
        func esc(_ s: String) -> String {
            "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        func vehicleName(_ id: String) -> String {
            data.vehicles.first { $0.id == id }?.displayName ?? ""
        }
        let df = ISO8601DateFormatter()
        for f in data.fuels.sorted(by: { $0.date < $1.date }) {
            lines.append(["fuel", esc(vehicleName(f.vehicleId)), df.string(from: f.date),
                "\(f.odometerKm)", esc(f.fuelType), esc(f.station),
                "\(f.totalCost)", "\(f.quantityLitres)", esc(f.notes)].joined(separator: ","))
        }
        for c in data.charges.sorted(by: { $0.date < $1.date }) {
            lines.append(["charge", esc(vehicleName(c.vehicleId)), df.string(from: c.date),
                "\(c.odometerKm)", esc(c.chargerType), esc(c.location),
                "\(c.cost)", "\(c.kWh)", esc(c.notes)].joined(separator: ","))
        }
        for m in data.maintenances.sorted(by: { $0.date < $1.date }) {
            lines.append(["service", esc(vehicleName(m.vehicleId)), df.string(from: m.date),
                "\(m.odometerKm)", esc(m.category), esc(m.title),
                "\(m.cost)", "", esc(m.notes)].joined(separator: ","))
        }
        for e in data.expenses.sorted(by: { $0.date < $1.date }) {
            lines.append(["expense", esc(vehicleName(e.vehicleId)), df.string(from: e.date),
                e.odometerKm.map { "\($0)" } ?? "", esc(e.category), esc(e.title),
                "\(e.amount)", "", esc(e.notes)].joined(separator: ","))
        }
        for i in data.incomes.sorted(by: { $0.date < $1.date }) {
            lines.append(["income", esc(vehicleName(i.vehicleId)), df.string(from: i.date),
                i.odometerKm.map { "\($0)" } ?? "", esc(i.source), esc(i.title),
                "\(i.amount)", "", esc(i.notes)].joined(separator: ","))
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("grand-garage-export.csv")
        do { try lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
             return url } catch { return nil }
    }

    func exportPDF() -> URL? {
        let s = settings
        var text = "Grand Garage — \(t("Reports"))\n\n"
        for v in data.vehicles {
            text += "\(v.displayName)  \(v.subtitle)\n"
            text += "\(t("Current mileage")): \(Fmt.distance(km: v.odometerKm, s))\n"
            text += "\(t("Total ownership cost")): \(Fmt.money(totalCost(vehicleId: v.id), s))\n"
            text += "\(t("This month")): \(Fmt.money(monthCost(vehicleId: v.id), s))\n"
            if let avg = Calc.averageLitresPer100Km(data.fuels.filter { $0.vehicleId == v.id }) {
                text += "\(t("Fuel economy")): \(Fmt.economy(litresPer100Km: avg, s))\n"
            }
            text += "\n\(t("Service history"))\n"
            for m in data.maintenances.filter({ $0.vehicleId == v.id })
                .sorted(by: { $0.date > $1.date }) {
                text += "• \(Fmt.date(m.date, s)) — \(m.title) (\(t(m.category))) — \(Fmt.money(m.cost, s))\n"
            }
            text += "\n"
        }
        text += "© SQUiDSAiF"
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("grand-garage-report.pdf")
        do {
            try renderer.writePDF(to: url) { ctx in
                ctx.beginPage()
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 12),
                    .foregroundColor: UIColor.black,
                ]
                (text as NSString).draw(in: page.insetBy(dx: 40, dy: 40), withAttributes: attrs)
            }
            return url
        } catch { return nil }
    }

    // MARK: Account & sync (backend in ../backend; not deployed yet)
    var isSignedIn: Bool { !Keychain.get(account: "session-token").isEmpty }
    var cloudConfigured: Bool { !settings.cloudBaseURL.isEmpty }

    private func api(_ path: String, method: String, body: [String: Any]?) async -> [String: Any]? {
        guard cloudConfigured, let url = URL(string: settings.cloudBaseURL + path) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        let token = Keychain.get(account: "session-token")
        if !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "authorization") }
        if let body { req.httpBody = try? JSONSerialization.data(withJSONObject: body) }
        guard let (raw, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any]
        else { return nil }
        return obj
    }

    func emailAuth(email: String, password: String, register: Bool) async {
        guard cloudConfigured else { authMessage = t("Cloud sync is not configured yet. The app works fully offline."); return }
        let path = register ? "/auth/email/register" : "/auth/email/login"
        guard let res = await api(path, method: "POST",
                                  body: ["email": email, "password": password]),
              let token = res["token"] as? String else {
            authMessage = t("Sync failed. Your local data is safe."); return
        }
        Keychain.set(token, account: "session-token")
        data.settings.accountEmail = email
        authMessage = ""
        save()
        objectWillChange.send()
    }

    func appleAuth(identityToken: String) async {
        guard cloudConfigured else { authMessage = t("Cloud sync is not configured yet. The app works fully offline."); return }
        guard let res = await api("/auth/apple", method: "POST",
                                  body: ["identityToken": identityToken]),
              let token = res["token"] as? String else {
            authMessage = t("Sync failed. Your local data is safe."); return
        }
        Keychain.set(token, account: "session-token")
        if let email = res["email"] as? String { data.settings.accountEmail = email }
        authMessage = ""
        save()
        objectWillChange.send()
    }

    func signOut() {
        Keychain.set("", account: "session-token")
        data.settings.accountEmail = ""
        save()
        objectWillChange.send()
    }

    /// Last-write-wins blob sync. VINs and photo files never leave the device.
    func syncNow() async {
        guard cloudConfigured, isSignedIn else {
            syncStatus = t("Cloud sync is not configured yet. The app works fully offline.")
            return
        }
        guard let raw = try? JSONEncoder().encode(data),
              let blob = String(data: raw, encoding: .utf8),
              let res = await api("/sync", method: "POST",
                  body: ["blob": blob,
                         "updatedAt": Int(data.updatedAt.timeIntervalSince1970 * 1000)])
        else { syncStatus = t("Sync failed. Your local data is safe."); return }
        if let serverBlob = res["blob"] as? String,
           let serverData = serverBlob.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(AppData.self, from: serverData),
           decoded.updatedAt > data.updatedAt {
            data = decoded
            save()
        }
        syncStatus = t("Synced")
    }

    func reportEntitlement(productId: String, transactionId: String) async {
        guard cloudConfigured, isSignedIn else { return }
        _ = await api("/entitlements", method: "POST",
                      body: ["productId": productId, "transactionId": transactionId])
    }
}

extension UIImage {
    func resized(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return self }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}
