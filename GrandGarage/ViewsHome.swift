import SwiftUI
import PhotosUI

struct ActivityItem: Identifiable {
    enum Kind { case fuel, charge, service, expense, income }
    var id: String
    var kind: Kind
    var date: Date
    var title: String
    var subtitle: String
    var amount: Double
    var icon: String
    var vehicleId: String = ""
}

extension Store {
    func activityItems(vehicleId: String?) -> [ActivityItem] {
        let s = settings
        func match(_ id: String) -> Bool { vehicleId == nil || vehicleId == id }
        var items: [ActivityItem] = []
        for f in data.fuels where match(f.vehicleId) {
            items.append(ActivityItem(id: f.id, kind: .fuel, date: f.date,
                title: t("Fuel"), subtitle: "\(Fmt.volume(litres: f.quantityLitres, s)) · \(Fmt.distance(km: f.odometerKm, s))",
                amount: -f.totalCost, icon: "fuelpump", vehicleId: f.vehicleId))
        }
        for c in data.charges where match(c.vehicleId) {
            items.append(ActivityItem(id: c.id, kind: .charge, date: c.date,
                title: t("Charge"), subtitle: "\(Fmt.number(c.kWh, digits: 1, lang: s.language)) kWh · \(Fmt.distance(km: c.odometerKm, s))",
                amount: -c.cost, icon: "bolt", vehicleId: c.vehicleId))
        }
        for m in data.maintenances where match(m.vehicleId) {
            items.append(ActivityItem(id: m.id, kind: .service, date: m.date,
                title: m.title.isEmpty ? t(m.category) : m.title,
                subtitle: "\(t(m.category)) · \(Fmt.distance(km: m.odometerKm, s))",
                amount: -m.cost, icon: "wrench.and.screwdriver", vehicleId: m.vehicleId))
        }
        for e in data.expenses where match(e.vehicleId) {
            items.append(ActivityItem(id: e.id, kind: .expense, date: e.date,
                title: e.title.isEmpty ? t(e.category) : e.title,
                subtitle: t(e.category), amount: -e.amount, icon: "wallet", vehicleId: e.vehicleId))
        }
        for i in data.incomes where match(i.vehicleId) {
            items.append(ActivityItem(id: i.id, kind: .income, date: i.date,
                title: i.title.isEmpty ? t(i.source) : i.title,
                subtitle: t(i.source), amount: i.amount, icon: "banknote", vehicleId: i.vehicleId))
        }
        return items.sorted { $0.date > $1.date }
    }

    /// Last 6 months of spending (fuel+charge+service+expenses),
    /// optionally for one vehicle. Real records only.
    func monthlySpending(vehicleId: String?) -> [(label: String, value: Double)] {
        let cal = Calendar.current
        func match(_ id: String) -> Bool { vehicleId == nil || vehicleId == id }
        return (0..<6).reversed().map { offset in
            let date = cal.date(byAdding: .month, value: -offset, to: Date()) ?? Date()
            func inMonth(_ d: Date) -> Bool {
                cal.isDate(d, equalTo: date, toGranularity: .month)
            }
            let value = data.fuels.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.totalCost }
                + data.charges.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.cost }
                + data.maintenances.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.cost }
                + data.expenses.filter { match($0.vehicleId) && inMonth($0.date) }.reduce(0) { $0 + $1.amount }
            let f = DateFormatter()
            f.locale = Fmt.locale(settings.language)
            f.calendar = Calendar(identifier: .gregorian)
            f.dateFormat = "MMM"
            return (f.string(from: date), value)
        }
    }

    /// Nearest upcoming service reminder for a vehicle, with the real
    /// fraction of its interval already consumed. Interval start comes
    /// from the last matching service record or the reminder's repeat
    /// distance; if neither is known the fraction is 0, never guessed.
    func serviceCountdown(vehicle: Vehicle)
        -> (reminder: Reminder, fraction: Double, overdue: Bool)? {
        let upcoming = data.reminders.filter {
            !$0.completed && ($0.vehicleId == nil || $0.vehicleId == vehicle.id)
        }
        guard let r = upcoming.min(by: { a, b in
            let ka = a.dueOdometerKm.map { $0 - vehicle.odometerKm } ?? .greatestFiniteMagnitude
            let kb = b.dueOdometerKm.map { $0 - vehicle.odometerKm } ?? .greatestFiniteMagnitude
            if ka != kb { return ka < kb }
            return (a.dueDate ?? .distantFuture) < (b.dueDate ?? .distantFuture)
        }) else { return nil }
        var fraction = 0.0
        var overdue = false
        if let dueKm = r.dueOdometerKm {
            overdue = vehicle.odometerKm >= dueKm
            let lastService = data.maintenances
                .filter { $0.vehicleId == vehicle.id && $0.category == r.category
                          && $0.odometerKm < dueKm }
                .map(\.odometerKm).max()
            let start = lastService ?? (r.repeatKm > 0 ? dueKm - r.repeatKm : nil)
            if let start, dueKm > start {
                fraction = (vehicle.odometerKm - start) / (dueKm - start)
            } else if overdue { fraction = 1 }
        } else if let due = r.snoozedUntil ?? r.dueDate {
            overdue = due < Date()
            let total = due.timeIntervalSince(r.createdAt)
            if total > 0 {
                fraction = Date().timeIntervalSince(r.createdAt) / total
            } else if overdue { fraction = 1 }
        }
        return (r, min(max(fraction, 0), 1), overdue)
    }

    func deleteActivity(_ item: ActivityItem) {
        switch item.kind {
        case .fuel:
            if let f = data.fuels.first(where: { $0.id == item.id }) { deleteFile(f.receiptFile) }
            data.fuels.removeAll { $0.id == item.id }
        case .charge:
            if let c = data.charges.first(where: { $0.id == item.id }) { deleteFile(c.receiptFile) }
            data.charges.removeAll { $0.id == item.id }
        case .service:
            if let m = data.maintenances.first(where: { $0.id == item.id }) { deleteFile(m.receiptFile) }
            data.maintenances.removeAll { $0.id == item.id }
        case .expense:
            if let e = data.expenses.first(where: { $0.id == item.id }) { deleteFile(e.receiptFile) }
            data.expenses.removeAll { $0.id == item.id }
        case .income:
            data.incomes.removeAll { $0.id == item.id }
        }
        save()
    }
}

