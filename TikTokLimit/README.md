# Limit TikToka — iOS 26, Liquid Glass

Aplikacja pilnuje, żebyś spędzał w TikToku najwyżej **30 minut dziennie** (limit zmienisz w aplikacji: 5–180 min).
Po limicie TikTok zostaje zasłonięty ekranem z przyciskiem **„Jeszcze minuta”**, który możesz dotknąć
**dowolnie wiele razy** (np. żeby komuś odpisać). Czas mierzy funkcja **Czas przed ekranem**
(frameworki FamilyControls, DeviceActivity i ManagedSettings).

Wygląd: szklana kula z „cieczą”, która opada w miarę upływu limitu, na spokojnym tle. Elementy sterujące
używają Liquid Glass z iOS 26.

---

## 1. Przeczytaj najpierw: wymagania Apple

- **Płatne konto Apple Developer Program (99 USD/rok).** Czas przed ekranem wymaga uprawnienia *Family Controls*.
  Darmowe konto („Personal Team”) go nie obsługuje — aplikacja się zbuduje i pokaże interfejs,
  ale przycisk „Zezwól” zakończy się błędem.
- **iPhone z iOS 26 lub nowszym** (Liquid Glass).
- **TestFlight / App Store:** Apple musi osobno zatwierdzić uprawnienie *Family Controls (Distribution)* —
  dla aplikacji i dla każdego z jej trzech rozszerzeń
  (formularz: <https://developer.apple.com/contact/request/family-controls-distribution>).
  Do testów na własnym telefonie wystarcza wersja developerska, którą włączasz sam.

---

## 2. Droga A — Mac z Xcode (najprostsza)

1. `brew install xcodegen`
2. W `project.yml` zmień `APP_BUNDLE_ID` na własny, unikalny identyfikator
   (np. `com.twojenazwisko.tiktoklimit`) i wpisz swój `DEVELOPMENT_TEAM` (Team ID, 10 znaków).
3. `xcodegen generate`, potem otwórz `TikTokLimit.xcodeproj`.
4. Wybierz swój iPhone i uruchom (▶). Jeśli Xcode zgłosi problem z podpisem: w każdym z czterech targetów
   (`TikTokLimit`, `LimitMonitor`, `LimitShieldConfig`, `LimitShieldAction`) otwórz
   *Signing & Capabilities* i wybierz swój Team. Uprawnienia (Family Controls, App Groups)
   są już zapisane w plikach `Config/*.entitlements`.

---

## 3. Droga B — GitHub (bez Maca)

### B1. Plik .ipa bez podpisu (sprawdzenie, czy projekt się buduje)

1. Załóż repozytorium na GitHubie (publiczne = darmowy czas budowania na standardowych maszynach).
2. Wgraj **całą zawartość** tego folderu razem z ukrytym folderem `.github`
   (*Add file → Upload files*, przeciągnij pliki i foldery).
   Jeśli folderu `.github` nie widać (macOS: Cmd+Shift+.), utwórz plik ręcznie:
   *Add file → Create new file*, nazwa `.github/workflows/build-ipa.yml`, wklej zawartość z tego projektu.
3. Zakładka **Actions → „Zbuduj IPA (bez podpisu)” → Run workflow**. Po kilku minutach pobierz artefakt
   `TikTokLimit-unsigned-ipa` (na dole strony zakończonego przebiegu).
4. Taki plik trzeba jeszcze podpisać. **Uwaga:** narzędzia podpisujące na darmowe Apple ID
   (np. Sideloadly, AltStore) nie mają jak dodać uprawnienia Family Controls, bo Apple nie daje go
   darmowym kontom — Czas przed ekranem nie zadziała. Ta ścieżka służy do sprawdzenia budowania
   i obejrzenia interfejsu.

### B2. Podpisany .ipa (płatne konto Apple Developer)

Workflow **„Zbuduj IPA z podpisem Apple”** podpisuje automatycznie, kluczem API z App Store Connect.
Dodaj sekrety (*Settings → Secrets and variables → Actions → New repository secret*):

| Sekret | Co wpisać |
|---|---|
| `APPLE_TEAM_ID` | Team ID (developer.apple.com → Membership) |
| `APP_BUNDLE_ID` | Twój unikalny identyfikator, np. `com.twojenazwisko.tiktoklimit` |
| `ASC_KEY_ID` | ID klucza API (App Store Connect → Users and Access → Integrations → Keys) |
| `ASC_ISSUER_ID` | Issuer ID z tej samej strony |
| `ASC_PRIVATE_KEY` | cała zawartość pobranego pliku `AuthKey_XXXX.p8` (klucz z rolą Admin) |

Zarejestruj też UDID swojego iPhone'a (developer.apple.com → Certificates, Identifiers & Profiles → Devices).
Typ eksportu `debugging` daje plik na zarejestrowane urządzenia; `app-store-connect` z opcją `upload`
wysyła build do TestFlight (wymaga zatwierdzonego uprawnienia Distribution, patrz punkt 1).

> Ten workflow nie był uruchamiany (autor nie miał dostępu do Maca). Jeśli się wywróci,
> przyczynę pokaże artefakt `build-log`.

---

## 4. Pierwsze uruchomienie

1. **Zezwól** na Czas przed ekranem (system poprosi o Face ID lub kod).
2. **Wybierz TikToka** — w selektorze użyj wyszukiwarki i zaznacz aplikację TikTok.
3. Ustaw limit (domyślnie 30 min) i dotknij **Włącz limit**.

---

## 5. Jak działa „Jeszcze minuta”

- Aplikacja rejestruje w systemie dzienny harmonogram z progiem 30 min (oraz kilkoma progami pośrednimi,
  dzięki którym kula opada w ciągu dnia). Próg liczy też czas sprzed włączenia limitu (od północy).
- Gdy próg zostanie osiągnięty, rozszerzenie **LimitMonitor** zasłania TikToka. Wygląd tarczy ustawia
  **LimitShieldConfig**.
- Przycisk **„Jeszcze minuta”** obsługuje **LimitShieldAction**: zdejmuje tarczę z tej aplikacji i planuje
  jej powrót. Apple pozwala planować tylko okna o długości minimum 15 minut, ale takie okno może się
  *zaczynać* w przyszłości — tarcza wraca w chwili jego startu. Start planowany jest za 1–2 minuty
  (zaokrąglony do pełnej minuty). Każde dotknięcie planuje nowe okno, więc liczba użyć jest nieograniczona.
- Aplikacja tylko to konfiguruje i pokazuje stan. Dane są wspólne dla aplikacji i rozszerzeń przez App Group.
- O północy licznik i tarcza resetują się same.

---

## 6. Ograniczenia (uczciwie)

- **Kod nie był kompilowany ani uruchamiany** — powstał bez dostępu do Maca i Xcode. Sygnatury API sprawdzono
  w dokumentacji Apple, ale pierwszy build może pokazać drobny błąd. Jeśli tak będzie, log z GitHuba
  wskaże konkretną linię.
- **Czas mierzy system Apple**, a API Czasu przed ekranem bywa niedokładne: próg może zadziałać z opóźnieniem
  albo odrobinę za wcześnie, a kula pokazuje postęp z krokiem ok. 1/6 limitu.
- Po „Jeszcze minuta” wracasz na ekran główny i otwierasz TikToka ponownie — system nie pozwala
  rozszerzeniu otworzyć aplikacji.
- Zasłaniana jest aplikacja TikTok, a nie strona tiktok.com w przeglądarce.
- Zmiana limitu lub aplikacji przelicza dzisiejszy stan od nowa. Jeśli limit jest już przekroczony,
  tarcza wróci po chwili.
- To narzędzie samokontroli, nie rodzicielskie: możesz je wyłączyć w aplikacji.

---

## 7. Rozwiązywanie problemów

| Objaw | Co zrobić |
|---|---|
| „Nie udało się uzyskać zgody…” | Brak uprawnienia Family Controls. Potrzebne płatne konto i podpisanie aplikacji oraz trzech rozszerzeń z tym uprawnieniem. |
| Limit włączony, ale TikTok się nie zasłania | Poczekaj kilka minut (opóźnienia API). Upewnij się, że wybrano aplikację TikTok, a nie samą kategorię. Wyłącz i włącz limit. |
| Tarcza ma domyślny wygląd, bez „Jeszcze minuta” | Rozszerzenia nie są poprawnie podpisane lub zainstalowane. Zainstaluj aplikację od nowa. |
| Komunikat „Nie udało się zaplanować Jeszcze minuty” | Zrób zrzut ekranu — komunikat pokaże się w aplikacji — i prześlij. |
| Build na GitHubie kończy się błędem | Pobierz artefakt `build-log` i prześlij go. |

---

## 8. Struktura projektu

```
project.yml                 opis projektu (XcodeGen generuje z niego .xcodeproj)
App/                        aplikacja SwiftUI: ekran, kula z cieczą, model
Shared/Shared.swift         wspólna logika: limit, tarcza, „Jeszcze minuta”
Monitor/                    rozszerzenie: liczenie czasu i zasłanianie
ShieldConfig/               rozszerzenie: wygląd tarczy
ShieldAction/               rozszerzenie: przyciski tarczy
Config/                     pliki Info.plist i uprawnienia (entitlements)
.github/workflows/          budowanie na GitHub Actions
```
