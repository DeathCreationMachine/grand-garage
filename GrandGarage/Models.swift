import Foundation

// Canonical storage: distance in kilometres, fuel volume in litres,
// money in the user's chosen currency (no silent conversion).
// Display converts km<->miles and litres<->gallons only.

enum VehicleKind: String, Codable, CaseIterable, Identifiable {
    case car, motorcycle, electric, hybrid, truck, other
    var id: String { rawValue }
    var labelKey: String {
        switch self {
        case .car: return "Car"; case .motorcycle: return "Motorcycle"
        case .electric: return "Electric"; case .hybrid: return "Hybrid"
        case .truck: return "Truck"; case .other: return "Other"
        }
    }
    var icon: String {
        switch self {
        case .car, .hybrid: return "car"
        case .motorcycle: return "motorcycle"
        case .electric: return "bolt.car"
        case .truck: return "truck.box"
        case .other: return "car.side"
        }
    }
}

struct Vehicle: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var name = ""
    var kind: VehicleKind = .car
    var make = ""; var model = ""; var year: Int? = nil; var trim = ""
    var plate = ""; var registration = ""
    // VIN is never stored here — it lives in the Keychain (see Store).
    var fuelType = "Petrol 91"
    var engine = ""; var transmission = ""
    var odometerKm: Double = 0
    var purchaseDate: Date? = nil
    var purchasePrice: Double? = nil
    var estimatedValue: Double? = nil
    var insuranceProvider = ""
    var insuranceExpiry: Date? = nil
    var registrationExpiry: Date? = nil
    var inspectionExpiry: Date? = nil
    var notes = ""
    var ownership = "Owned"
    var photoFile: String? = nil
    var createdAt = Date()
    var updatedAt = Date()
    var displayName: String {
        if !name.isEmpty { return name }
        let base = [make, model].filter { !$0.isEmpty }.joined(separator: " ")
        return base.isEmpty ? "Vehicle" : base
    }
    var subtitle: String {
        [year.map(String.init), make, model, trim].compactMap { $0 }
            .filter { !$0.isEmpty }.joined(separator: " ")
    }
}

struct FuelRecord: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var vehicleId = ""
    var date = Date()
    var odometerKm: Double = 0
    var fuelType = "Petrol 91"
    var quantityLitres: Double = 0
    var pricePerLitre: Double = 0
    var totalCost: Double = 0
    var station = ""
    var isFull = true
    var notes = ""
    var receiptFile: String? = nil
    var createdAt = Date()
}

struct ChargeRecord: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var vehicleId = ""
    var date = Date()
    var odometerKm: Double = 0
    var startPercent: Double = 20
    var endPercent: Double = 80
    var kWh: Double = 0
    var cost: Double = 0
    var location = ""
    var chargerType = "AC"
    var durationMinutes: Int = 0
    var notes = ""
    var receiptFile: String? = nil
    var createdAt = Date()
    var costPerKWh: Double? { kWh > 0 ? cost / kWh : nil }
}

struct MaintenanceRecord: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var vehicleId = ""
    var title = ""
    var category = "Oil change"
    var date = Date()
    var odometerKm: Double = 0
    var cost: Double = 0
    var provider = ""
    var descriptionText = ""
    var parts = ""
    var nextDate: Date? = nil
    var nextOdometerKm: Double? = nil
    var notes = ""
    var receiptFile: String? = nil
    var createdAt = Date()
}

struct ExpenseRecord: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var vehicleId = ""
    var title = ""
    var category = "Other"
    var date = Date()
    var amount: Double = 0
    var odometerKm: Double? = nil
    var recurring = "None" // None / Monthly / Yearly
    var notes = ""
    var receiptFile: String? = nil
    var createdAt = Date()
}

struct IncomeRecord: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var vehicleId = ""
    var title = ""
    var source = "Ride-hailing"
    var date = Date()
    var amount: Double = 0
    var odometerKm: Double? = nil
    var notes = ""
    var createdAt = Date()
}

struct Reminder: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var vehicleId: String? = nil
    var title = ""
    var category = "Service"
    var dueDate: Date? = nil
    var dueOdometerKm: Double? = nil
    var repeatMonths: Int = 0
    var repeatKm: Double = 0
    var notifyDaysBefore: Int = 7
    var completed = false
    var snoozedUntil: Date? = nil
    var history: [String] = []
    var createdAt = Date()
}