struct ActivityRow: View {
    @EnvironmentObject var store: Store
    let item: ActivityItem
    var body: some View {
        HStack(spacing: 14) {
            IconTile(name: item.icon, size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink).lineLimit(1)
                Text("\(Fmt.date(item.date, store.settings)) · \(item.subtitle)")
                    .font(Theme.small).foregroundStyle(Theme.secondary).lineLimit(1)
            }
            Spacer(minLength: Theme.Space.s)
            Text(Fmt.money(abs(item.amount), store.settings))
                .font(Theme.tabular(14, weight: .heavy))
                .foregroundStyle(item.amount >= 0 ? Theme.green : Theme.ink)
                .monospacedDigit().multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.55)
                .padding(.horizontal, 8)
                .frame(minWidth: 96, minHeight: 38)
                .background(Theme.surfaceMuted, in: Capsule())
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Hairline() }
        .contentShape(Rectangle())
    }
}

// MARK: - Home

/// Motive Home (ready-made kit by So6 Design, CC BY 4.0):
/// stock/user car photo hero card, pill status tags, mileage
/// spec card, four quick-action cards, dark next-service card,
/// recent activity rows. Dark charcoal; light pair via Theme.
struct HomeView: View {
    @EnvironmentObject var store: Store
    @Binding var showAddMenu: Bool
    @State private var addKind: AddKind? = nil
    @State private var showReminders = false

