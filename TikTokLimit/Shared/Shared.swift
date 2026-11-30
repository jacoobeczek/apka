import Foundation
import DeviceActivity
import FamilyControls
import ManagedSettings

// MARK: - Nazwy aktywności i zdarzeń (wspólne dla aplikacji i rozszerzeń)

extension DeviceActivityName {
    /// Codzienny harmonogram z limitem (00:00–23:59, powtarza się co dzień).
    static let daily = DeviceActivityName("tiktok.daily")

    /// Pula krótkich okien „Jeszcze minuta”. Używane po kolei, żeby nie nadpisywać okna, które jeszcze trwa.
    static let extras: [DeviceActivityName] = [
        DeviceActivityName("tiktok.extra.0"),
        DeviceActivityName("tiktok.extra.1"),
        DeviceActivityName("tiktok.extra.2")
    ]
}

extension DeviceActivityEvent.Name {
    /// Osiągnięto dzienny limit.
    static let limit = DeviceActivityEvent.Name("limit")

    /// Zdarzenia pomocnicze do rysowania postępu: p1…p5 (progi minut zapisane w `Shared.progressSteps`).
    static let progressNames: [DeviceActivityEvent.Name] = [
        DeviceActivityEvent.Name("p1"),
        DeviceActivityEvent.Name("p2"),
        DeviceActivityEvent.Name("p3"),
        DeviceActivityEvent.Name("p4"),
        DeviceActivityEvent.Name("p5")
    ]
}

// MARK: - Wspólny magazyn danych (App Group)

/// Aplikacja i trzy rozszerzenia to osobne procesy. Rozmawiają ze sobą przez App Group
/// (wspólne UserDefaults) oraz wspólny `ManagedSettingsStore` (tarcza).
enum Shared {

    // MARK: Ustawienia

    static let defaultLimit = 30
    static let minLimit = 5
    static let maxLimit = 180
    static let limitStep = 5

    /// Apple wymaga, żeby harmonogram trwał minimum 15 minut. Okno „Jeszcze minuta” ma 16 minut,
    /// ale tarcza wraca już na jego STARCIE (które planujemy za ok. 1–2 minuty).
    static let extraWindowMinutes = 16

    static let appGroupID: String =
        (Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String) ?? "group.pl.example.tiktoklimit"

    static let defaults: UserDefaults = UserDefaults(suiteName: appGroupID) ?? .standard

    private enum Key {
        static let selection = "selection"
        static let limit = "limitMinutes"
        static let enabled = "enabled"
        static let usedDay = "usedDay"
        static let used = "usedMinutes"
        static let extraDay = "extraDay"
        static let extra = "extraCount"
        static let reachedDay = "limitReachedDay"
        static let progressSteps = "progressSteps"
        static let grantActivity = "grantActivity"
        static let grantAt = "grantReshieldAt"
        static let rotation = "extraRotation"
        static let lastError = "lastError"
    }

    // MARK: Dzień

    /// Klucz bieżącego dnia (np. „2026-11-30”) — liczniki same „zerują się” o północy.
    static var todayKey: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04ld-%02ld-%02ld", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: Ustawienia użytkownika

    static var limitMinutes: Int {
        get {
            let v = defaults.integer(forKey: Key.limit)
            return v > 0 ? v : defaultLimit
        }
        set { defaults.set(newValue, forKey: Key.limit) }
    }

    static var isEnabled: Bool {
        get { defaults.bool(forKey: Key.enabled) }
        set { defaults.set(newValue, forKey: Key.enabled) }
    }

