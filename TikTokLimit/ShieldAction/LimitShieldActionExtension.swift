import ManagedSettings

/// Obsługuje dotknięcia przycisków na tarczy.
/// „Jeszcze minuta” można dotknąć dowolnie wiele razy — za każdym razem dostajesz kolejne okno.
final class LimitShieldActionExtension: ShieldActionDelegate {

    override func handle(action: ShieldAction,
                         for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            // Zdejmij tarczę i zaplanuj jej powrót za ok. minutę. Wracamy na ekran główny,
            // skąd otwierasz TikToka ponownie (system nie pozwala rozszerzeniu otworzyć aplikacji).
            Shared.grantExtraMinute(for: application)
            completionHandler(.close)
        case .secondaryButtonPressed:
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }

    override func handle(action: ShieldAction,
                         for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(.close)
    }

    override func handle(action: ShieldAction,
                         for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        completionHandler(.close)
    }
}