    private var arabic: Bool { store.data.settings.language == "ar" }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    if let vehicle = store.selectedVehicle {
                        topBar(vehicle)
                        heroCard(vehicle)
                        summaryCard(vehicle)
                        actionDock
                        nextServiceRow(vehicle)
                        expiryCard(vehicle)
                        recentSection(vehicle)
                    } else {
                        topBar(nil)
                        EmptyState(icon: "car", title: store.t("No vehicles yet"),
                            message: store.t("Add your first vehicle to start tracking fuel, service and costs."))
                        PrimaryButton(title: store.t("Add vehicle")) {
                            addKind = .vehicle
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 110)
                .contentColumn()
            }
            .screenBackground()
            .navigationBarHidden(true)
            .sheet(item: $addKind) { AddSheet(kind: $0) }
            .sheet(isPresented: $showReminders) { RemindersListView() }
        }
    }

    private func topBar(_ vehicle: Vehicle?) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Wordmark(size: 27)
                if let vehicle {
                    Text(vehicle.subtitle.isEmpty ? vehicle.displayName
                         : "\(vehicle.displayName) · \(vehicle.subtitle)")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1).minimumScaleFactor(0.75)
                }
            }
            Spacer()
            if store.data.vehicles.count > 1 {
                Menu {
                    ForEach(store.data.vehicles) { v in
                        Button(v.displayName) {
                            store.data.selectedVehicleId = v.id; store.save()
                        }
                    }
                } label: {
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .background(Theme.surface, in: Circle())
                }
                .accessibilityLabel(store.t("Switch vehicle"))
            }
            Button { showReminders = true } label: {
                ReadyIcon(systemName: "bell", size: 24)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .overlay(alignment: .topTrailing) {
                        if store.data.reminders.contains(where: {
                            !$0.completed && ["Overdue", "Due soon"].contains(store.reminderState($0))
                        }) {
                            Circle().fill(Theme.amber)
                                .frame(width: 10, height: 10)
                                .overlay(Circle().strokeBorder(Theme.bg, lineWidth: 2))
                                .offset(x: -4, y: 4)
                        }
                    }
            }
            .accessibilityLabel(store.t("Reminders"))
            Button { showAddMenu = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: 44, height: 44)
                    .background(Theme.primary, in: Circle())
            }
            .accessibilityLabel(store.t("Add"))
        }
        .padding(.top, Theme.Space.s)
    }


    /// v4 integrated hero: photo + status pills + vehicle name +
    /// mileage in one card (scrim keeps overlay text readable).
    /// User photo overrides stock; preview name matches photo.
    private func heroCard(_ vehicle: Vehicle) -> some View {
        let countdown = store.serviceCountdown(vehicle: vehicle)
        let overdue = countdown?.overdue ?? false
        return ZStack(alignment: .bottomLeading) {
            VehiclePoster(photo: store.image(named: vehicle.photoFile),
                          vehicle: vehicle, height: 300,
                          radius: Theme.Radius.large)
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .fill(Theme.scrim).frame(height: 300)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusPill(text: store.t(overdue ? "Overdue" : "All good"),
                               selected: !overdue,
                               dot: overdue ? Theme.red : Theme.green)
                    StatusPill(text: store.t("No ads"))
                    Spacer()
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    Text(vehicle.displayName)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white).lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if !vehicle.subtitle.isEmpty {
                        Text(vehicle.subtitle)
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                    }
                    Text(Fmt.distance(km: vehicle.odometerKm, store.settings))
                        .font(Theme.tabular(44, weight: .heavy))
                        .foregroundStyle(.white).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.55)
                }
            }
            .padding(20).frame(height: 300)
        }
    }

    /// Motive pill status tags (kept for reuse).
    private func statusPills(_ vehicle: Vehicle) -> some View {
        let countdown = store.serviceCountdown(vehicle: vehicle)
        let overdue = countdown?.overdue ?? false
        let soon = !overdue && (countdown?.fraction ?? 0) > 0.7
        return HStack(spacing: 10) {
            StatusPill(text: store.t(overdue ? "Overdue" : "All good"),
                       selected: !overdue,
                       dot: overdue ? Theme.red : Theme.green)
            StatusPill(text: store.t(countdown == nil
                                     ? "No service scheduled" : "Service soon"),
                       dot: overdue ? Theme.red : soon ? Theme.amber : nil)
            StatusPill(text: store.t("No ads"))
        }
    }

    /// Motive spec card: current mileage huge, then this month /
    /// economy / total cost in one stat row.
    /// v4 summary: this-month hero number + comparison pill,
    /// then economy / cost per km / cost per day. Fewer boxes.
    private func summaryCard(_ vehicle: Vehicle) -> some View {
        let fuels = store.data.fuels.filter { $0.vehicleId == vehicle.id }
        let charges = store.data.charges.filter { $0.vehicleId == vehicle.id }
        let month = store.monthCost(vehicleId: vehicle.id)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.t("This month"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                    Text(Fmt.money(month, store.settings))
                        .font(Theme.tabular(40, weight: .heavy))
                        .foregroundStyle(Theme.ink).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.55)
                }
                Spacer(minLength: 8)
                let last = store.monthCost(vehicleId: vehicle.id, monthsAgo: 1)
                if last > 0 {
                    StatusPill(text: Fmt.money(abs(month - last), store.settings)
                               + " " + store.t(month <= last ? "less" : "more"),
                               dot: month <= last ? Theme.green : Theme.amber)
                }
            }
            HStack(spacing: 8) {
                CentredStatBox(label: store.t("Economy"),
                    value: economyText(fuels: fuels, charges: charges, vehicle: vehicle))
                CentredStatBox(label: store.t(store.settings.distanceUnit == "mi"
                                              ? "Cost per mile" : "Cost per km"),
                    value: costPerDistanceText(vehicle))
                CentredStatBox(label: store.t("Cost per day"),
                    value: store.costPerDay(vehicle: vehicle).map {
                        Fmt.money($0, store.settings)
                    } ?? store.t("More data needed"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 20, radius: Theme.Radius.large)
    }

    private func costPerDistanceText(_ vehicle: Vehicle) -> String {
        guard let perKm = store.costPerKm(vehicleId: vehicle.id) else {
            return store.t("More data needed")
        }
        let value = store.settings.distanceUnit == "mi" ? perKm / 0.621371 : perKm
        return Fmt.money(value, store.settings)
    }

    /// Motive white CTA card: next service with an honest
    /// progress bar and remaining distance, one tap to reminders.
    private func nextServiceRow(_ vehicle: Vehicle) -> some View {
        let countdown = store.serviceCountdown(vehicle: vehicle)
        return Button { showReminders = true } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    ReadyIcon(systemName: "wrench.and.screwdriver", size: 28)
                        .foregroundStyle(Theme.ink)
                        .frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 3) {
                        if let countdown {
                            let r = countdown.reminder
                            Text("\(store.t("Next service")) — \(r.title.isEmpty ? store.t(r.category) : r.title)")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(Theme.ink).lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(reminderDetail(r))
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.secondary)
                                .lineLimit(1).minimumScaleFactor(0.75)
                        } else {
                            Text(store.t("No service scheduled"))
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(Theme.ink).lineLimit(1)
                                .minimumScaleFactor(0.75)
                            Text(store.t("Set a service reminder to see your countdown here."))
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.secondary).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 8)
                    if let countdown {
                        Text(serviceRemainingText(countdown, vehicle: vehicle))
                            .font(Theme.tabular(13, weight: .bold))
                            .foregroundStyle(countdown.overdue ? Theme.red : Theme.ink)
                            .monospacedDigit().multilineTextAlignment(.center)
                            .lineLimit(1).minimumScaleFactor(0.55)
                            .padding(.horizontal, 10)
                            .frame(minWidth: 96, minHeight: 40)
                            .background(Theme.surfaceMuted, in: Capsule())
                    }
                }
                if let countdown, countdown.fraction > 0 || countdown.overdue {
                    ProgressTrack(fraction: countdown.fraction, height: 8,
                                  overdue: countdown.overdue,
                                  color: countdown.fraction > 0.7
                                      ? Theme.brand : Theme.green)
                        .accessibilityLabel(serviceRemainingText(countdown, vehicle: vehicle))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private func serviceRemainingText(
        _ countdown: (reminder: Reminder, fraction: Double, overdue: Bool),
        vehicle: Vehicle) -> String {
        let r = countdown.reminder
        if let dueKm = r.dueOdometerKm {
            let remaining = dueKm - vehicle.odometerKm
            let distance = Fmt.distance(km: abs(remaining), store.settings)
            return remaining >= 0
                ? String(format: store.t("in %@"), distance)
                : String(format: store.t("Overdue by %@"), distance)
        }
        if let due = r.snoozedUntil ?? r.dueDate {
            let days = Calendar.current.dateComponents(
                [.day], from: Calendar.current.startOfDay(for: Date()),
                to: Calendar.current.startOfDay(for: due)).day ?? 0
            if days == 0 { return store.t("Expires today") }
            let count = Fmt.number(Double(abs(days)), digits: 0,
                                   lang: store.settings.language)
            return days > 0
                ? String(format: store.t("Expires in %@ days"), count)
                : String(format: store.t("Expired %@ days ago"), count)
        }
        return store.t("Upcoming")
    }

    /// Document expiry countdown: nearest insurance /
    /// registration / inspection date, amber near, red overdue.
    /// Free for everyone.
    private func expiryCard(_ vehicle: Vehicle) -> some View {
        let expiry = store.nearestExpiry(vehicle: vehicle)
        let color: Color = expiry == nil ? Theme.secondary
            : expiry!.days < 0 ? Theme.red
            : expiry!.days <= 30 ? Theme.amber : Theme.green
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                IconTile(name: "calendar", size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.t("Documents expiring"))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.ink).lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if let expiry {
                        Text("\(store.t(expiry.titleKey)) · \(Fmt.date(expiry.date, store.settings))")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    } else {
                        Text(store.t("Add insurance, registration and inspection dates to see expiry countdowns here."))
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 8)
                if let expiry {
                    Text(expiry.days == 0 ? store.t("Expires today")
                         : expiry.days > 0
                            ? String(format: store.t("Expires in %@ days"),
                                     Fmt.number(Double(expiry.days), digits: 0,
                                                lang: store.settings.language))
                            : String(format: store.t("Expired %@ days ago"),
                                     Fmt.number(Double(-expiry.days), digits: 0,
                                                lang: store.settings.language)))
                        .font(Theme.tabular(13, weight: .bold))
                        .foregroundStyle(color)
                        .monospacedDigit().multilineTextAlignment(.center)
                        .lineLimit(1).minimumScaleFactor(0.55)
                        .padding(.horizontal, 10)
                        .frame(minWidth: 104, minHeight: 40)
                        .background(Theme.surfaceMuted, in: Capsule())
                }
            }
            if let expiry {
                ProgressTrack(fraction: min(max(1 - Double(expiry.days) / 365, 0), 1),
                              height: 8, overdue: expiry.days < 0, color: color)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 18, radius: Theme.Radius.large)
    }

    /// Motive quick actions: four surface cards, Phosphor icon
    /// over a centred short label.
    private var actionDock: some View {
        HStack(spacing: 8) {
            dockItem("fuelpump", store.t("Fuel")) { addKind = .fuel }
            dockItem("doc.viewfinder", store.t("Scan")) { addKind = .fuel }
            dockItem("wrench.and.screwdriver", store.t("Service")) { addKind = .service }
            dockItem("wallet", store.t("Expense")) { addKind = .expense }
            dockItem("calendar", store.t("Reminder")) { addKind = .reminder }
        }
    }

    private func dockItem(_ icon: String, _ title: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .center, spacing: 9) {
                ReadyIcon(systemName: icon, size: 29)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 34, height: 34)
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(1).minimumScaleFactor(0.55)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity, minHeight: 19)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 108)
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(title)
    }

    private func reminderDetail(_ r: Reminder) -> String {
        var parts: [String] = [store.t(r.category)]
        if let due = r.snoozedUntil ?? r.dueDate {
            parts.append(Fmt.date(due, store.settings))
        }
        if let km = r.dueOdometerKm {
            parts.append(Fmt.distance(km: km, store.settings))
        }
        return parts.joined(separator: " · ")
    }

    private func economyText(fuels: [FuelRecord], charges: [ChargeRecord],
                             vehicle: Vehicle) -> String {
        if let avg = Calc.averageLitresPer100Km(fuels) {
            return Fmt.economy(litresPer100Km: avg, store.settings)
        }
        if let kwh = Calc.averageKWhPer100Km(charges) {
            return "\(Fmt.number(kwh, digits: 1, lang: store.settings.language)) \(store.t("kWh/100 km"))"
        }
        return store.t("More data needed")
    }

    private func recentSection(_ vehicle: Vehicle) -> some View {
        let items = Array(store.activityItems(vehicleId: vehicle.id).prefix(5))
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(text: store.t("Recent activity"))
            if items.isEmpty {
                Text(store.t("Fuel, service and expenses you add will appear here."))
                    .font(Theme.small).foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .panel(padding: 16)
            } else {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        ActivityRow(item: item)
                    }
                }
                .panel(padding: 16)
            }
        }
    }
}