struct DocumentRecord: Codable, Identifiable, Equatable {
    var id = UUID().uuidString
    var vehicleId: String? = nil
    var title = ""
    var kind = "Insurance"
    var fileName = ""
    var date = Date()
    var expiryDate: Date? = nil
    var notes = ""
    var createdAt = Date()
}

struct AppSettings: Codable, Equatable {
    // en / ar. First launch defaults from the device language
    // (Arabic phone → "ar", else "en"); after a manual pick in
    // onboarding or Settings, `languageManuallyChosen` is true and
    // the stored choice wins over the device language.
    var language = L.systemDefaultLanguage
    var languageManuallyChosen = false
    var currency = "SAR"
    var distanceUnit = "km"       // km / mi
    var volumeUnit = "litres"     // litres / gallonsUS / gallonsImp
    var region = "Saudi Arabia"
    var incomeEnabled = false
    var notificationsEnabled = true
    var cloudBaseURL = ""         // empty until backend is deployed
    var accountEmail = ""

    enum CodingKeys: String, CodingKey {
        case language, languageManuallyChosen, currency, distanceUnit,
             volumeUnit, region, incomeEnabled, notificationsEnabled,
             cloudBaseURL, accountEmail
    }
}

extension AppSettings {
    /// Tolerant decoding: every field falls back to its default when
    /// absent, so data saved by older builds (which had no
    /// `languageManuallyChosen`) still loads instead of failing the
    /// whole AppData decode. For such pre-existing data the stored
    /// language is treated as the user's choice and kept as-is;
    /// only fresh installs get the device-language default.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        language = try c.decodeIfPresent(String.self, forKey: .language)
            ?? L.systemDefaultLanguage
        languageManuallyChosen = try c.decodeIfPresent(Bool.self, forKey: .languageManuallyChosen)
            ?? true
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "SAR"
        distanceUnit = try c.decodeIfPresent(String.self, forKey: .distanceUnit) ?? "km"
        volumeUnit = try c.decodeIfPresent(String.self, forKey: .volumeUnit) ?? "litres"
        region = try c.decodeIfPresent(String.self, forKey: .region) ?? "Saudi Arabia"
        incomeEnabled = try c.decodeIfPresent(Bool.self, forKey: .incomeEnabled) ?? false
        notificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true
        cloudBaseURL = try c.decodeIfPresent(String.self, forKey: .cloudBaseURL) ?? ""
        accountEmail = try c.decodeIfPresent(String.self, forKey: .accountEmail) ?? ""
    }
}

struct AppData: Codable, Equatable {
    var onboarded = false
    var settings = AppSettings()
    var vehicles: [Vehicle] = []
    var fuels: [FuelRecord] = []
    var charges: [ChargeRecord] = []
    var maintenances: [MaintenanceRecord] = []
    var expenses: [ExpenseRecord] = []
    var incomes: [IncomeRecord] = []
    var reminders: [Reminder] = []
    var documents: [DocumentRecord] = []
    var customExpenseCategories: [String] = []
    var customMaintenanceCategories: [String] = []
    var selectedVehicleId: String? = nil
    var updatedAt = Date()
}

enum Catalog {
    static let fuelTypes = ["Petrol 91", "Petrol 95", "Petrol 98", "Diesel", "Electric", "Hybrid", "LPG", "CNG", "Other"]
    static let maintenanceCategories = ["Oil change", "Oil filter", "Air filter", "Cabin filter",
        "Brake pads", "Brake fluid", "Tires", "Battery", "Coolant", "Transmission",
        "Spark plugs", "Belts", "Suspension", "Inspection", "General repair", "Other"]
    static let expenseCategories = ["Fuel", "Charging", "Maintenance", "Repairs", "Insurance",
        "Registration", "Taxes", "Parking", "Tolls", "Traffic tickets", "Car wash",
        "Financing", "Tires", "Accessories", "Other"]
    static let incomeSources = ["Ride-hailing", "Taxi", "Delivery", "Reimbursement", "Other"]
    static let reminderCategories = ["Service", "Oil change", "Insurance", "Registration",
        "Inspection", "Tires", "Battery", "Custom"]
    static let documentKinds = ["Insurance", "Registration", "Inspection", "Receipt", "Invoice", "Warranty", "Other"]
    static let chargerTypes = ["AC", "DC fast", "Home", "Work", "Public"]
    static let ownershipOptions = ["Owned", "Financed", "Leased", "Family", "Sold"]
    static let currencies = ["SAR", "USD", "AED", "KWD", "QAR", "BHD", "OMR", "EGP", "EUR", "GBP", "INR", "PKR"]
}

