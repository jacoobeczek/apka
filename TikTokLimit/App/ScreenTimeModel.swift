import SwiftUI
import FamilyControls
import ManagedSettings
import DeviceActivity

/// Cała logika aplikacji: zgoda na Czas przed ekranem, wybór aplikacji, limit i włączanie monitoringu.
/// Samo liczenie czasu i zasłanianie robią rozszerzenia (system uruchamia je w tle).
@MainActor
final class ScreenTimeModel: ObservableObject {

    @Published private(set) var authStatus: AuthorizationStatus
    @Published var selection: FamilyActivitySelection
    @Published private(set) var limitMinutes: Int
    @Published private(set) var isEnabled: Bool
    @Published private(set) var usedMinutes: Int
    @Published private(set) var extraCount: Int
    @Published private(set) var limitReached: Bool
    @Published var errorMessage: String?

    init() {
        authStatus = AuthorizationCenter.shared.authorizationStatus
        selection = Shared.selection
        limitMinutes = Shared.limitMinutes
        isEnabled = Shared.isEnabled
        usedMinutes = Shared.usedMinutesToday
        extraCount = Shared.extraCountToday
        limitReached = Shared.limitReachedToday
    }

    // MARK: Stan pochodny

    var isAuthorized: Bool { authStatus == .approved }
    var hasApp: Bool { !selection.applicationTokens.isEmpty }
    var remainingMinutes: Int { max(limitMinutes - usedMinutes, 0) }

    /// 0…1 — ile „cieczy” zostało w kuli.
    var level: Double {
        if !isEnabled { return 1 }
        if limitReached { return 0 }
        return min(1, max(0, Double(remainingMinutes) / Double(max(limitMinutes, 1))))
    }

    // MARK: Zgoda

    func requestAuthorization() {
        Task {
            do {
                try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                errorMessage = nil
            } catch {
                errorMessage = "Nie udało się uzyskać zgody (\(error.localizedDescription)). "
                    + "Najczęstsza przyczyna: aplikacja nie ma uprawnienia Family Controls — zajrzyj do README."
            }
            refresh()
        }
    }

    // MARK: Odświeżanie

    func refresh() {
        let status = AuthorizationCenter.shared.authorizationStatus
        if status != authStatus { authStatus = status }

        let used = Shared.usedMinutesToday
        if used != usedMinutes { usedMinutes = used }
        let extra = Shared.extraCountToday
        if extra != extraCount { extraCount = extra }
        let reached = Shared.limitReachedToday
        if reached != limitReached { limitReached = reached }

        if let e = Shared.lastError, e != errorMessage { errorMessage = e }

        // Samoleczenie: zaczął się nowy dzień, a tarcza została z wczoraj.
        if !reached {
            let store = ManagedSettingsStore()
            if store.shield.applications != nil { store.shield.applications = nil }
        }
    }

    func dismissError() {
        errorMessage = nil
        Shared.lastError = nil
    }

    // MARK: Akcje użytkownika

    func selectionChanged() {
        Shared.selection = selection
        applyMonitoring()
    }

    func setLimit(_ minutes: Int) {
        let clamped = min(max(minutes, Shared.minLimit), Shared.maxLimit)
        guard clamped != limitMinutes else { return }
        limitMinutes = clamped
        Shared.limitMinutes = clamped
        if isEnabled { applyMonitoring() }
    }

    func setEnabled(_ on: Bool) {
        isEnabled = on
        Shared.isEnabled = on
        applyMonitoring()
    }

    // MARK: Monitoring (Czas przed ekranem)

    /// Rejestruje w systemie dzienny harmonogram z limitem. Wołane po każdej zmianie ustawień.
    private func applyMonitoring() {
        let center = DeviceActivityCenter()
        center.stopMonitoring([DeviceActivityName.daily] + DeviceActivityName.extras)
        Shared.resetDayState()
        Shared.liftShield()

        guard isEnabled, isAuthorized, hasApp else {
            refresh()
            return
        }

        Shared.selection = selection   // rozszerzenia czytają wybór z App Group
        let tokens = selection.applicationTokens

        // Tylko godzina/minuta/sekunda — składniki daty powodują błędy w DeviceActivity.
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0, second: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59, second: 59),
            repeats: true
        )

        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
        let steps = Shared.progressSteps(limit: limitMinutes)
        Shared.storedProgressSteps = steps
        for (index, minutes) in steps.enumerated() {
            events[DeviceActivityEvent.Name.progressNames[index]] = Self.makeEvent(tokens: tokens, minutes: minutes)
        }
        events[.limit] = Self.makeEvent(tokens: tokens, minutes: limitMinutes)

        do {
            try center.startMonitoring(.daily, during: schedule, events: events)
            errorMessage = nil
        } catch {
            errorMessage = "Nie udało się włączyć limitu: \(error.localizedDescription)"
        }
        refresh()
    }

    /// `includesPastActivity: true` — do progu wlicza się też czas sprzed włączenia limitu (od północy).
    private static func makeEvent(tokens: Set<ApplicationToken>, minutes: Int) -> DeviceActivityEvent {
        DeviceActivityEvent(
            applications: tokens,
            threshold: DateComponents(minute: minutes),
            includesPastActivity: true
        )
    }
}