struct ReminderRow: View {
    @EnvironmentObject var store: Store
    let reminder: Reminder
    var body: some View {
        let state = store.reminderState(reminder)
        let vehicle = store.data.vehicles.first { $0.id == reminder.vehicleId }
            ?? store.selectedVehicle
        let countdown = vehicle.flatMap { store.serviceCountdown(vehicle: $0) }
        let fraction = (countdown?.reminder.id == reminder.id) ? countdown?.fraction : nil
        return VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.m) {
                IconTile(name: "calendar", size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(reminder.title.isEmpty ? store.t(reminder.category) : reminder.title)
                        .font(Theme.headline(16, arabic: store.data.settings.language == "ar"))
                        .foregroundStyle(Theme.ink).lineLimit(1)
                    Text(detail).font(Theme.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(store.t(state)).font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(state == "Overdue" ? Theme.red
                                     : state == "Completed" ? Theme.green : Theme.accentText)
                if !reminder.completed {
                    Menu {
                        Button(store.t("Complete")) { store.completeReminder(reminder) }
                        Button(store.t("Snooze 1 day")) {
                            if let i = store.data.reminders.firstIndex(where: { $0.id == reminder.id }) {
                                store.data.reminders[i].snoozedUntil =
                                    Calendar.current.date(byAdding: .day, value: 1, to: Date())
                                store.save()
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis").foregroundStyle(Theme.secondary)
                            .frame(width: 36, height: 36)
                    }
                }
            }
            if let fraction, !reminder.completed {
                ProgressTrack(fraction: fraction, overdue: state == "Overdue")
            }
        }
        .padding(.vertical, Theme.Space.s)
        .overlay(alignment: .bottom) { Hairline() }
    }
    private var detail: String {
        var parts: [String] = [store.t(reminder.category)]
        if let due = reminder.snoozedUntil ?? reminder.dueDate {
            parts.append(Fmt.date(due, store.settings))
        }
        if let km = reminder.dueOdometerKm {
            parts.append(Fmt.distance(km: km, store.settings))
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Garage

/// Motive vehicle cards: photo hero, name/mileage, stat strip.
struct GarageView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    @State private var showAdd = false
    @State private var showPaywall = false

    private var arabic: Bool { store.data.settings.language == "ar" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    summary
                    if store.data.vehicles.isEmpty {
                        EmptyState(icon: "car", title: store.t("No vehicles yet"),
                            message: store.t("Add your first vehicle to start tracking fuel, service and costs."))
                    }
                    ForEach(store.data.vehicles) { vehicle in
                        NavigationLink { VehicleDetailView(vehicleId: vehicle.id) } label: {
                            vehicleCard(vehicle)
                        }.buttonStyle(PressStyle())
                    }
                    PrimaryButton(title: store.t("Add vehicle")) {
                        if store.data.vehicles.count >= 1 && !monetization.can(.unlimitedVehicles) {
                            showPaywall = true
                        } else {
                            showAdd = true
                        }
                    }
                    if store.data.vehicles.count >= 1 && !monetization.isPro {
                        Text(store.t("Free plan includes one vehicle."))
                            .font(Theme.small).foregroundStyle(Theme.secondary)
                    }
                }
                .padding(.horizontal, Theme.Space.m)
                .padding(.top, Theme.Space.s)
                .padding(.bottom, 110)
                .contentColumn()
            }
            .screenBackground()
            .navigationTitle(store.t("Garage"))
            .sheet(isPresented: $showAdd) { VehicleFormView(existing: nil) }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }

    private var summary: some View {
        let month = store.data.vehicles.reduce(0) { $0 + store.monthCost(vehicleId: $1.id) }
        let total = store.data.vehicles.reduce(0) { $0 + store.totalCost(vehicleId: $1.id) }
        return HStack(alignment: .center, spacing: 0) {
            summaryStat("\(store.data.vehicles.count)", store.t("Vehicles"))
            Divider().frame(width: 1, height: 36).overlay(Theme.line)
            summaryStat(Fmt.money(month, store.settings), store.t("This month"))
            Divider().frame(width: 1, height: 36).overlay(Theme.line)
            summaryStat(Fmt.money(total, store.settings), store.t("Total ownership cost"))
        }
        .panel(padding: 16)
    }

    private func summaryStat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .center, spacing: 3) {
            Text(value)
                .font(Theme.tabular(19, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .monospacedDigit().multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.45)
                .frame(maxWidth: .infinity, minHeight: 27)
            Text(label).font(Theme.caption).foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 17)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .padding(.horizontal, 6)
    }

    private func vehicleCard(_ vehicle: Vehicle) -> some View {
        let selected = store.selectedVehicle?.id == vehicle.id
        let fuels = store.data.fuels.filter { $0.vehicleId == vehicle.id }
        let charges = store.data.charges.filter { $0.vehicleId == vehicle.id }
        let economy: String = {
            if let avg = Calc.averageLitresPer100Km(fuels) {
                return Fmt.economy(litresPer100Km: avg, store.settings)
            }
            if let kwh = Calc.averageKWhPer100Km(charges) {
                return "\(Fmt.number(kwh, digits: 1, lang: store.settings.language)) \(store.t("kWh/100 km"))"
            }
            return "—"
        }()
        let nextService = store.serviceCountdown(vehicle: vehicle).map {
            $0.reminder.title.isEmpty ? store.t($0.reminder.category) : $0.reminder.title
        } ?? store.t("No service scheduled")
        return VStack(alignment: .leading, spacing: 16) {
            VehiclePoster(photo: store.image(named: vehicle.photoFile),
                          vehicle: vehicle, fallbackAsset: PosterArt.twilight,
                          height: 190,
                          radius: Theme.Radius.medium)
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(vehicle.displayName)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(Fmt.distance(km: vehicle.odometerKm, store.settings))
                        .font(Theme.tabular(15, weight: .medium))
                        .foregroundStyle(Theme.secondary)
                        .monospacedDigit().lineLimit(1)
                }
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.ink)
                }
            }
            Hairline()
            HStack(spacing: 8) {
                CentredStatBox(label: store.t("Fuel economy"), value: economy)
                CentredStatBox(label: store.t("This month"),
                    value: Fmt.money(store.monthCost(vehicleId: vehicle.id), store.settings))
                CentredStatBox(label: store.t("Next service"), value: nextService)
            }
        }
        .padding(18)
        .background(Theme.surface,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .strokeBorder(selected ? Theme.ink : Color.clear, lineWidth: 1.5))
        .contentShape(Rectangle())
    }

}

