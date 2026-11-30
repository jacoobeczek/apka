import ManagedSettings
import ManagedSettingsUI
import UIKit

/// Ustala wygląd ekranu blokady („tarczy”), który pojawia się nad TikTokiem po przekroczeniu limitu.
/// System rysuje go sam (w stylu Liquid Glass) — możemy zmienić tylko teksty, kolory i ikonę.
final class LimitShieldConfigurationExtension: ShieldConfigurationDataSource {

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeConfiguration(name: application.localizedDisplayName)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration(name: application.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeConfiguration(name: webDomain.domain)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        makeConfiguration(name: webDomain.domain)
    }

    private func makeConfiguration(name: String?) -> ShieldConfiguration {
        let limit = Shared.limitMinutes
        let extra = Shared.extraCountToday

        let title = "\(name ?? "Aplikacja"): limit na dziś wykorzystany"
        var subtitle = "Minęło \(limit) min. Jeśli chcesz tylko odpisać, weź jeszcze minutę."
        if extra > 0 { subtitle += "\nDodatkowe minuty dziś: \(extra)." }

        let symbol = UIImage.SymbolConfiguration(pointSize: 60, weight: .light)
        let icon = UIImage(systemName: "hourglass", withConfiguration: symbol)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)

        let lagoon = UIColor(red: 0.098, green: 0.776, blue: 0.718, alpha: 1)   // #19C6B7
        let midnight = UIColor(red: 0.027, green: 0.043, blue: 0.122, alpha: 1) // #070B1F

        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 0.027, green: 0.043, blue: 0.122, alpha: 0.55),
            icon: icon,
            title: ShieldConfiguration.Label(text: title, color: .white),
            subtitle: ShieldConfiguration.Label(text: subtitle, color: UIColor(white: 1, alpha: 0.78)),
            primaryButtonLabel: ShieldConfiguration.Label(text: "Jeszcze minuta", color: midnight),
            primaryButtonBackgroundColor: lagoon,
            secondaryButtonLabel: ShieldConfiguration.Label(text: "Zamknij", color: UIColor(white: 1, alpha: 0.9))
        )
    }
}