    static var selection: FamilyActivitySelection {
        get {
            guard let data = defaults.data(forKey: Key.selection),
                  let value = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
            else { return FamilyActivitySelection() }
            return value
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Key.selection) }
    }

    // MARK: Stan dnia

    static var usedMinutesToday: Int {
        defaults.string(forKey: Key.usedDay) == todayKey ? defaults.integer(forKey: Key.used) : 0
    }

    static func setUsedMinutes(_ minutes: Int) {
        defaults.set(todayKey, forKey: Key.usedDay)
        defaults.set(minutes, forKey: Key.used)
    }

    static var extraCountToday: Int {
        defaults.string(forKey: Key.extraDay) == todayKey ? defaults.integer(forKey: Key.extra) : 0
    }

    static func registerExtraMinute() {
        let n = extraCountToday + 1
        defaults.set(todayKey, forKey: Key.extraDay)
        defaults.set(n, forKey: Key.extra)
    }

    static var limitReachedToday: Bool {
        defaults.string(forKey: Key.reachedDay) == todayKey
    }

    static func markLimitReached() {
        defaults.set(todayKey, forKey: Key.reachedDay)
        setUsedMinutes(limitMinutes)
    }

    static func clearLimitReached() {
        defaults.removeObject(forKey: Key.reachedDay)
    }

    static var lastError: String? {
        get { defaults.string(forKey: Key.lastError) }
        set {
            if let newValue { defaults.set(newValue, forKey: Key.lastError) }
            else { defaults.removeObject(forKey: Key.lastError) }
        }
    }

    /// Czyści stan dzisiejszego dnia (używane, gdy zmieniasz limit/aplikację albo wyłączasz limit).
    static func resetDayState() {
        clearLimitReached()
        clearGrant()
        setUsedMinutes(0)
        lastError = nil
    }

    // MARK: Progi postępu (do rysowania „kuli”)

    /// Do 5 pośrednich progów (ok. 1/6, 2/6 … 5/6 limitu) — dzięki nim kula opada w trakcie dnia.
    static func progressSteps(limit: Int) -> [Int] {
        var result = Set<Int>()
        let parts = DeviceActivityEvent.Name.progressNames.count + 1
        for k in 1..<parts {
            let minutes = Int((Double(limit) * Double(k) / Double(parts)).rounded())
            if minutes >= 1 && minutes < limit { result.insert(minutes) }
        }
        return result.sorted()
    }

    static var storedProgressSteps: [Int] {
        get { (defaults.array(forKey: Key.progressSteps) as? [Int]) ?? [] }
        set { defaults.set(newValue, forKey: Key.progressSteps) }
    }

    /// Zamienia nazwę zdarzenia („p3”) na liczbę minut zapisaną przy rejestracji.
    static func progressMinutes(for event: DeviceActivityEvent.Name) -> Int? {
        let raw = event.rawValue
        guard raw.hasPrefix("p"), let index = Int(raw.dropFirst()) else { return nil }
        let steps = storedProgressSteps
        guard index >= 1, index <= steps.count else { return nil }
        return steps[index - 1]
    }

    // MARK: Tarcza (ekran blokady)

    /// Zasłania wszystkie wybrane aplikacje.
    static func applyShield() {
        let tokens = selection.applicationTokens
        ManagedSettingsStore().shield.applications = tokens.isEmpty ? nil : tokens
    }

    /// Zdejmuje tarczę ze wszystkich aplikacji.
    static func liftShield() {
        ManagedSettingsStore().shield.applications = nil
    }

    // MARK: „Jeszcze minuta”

    private struct Grant {
        let activity: String
        let reshieldAt: Date
    }

    private static var currentGrant: Grant? {
        guard let name = defaults.string(forKey: Key.grantActivity) else { return nil }
        let t = defaults.double(forKey: Key.grantAt)
        guard t > 0 else { return nil }
        return Grant(activity: name, reshieldAt: Date(timeIntervalSince1970: t))
    }

    private static func setGrant(activity: String, reshieldAt: Date) {
        defaults.set(activity, forKey: Key.grantActivity)
        defaults.set(reshieldAt.timeIntervalSince1970, forKey: Key.grantAt)
    }

    static func clearGrant() {
        defaults.removeObject(forKey: Key.grantActivity)
        defaults.removeObject(forKey: Key.grantAt)
    }

    /// Zwraca `true`, jeśli to właściwy sygnał „czas minął” dla bieżącego okna — wtedy okno jest zamykane.
    /// Spóźnione sygnały po starych (zatrzymanych) oknach zwracają `false` i są ignorowane.
    static func consumeGrant(for activity: DeviceActivityName) -> Bool {
        guard let grant = currentGrant,
              grant.activity == activity.rawValue,
              Date() >= grant.reshieldAt.addingTimeInterval(-20)
        else { return false }
        clearGrant()
        return true
    }

    private static func roundedUpToMinute(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.up) * 60)
    }

    private static func nextExtraIndex() -> Int {
        let count = DeviceActivityName.extras.count
        let i = defaults.integer(forKey: Key.rotation) % count
        defaults.set((i + 1) % count, forKey: Key.rotation)
        return i
    }

    /// Wywoływane z przycisku „Jeszcze minuta” na tarczy (rozszerzenie ShieldAction).
    ///
    /// Jak to działa: Apple pozwala planować wyłącznie okna o długości min. 15 minut, ale okno może się
    /// zaczynać w przyszłości — a w chwili startu system woła `intervalDidStart` w rozszerzeniu Monitor,
    /// które zasłania aplikację z powrotem. Start planujemy za 1–2 minuty (zaokrąglony do pełnej minuty).
    static func grantExtraMinute(for token: ApplicationToken) {
        let center = DeviceActivityCenter()
        let name = DeviceActivityName.extras[nextExtraIndex()]

        let reshieldAt = roundedUpToMinute(Date().addingTimeInterval(60))
        let end = reshieldAt.addingTimeInterval(TimeInterval(extraWindowMinutes * 60))

        // Uwaga: tylko składniki godzina/minuta/sekunda — składniki daty powodują błędy w DeviceActivity.
        let calendar = Calendar.current
        let parts: Set<Calendar.Component> = [.hour, .minute, .second]
        let schedule = DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(parts, from: reshieldAt),
            intervalEnd: calendar.dateComponents(parts, from: end),
            repeats: false
        )

        // 1) Od teraz spóźnione sygnały po starych oknach są ignorowane.
        setGrant(activity: name.rawValue, reshieldAt: reshieldAt)
        center.stopMonitoring(DeviceActivityName.extras)   // lista nigdy nie jest pusta

        // 2) Zaplanuj ponowne zasłonięcie. Jeśli się nie uda — tarcza zostaje (limit nadal działa).
        do {
            try center.startMonitoring(name, during: schedule)
        } catch {
            clearGrant()
            lastError = "Nie udało się zaplanować „Jeszcze minuty”: \(error.localizedDescription)"
            return
        }

        // 3) Dopiero teraz zdejmij tarczę z tej jednej aplikacji.
        registerExtraMinute()
        let store = ManagedSettingsStore()
        var shielded = store.shield.applications ?? []
        shielded.remove(token)
        store.shield.applications = shielded.isEmpty ? nil : shielded
    }
}