struct VehicleDetailView: View {
    @EnvironmentObject var store: Store
    let vehicleId: String
    @State private var showEdit = false
    @State private var showAddFuel = false
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            if let vehicle = store.data.vehicles.first(where: { $0.id == vehicleId }) {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    detailHero(vehicle)
                    HStack(spacing: 8) {
                        CentredStatBox(label: store.t("Economy"),
                            value: economyValue(vehicle))
                        CentredStatBox(label: store.t("This month"),
                            value: Fmt.money(store.monthCost(vehicleId: vehicle.id),
                                             store.settings))
                        CentredStatBox(label: store.t("Total cost"),
                            value: Fmt.money(store.totalCost(vehicleId: vehicle.id),
                                             store.settings))
                    }
                    HStack(spacing: 12) {
                        PrimaryButton(title: store.t("Add fuel")) { showAddFuel = true }
                        SecondaryButton(title: store.t("Edit vehicle")) { showEdit = true }
                    }
                    VStack(alignment: .leading, spacing: Theme.Space.l) {
                        stats(vehicle)
                        details(vehicle)
                        reminders(vehicle)
                        documents(vehicle)
                        history(vehicle)
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Text(store.t("Delete")).frame(maxWidth: .infinity).padding(.vertical, 12)
                        }
                    }
                }
                .padding(.horizontal, Theme.Space.m)
                .padding(.top, Theme.Space.m)
                .padding(.bottom, Theme.Space.xl)
                .contentColumn()
            }
        }
        .screenBackground()
        .navigationTitle(store.t("Vehicle"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(store.t("Edit")) { showEdit = true }
            }
        }
        .sheet(isPresented: $showEdit) {
            VehicleFormView(existing: store.data.vehicles.first { $0.id == vehicleId })
        }
        .sheet(isPresented: $showAddFuel) { FuelFormView(existing: nil) }
        .confirmationDialog(store.t("Delete this vehicle and all its records?"),
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(store.t("Delete"), role: .destructive) {
                if let v = store.data.vehicles.first(where: { $0.id == vehicleId }) {
                    store.deleteVehicle(v)
                }
                dismiss()
            }
            Button(store.t("Cancel"), role: .cancel) {}
        }
    }

    /// v5 vehicle hero: photo + status pill + subtitle + mileage
    /// on scrim, same system as Home. User photo overrides stock.
    private func detailHero(_ vehicle: Vehicle) -> some View {
        let countdown = store.serviceCountdown(vehicle: vehicle)
        let overdue = countdown?.overdue ?? false
        return ZStack(alignment: .bottomLeading) {
            VehiclePoster(photo: store.image(named: vehicle.photoFile),
                          vehicle: vehicle, height: 300,
                          radius: Theme.Radius.large)
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .fill(Theme.scrim).frame(height: 300)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    StatusPill(text: store.t(overdue ? "Overdue" : "All good"),
                               selected: !overdue,
                               dot: overdue ? Theme.red : Theme.green)
                        .frame(maxWidth: 220)
                    Spacer()
                }
                Spacer()
                VStack(alignment: .leading, spacing: 2) {
                    if !vehicle.subtitle.isEmpty {
                        Text(vehicle.subtitle)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                    }
                    Text(vehicle.displayName)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(.white).lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text(Fmt.distance(km: vehicle.odometerKm, store.settings))
                        .font(Theme.tabular(42, weight: .heavy))
                        .foregroundStyle(.white).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.55)
                    if !vehicle.plate.isEmpty {
                        Text(vehicle.plate).font(Theme.tabular(14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                    }
                }
            }
            .padding(20).frame(height: 300)
        }
    }

    private func economyValue(_ vehicle: Vehicle) -> String {
        let fuels = store.data.fuels.filter { $0.vehicleId == vehicle.id }
        let charges = store.data.charges.filter { $0.vehicleId == vehicle.id }
        if let avg = Calc.averageLitresPer100Km(fuels) {
            return Fmt.economy(litresPer100Km: avg, store.settings)
        }
        if let kwh = Calc.averageKWhPer100Km(charges) {
            return "\(Fmt.number(kwh, digits: 1, lang: store.settings.language)) \(store.t("kWh/100 km"))"
        }
        return store.t("More data needed")
    }

    private func stats(_ vehicle: Vehicle) -> some View {
        let fuels = store.data.fuels.filter { $0.vehicleId == vehicle.id }
        let charges = store.data.charges.filter { $0.vehicleId == vehicle.id }
        let dist = store.recordedDistanceKm(vehicleId: vehicle.id)
        let total = store.totalCost(vehicleId: vehicle.id)
        let economy: String = {
            if let avg = Calc.averageLitresPer100Km(fuels) {
                return Fmt.economy(litresPer100Km: avg, store.settings)
            }
            if let kwh = Calc.averageKWhPer100Km(charges) {
                return "\(Fmt.number(kwh, digits: 1, lang: store.settings.language)) \(store.t("kWh/100 km"))"
            }
            return store.t("More data needed")
        }()
        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                StatCard(icon: "gauge.with.dots.needle.67percent",
                         label: store.t("Current mileage"),
                         value: Fmt.distance(km: vehicle.odometerKm, store.settings))
                StatCard(icon: "calendar", label: store.t("This month"),
                         value: Fmt.money(store.monthCost(vehicleId: vehicle.id), store.settings))
            }
            HStack(spacing: 12) {
                StatCard(icon: "wrench.and.screwdriver", label: store.t("Total ownership cost"),
                         value: Fmt.money(total, store.settings))
                StatCard(icon: "fuelpump", label: store.t("Fuel economy"), value: economy,
                         sub: dist > 0
                            ? "\(Fmt.money(store.settings.distanceUnit == "mi" ? total / (dist * 0.621371) : total / dist, store.settings)) / \(store.t(store.settings.distanceUnit == "mi" ? "mi" : "km"))"
                            : nil)
            }
        }
    }

    private func details(_ vehicle: Vehicle) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: store.t("Vehicle")).padding(.bottom, 8)
            detailRow(store.t("Type"), store.t(vehicle.kind.labelKey))
            detailRow(store.t("Fuel type"), store.t(vehicle.fuelType))
            if !vehicle.engine.isEmpty { detailRow(store.t("Engine"), vehicle.engine) }
            if !vehicle.transmission.isEmpty { detailRow(store.t("Transmission"), vehicle.transmission) }
            if !vehicle.registration.isEmpty { detailRow(store.t("Registration"), vehicle.registration) }
            let vin = store.vin(for: vehicle.id)
            if !vin.isEmpty { detailRow(store.t("VIN"), vin) }
            if !vehicle.insuranceProvider.isEmpty {
                detailRow(store.t("Insurance provider"), vehicle.insuranceProvider)
            }
            if let d = vehicle.insuranceExpiry {
                detailRow(store.t("Insurance expiry"), Fmt.date(d, store.settings))
            }
            if let d = vehicle.registrationExpiry {
                detailRow(store.t("Registration expiry"), Fmt.date(d, store.settings))
            }
            if let d = vehicle.inspectionExpiry {
                detailRow(store.t("Inspection expiry"), Fmt.date(d, store.settings))
            }
            if let price = vehicle.purchasePrice {
                detailRow(store.t("Purchase price"), Fmt.money(price, store.settings))
            }
            if let value = vehicle.estimatedValue {
                detailRow(store.t("Estimated value"), Fmt.money(value, store.settings))
            }
            detailRow(store.t("Ownership"), store.t(vehicle.ownership))
            if !vehicle.notes.isEmpty { detailRow(store.t("Notes"), vehicle.notes) }
        }
        .panel(padding: Theme.Space.m)
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Text(label).font(.subheadline).foregroundStyle(Theme.secondary)
                Spacer(minLength: 16)
                Text(value).font(.subheadline).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.trailing).monospacedDigit()
            }.frame(minHeight: 42)
            Hairline()
        }
    }

    private func reminders(_ vehicle: Vehicle) -> some View {
        let list = store.data.reminders
            .filter { $0.vehicleId == vehicle.id && !$0.completed }
        return Group {
            if !list.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(text: store.t("Reminders")).padding(.bottom, 6)
                    ForEach(list) { r in
                        ReminderRow(reminder: r)
                    }
                }
            }
        }
    }

    private func documents(_ vehicle: Vehicle) -> some View {
        DocumentsSection(vehicleId: vehicle.id)
    }

    private func history(_ vehicle: Vehicle) -> some View {
        let items = Array(store.activityItems(vehicleId: vehicle.id).prefix(10))
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: store.t("Service history"))
            if items.isEmpty {
                Text(store.t("No activity yet")).font(.subheadline)
                    .foregroundStyle(Theme.secondary).padding(.vertical, 8)
            } else {
                ForEach(items) { item in
                    ActivityRow(item: item)
                }
            }
        }
    }
}

