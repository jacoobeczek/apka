import DeviceActivity
import FamilyControls
import ManagedSettings

/// Rozszerzenie, które system uruchamia w tle, gdy czas w aplikacji przekroczy próg
/// albo gdy zaczyna/kończy się zaplanowane okno. Nie ma interfejsu.
final class LimitMonitorExtension: DeviceActivityMonitor {

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard Shared.isEnabled else { return }

        if activity == .daily {
            // Nowy dzień (północ) → zdejmij tarczę. Ponowna rejestracja tego samego dnia niczego nie zmienia.
            if !Shared.limitReachedToday { Shared.liftShield() }
        } else if DeviceActivityName.extras.contains(activity) {
            // Minęło „Jeszcze minuta” → zasłoń aplikację z powrotem.
            endGrant(for: activity)
        }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard Shared.isEnabled, DeviceActivityName.extras.contains(activity) else { return }
        // Zabezpieczenie: jeśli sygnał startu nie dotarł, zasłoń najpóźniej po zakończeniu okna.
        endGrant(for: activity)
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard Shared.isEnabled, activity == .daily else { return }

        if event == .limit {
            Shared.markLimitReached()
            Shared.applyShield()
        } else if let minutes = Shared.progressMinutes(for: event) {
            Shared.setUsedMinutes(max(minutes, Shared.usedMinutesToday))
        }
    }

    private func endGrant(for activity: DeviceActivityName) {
        guard Shared.consumeGrant(for: activity) else { return }
        if Shared.limitReachedToday { Shared.applyShield() }
        DeviceActivityCenter().stopMonitoring([activity])
    }
}