// MARK: - Calculations (pure, independently checkable)

struct FuelInterval: Equatable {
    var endDate: Date
    var distanceKm: Double
    var litres: Double
    var cost: Double
    var litresPer100Km: Double { distanceKm > 0 ? litres / distanceKm * 100 : 0 }
    var kmPerLitre: Double { litres > 0 ? distanceKm / litres : 0 }
    var costPerKm: Double { distanceKm > 0 ? cost / distanceKm : 0 }
}

enum Calc {
    /// Fuel economy only from valid full-to-full intervals. Partial
    /// fill-ups between two full tanks are folded into that interval.
    /// Records with non-increasing odometer are skipped, never guessed.
    static func fuelIntervals(_ records: [FuelRecord]) -> [FuelInterval] {
        let sorted = records.sorted {
            $0.odometerKm != $1.odometerKm ? $0.odometerKm < $1.odometerKm : $0.date < $1.date
        }
        var result: [FuelInterval] = []
        var lastFull: FuelRecord? = nil
        var pendingLitres = 0.0
        var pendingCost = 0.0
        for r in sorted {
            guard r.quantityLitres > 0, r.odometerKm > 0 else { continue }
            if let anchor = lastFull {
                if r.odometerKm <= anchor.odometerKm { continue }
                pendingLitres += r.quantityLitres
                pendingCost += r.totalCost
                if r.isFull {
                    result.append(FuelInterval(endDate: r.date,
                        distanceKm: r.odometerKm - anchor.odometerKm,
                        litres: pendingLitres, cost: pendingCost))
                    lastFull = r; pendingLitres = 0; pendingCost = 0
                }
            } else if r.isFull {
                lastFull = r; pendingLitres = 0; pendingCost = 0
            }
        }
        return result
    }

    static func averageLitresPer100Km(_ records: [FuelRecord]) -> Double? {
        let iv = fuelIntervals(records)
        let dist = iv.reduce(0) { $0 + $1.distanceKm }
        let litres = iv.reduce(0) { $0 + $1.litres }
        guard dist > 0, litres > 0 else { return nil }
        return litres / dist * 100
    }

    /// EV consumption kWh/100km between consecutive charges with
    /// increasing odometer; energy of the later charge over distance.
    static func averageKWhPer100Km(_ records: [ChargeRecord]) -> Double? {
        let sorted = records.filter { $0.kWh > 0 && $0.odometerKm > 0 }
            .sorted { $0.odometerKm < $1.odometerKm }
        guard sorted.count >= 2 else { return nil }
        var dist = 0.0, energy = 0.0
        for i in 1..<sorted.count where sorted[i].odometerKm > sorted[i - 1].odometerKm {
            dist += sorted[i].odometerKm - sorted[i - 1].odometerKm
            energy += sorted[i].kWh
        }
        guard dist > 0, energy > 0 else { return nil }
        return energy / dist * 100
    }

    static func monthTotal<T>(_ items: [T], date: (T) -> Date, amount: (T) -> Double,
                              now: Date = Date(), calendar: Calendar = .current) -> Double {
        items.filter { calendar.isDate(date($0), equalTo: now, toGranularity: .month) }
            .reduce(0) { $0 + amount($1) }
    }

    static func yearTotal<T>(_ items: [T], date: (T) -> Date, amount: (T) -> Double,
                             now: Date = Date(), calendar: Calendar = .current) -> Double {
        items.filter { calendar.isDate(date($0), equalTo: now, toGranularity: .year) }
            .reduce(0) { $0 + amount($1) }
    }
}

// MARK: - Formatting