struct DocumentsSection: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var monetization: Monetization
    let vehicleId: String?
    @State private var showAdd = false
    @State private var showPaywall = false
    @State private var viewing: DocumentRecord? = nil

    var body: some View {
        let docs = store.data.documents.filter { vehicleId == nil || $0.vehicleId == vehicleId }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: store.t("Documents & receipts"))
                Button {
                    if monetization.can(.advancedReports) || docs.count < 3 {
                        showAdd = true
                    } else { showPaywall = true }
                } label: {
                    Image(systemName: "plus").foregroundStyle(Theme.accentText)
                        .frame(width: 36, height: 36)
                }
            }
            if docs.isEmpty {
                EmptyState(icon: "shield.check", title: store.t("No documents yet"),
                    message: store.t("Store insurance, registration and receipts with each vehicle."))
            }
            ForEach(docs) { doc in
                Button { viewing = doc } label: {
                    HStack(spacing: Theme.Space.m) {
                        IconTile(name: "shield.check", size: 46)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(doc.title.isEmpty ? store.t(doc.kind) : doc.title)
                                .font(Theme.headline(16, arabic: store.data.settings.language == "ar"))
                                .foregroundStyle(Theme.ink).lineLimit(1)
                            Text(doc.expiryDate.map {
                                "\(store.t("Expiry")): \(Fmt.date($0, store.settings))"
                            } ?? Fmt.date(doc.date, store.settings))
                                .font(.footnote).foregroundStyle(Theme.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surface,
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Theme.line, lineWidth: 1))
                    .contentShape(Rectangle())
                }.buttonStyle(PressStyle())
            }
        }
        .sheet(isPresented: $showAdd) { DocumentFormView(vehicleId: vehicleId) }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .sheet(item: $viewing) { doc in
            VStack(spacing: 16) {
                Text(doc.title.isEmpty ? store.t(doc.kind) : doc.title)
                    .font(.headline).foregroundStyle(Theme.ink)
                if let image = store.image(named: doc.fileName) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                }
                Button(role: .destructive) {
                    store.deleteFile(doc.fileName)
                    store.data.documents.removeAll { $0.id == doc.id }
                    store.save()
                    viewing = nil
                } label: { Text(store.t("Delete")) }
                Spacer()
            }.padding(22).background(AppBackground())
        }
    }
}