enum Fmt {
    static func locale(_ lang: String) -> Locale {
        Locale(identifier: lang == "ar" ? "ar_SA" : "en_US")
    }
    static func money(_ amount: Double, _ s: AppSettings) -> String {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = s.currency
        f.locale = locale(s.language)
        f.maximumFractionDigits = amount.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
        return f.string(from: NSNumber(value: amount)) ?? "\(amount) \(s.currency)"
    }
    static func number(_ v: Double, digits: Int = 1, lang: String = "en") -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = locale(lang)
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: v)) ?? String(v)
    }
    static func distance(km: Double, _ s: AppSettings, digits: Int = 0) -> String {
        if s.distanceUnit == "mi" {
            return "\(number(km * 0.621371, digits: digits, lang: s.language)) \(L.t("mi", s.language))"
        }
        return "\(number(km, digits: digits, lang: s.language)) \(L.t("km", s.language))"
    }
    static func volume(litres: Double, _ s: AppSettings) -> String {
        switch s.volumeUnit {
        case "gallonsUS": return "\(number(litres / 3.78541, digits: 2, lang: s.language)) \(L.t("gal", s.language))"
        case "gallonsImp": return "\(number(litres / 4.54609, digits: 2, lang: s.language)) \(L.t("gal", s.language))"
        default: return "\(number(litres, digits: 2, lang: s.language)) \(L.t("L", s.language))"
        }
    }
    /// Convert a user-entered volume in display unit back to litres.
    static func litres(fromDisplay v: Double, _ s: AppSettings) -> Double {
        switch s.volumeUnit {
        case "gallonsUS": return v * 3.78541
        case "gallonsImp": return v * 4.54609
        default: return v
        }
    }
    static func displayVolume(litres: Double, _ s: AppSettings) -> Double {
        switch s.volumeUnit {
        case "gallonsUS": return litres / 3.78541
        case "gallonsImp": return litres / 4.54609
        default: return litres
        }
    }
    static func km(fromDisplay v: Double, _ s: AppSettings) -> Double {
        s.distanceUnit == "mi" ? v / 0.621371 : v
    }
    static func displayDistance(km: Double, _ s: AppSettings) -> Double {
        s.distanceUnit == "mi" ? km * 0.621371 : km
    }
    static func date(_ d: Date, _ s: AppSettings) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = locale(s.language)
        f.dateStyle = .medium
        f.timeStyle = .none
        return f.string(from: d)
    }
    static func economy(litresPer100Km: Double, _ s: AppSettings) -> String {
        if s.distanceUnit == "mi" || s.volumeUnit.hasPrefix("gallons") {
            // mpg (US gallon) from L/100km
            let mpg = litresPer100Km > 0 ? 235.215 / litresPer100Km : 0
            return "\(number(mpg, digits: 1, lang: s.language)) \(L.t("mpg", s.language))"
        }
        return "\(number(litresPer100Km, digits: 1, lang: s.language)) \(L.t("L/100 km", s.language))"
    }
}

// MARK: - CSV import (Drivvo-style, preview before saving)

/// One rejected CSV row, shown honestly in the import preview.
struct ImportReject: Identifiable, Equatable {
    var id = UUID()
    var line: Int
    var reason: String
}

/// Parsed CSV ready for user confirmation. Nothing is saved
/// until the user confirms in the preview sheet.
struct ImportPreview: Identifiable {
    var id = UUID()
    var vehicleId = ""
    var fuels: [FuelRecord] = []
    var expenses: [ExpenseRecord] = []
    var rejects: [ImportReject] = []
    var total: Int { fuels.count + expenses.count }
}

enum CSVImport {
    /// Split CSV text into rows of fields, honouring quoted
    /// fields, escaped quotes and CRLF line endings.
    static func rows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var field = "", row: [String] = [], inQuotes = false
        var chars = Array(text)
        if chars.first == "\u{FEFF}" { chars.removeFirst() }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" {
                        field.append("\""); i += 1
                    } else { inQuotes = false }
                } else { field.append(c) }
            } else if c == "\"" {
                inQuotes = true
            } else if c == "," || c == ";" {
                row.append(field); field = ""
            } else if c == "\n" || c == "\r" {
                if c == "\r", i + 1 < chars.count, chars[i + 1] == "\n" { i += 1 }
                row.append(field); field = ""
                if row.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                    rows.append(row)
                }
                row = []
            } else { field.append(c) }
            i += 1
        }
        row.append(field)
        if row.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
            rows.append(row)
        }
        return rows
    }

    static func number(_ raw: String) -> Double? {
        var s = raw.trimmingCharacters(in: .whitespaces)
        s = s.filter { $0.isNumber || $0 == "." || $0 == "," || $0 == "-" }
        if s.contains("."), s.contains(",") {
            s = s.replacingOccurrences(of: ",", with: "")
        } else if s.contains(",") {
            s = s.replacingOccurrences(of: ",", with: ".")
        }
        return Double(s)
    }

    static func date(_ raw: String) -> Date? {
        let s = raw.trimmingCharacters(in: .whitespaces)
        let formats = ["yyyy-MM-dd", "yyyy/MM/dd", "dd/MM/yyyy",
                       "dd-MM-yyyy", "MM/dd/yyyy", "dd.MM.yyyy"]
        for format in formats {
            let f = DateFormatter()
            f.calendar = Calendar(identifier: .gregorian)
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = format
            if let d = f.date(from: s) { return d }
        }
        return nil
    }

    private static func key(_ header: String) -> String {
        header.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    /// Parse common Drivvo / spreadsheet columns. Fuel rows need
    /// a date, a quantity and a total; other paid rows become
    /// expenses. Bad rows are rejected with a reason, never
    /// silently dropped or guessed.
    static func parse(_ text: String, vehicleId: String) -> ImportPreview {
        var preview = ImportPreview(vehicleId: vehicleId)
        let all = rows(text)
        guard let header = all.first, all.count > 1 else {
            preview.rejects.append(ImportReject(line: 1, reason: "No records found in this file."))
            return preview
        }
        let keys = header.map(key)
        func col(_ names: [String]) -> Int? {
            keys.firstIndex { names.contains($0) }
        }
        let dateCol = col(["date", "day"])
        let odoCol = col(["odometer", "odometerkm", "mileage", "km", "miles"])
        let qtyCol = col(["quantity", "volume", "litres", "liters", "gallons", "fuelquantity"])
        let totalCol = col(["total", "totalcost", "amount", "cost", "price", "paid"])
        let unitCol = col(["priceperlitre", "priceperliter", "unitprice", "priceperunit"])
        let stationCol = col(["station", "gasstation", "place", "location"])
        let typeCol = col(["type", "category", "title", "name", "description"])
        let fullCol = col(["full", "fulltank", "isfull"])
        let notesCol = col(["notes", "note", "comment"])
        guard dateCol != nil, totalCol != nil else {
            preview.rejects.append(ImportReject(
                line: 1, reason: "Missing date or amount column."))
            return preview
        }
        for (index, row) in all.dropFirst().enumerated() {
            let line = index + 2
            func value(_ c: Int?) -> String {
                guard let c, c < row.count else { return "" }
                return row[c].trimmingCharacters(in: .whitespaces)
            }
            guard let when = date(value(dateCol)) else {
                preview.rejects.append(ImportReject(line: line, reason: "Unreadable date."))
                continue
            }
            guard let total = number(value(totalCol)), total > 0 else {
                preview.rejects.append(ImportReject(line: line, reason: "Missing or zero amount."))
                continue
            }
            let quantity = number(value(qtyCol)) ?? 0
            let odometer = number(value(odoCol)) ?? 0
            let kind = value(typeCol)
            let isFuel = quantity > 0 && (odometer > 0 || !value(stationCol).isEmpty
                || kind.lowercased().contains("fuel")
                || kind.lowercased().contains("refuel"))
            if isFuel {
                var fuel = FuelRecord()
                fuel.vehicleId = vehicleId
                fuel.date = when
                fuel.odometerKm = odometer
                fuel.quantityLitres = quantity
                fuel.totalCost = total
                fuel.pricePerLitre = number(value(unitCol))
                    ?? (quantity > 0 ? total / quantity : 0)
                fuel.station = value(stationCol)
                let full = value(fullCol).lowercased()
                fuel.isFull = !(full == "0" || full == "no" || full == "false" || full == "partial")
                fuel.notes = value(notesCol)
                preview.fuels.append(fuel)
            } else if quantity > 0, odometer <= 0, value(stationCol).isEmpty,
                      !kind.isEmpty, !kind.lowercased().contains("fuel") {
                var expense = ExpenseRecord()
                expense.vehicleId = vehicleId
                expense.date = when
                expense.amount = total
                expense.title = kind
                expense.category = Catalog.expenseCategories.contains(kind) ? kind : "Other"
                expense.notes = value(notesCol)
                preview.expenses.append(expense)
            } else if quantity > 0 {
                preview.rejects.append(ImportReject(
                    line: line, reason: "Fuel row without odometer or station."))
            } else {
                var expense = ExpenseRecord()
                expense.vehicleId = vehicleId
                expense.date = when
                expense.amount = total
                expense.title = kind
                expense.category = Catalog.expenseCategories.contains(kind) ? kind : "Other"
                if odometer > 0 { expense.odometerKm = odometer }
                expense.notes = value(notesCol)
                preview.expenses.append(expense)
            }
        }
        return preview
    }
}