// MARK: - Activity

struct ActivityView: View {
    @EnvironmentObject var store: Store
    @State private var filter: ActivityItem.Kind? = nil
    @State private var editing: ActivityItem? = nil

    var body: some View {
        NavigationStack {
            Group {
                let items = store.activityItems(vehicleId: nil)
                    .filter { filter == nil || $0.kind == filter }
                if items.isEmpty {
                    ScrollView {
                        EmptyState(icon: "list.bullet", title: store.t("No activity yet"),
                            message: store.t("Fuel, service and expenses you add will appear here."))
                            .padding(.top, Theme.Space.xl)
                            .padding(.horizontal, 20)
                            .contentColumn()
                    }
                } else {
                    List {
                        ForEach(items) { item in
                            Button { editing = item } label: { ActivityRow(item: item) }
                                .buttonStyle(.plain)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                        }
                        .onDelete { offsets in
                            for i in offsets { store.deleteActivity(items[i]) }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .screenBackground()
            .navigationTitle(store.t("Activity"))
            .safeAreaInset(edge: .top) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(text: store.t("All"), selected: filter == nil) { filter = nil }
                        Chip(text: store.t("Fuel"), selected: filter == .fuel) { filter = .fuel }
                        Chip(text: store.t("Charges"), selected: filter == .charge) { filter = .charge }
                        Chip(text: store.t("Service"), selected: filter == .service) { filter = .service }
                        Chip(text: store.t("Expenses"), selected: filter == .expense) { filter = .expense }
                        if store.data.settings.incomeEnabled {
                            Chip(text: store.t("Income"), selected: filter == .income) { filter = .income }
                        }
                    }.padding(.horizontal, 16).padding(.vertical, 8)
                }.background(Theme.bg)
            }
            .sheet(item: $editing) { item in
                editSheet(item)
            }
        }
    }

    @ViewBuilder
    private func editSheet(_ item: ActivityItem) -> some View {
        switch item.kind {
        case .fuel: FuelFormView(existing: store.data.fuels.first { $0.id == item.id })
        case .charge: ChargeFormView(existing: store.data.charges.first { $0.id == item.id })
        case .service: MaintenanceFormView(existing: store.data.maintenances.first { $0.id == item.id })
        case .expense: ExpenseFormView(existing: store.data.expenses.first { $0.id == item.id })
        case .income: IncomeFormView(existing: store.data.incomes.first { $0.id == item.id })
        }
    }
}
