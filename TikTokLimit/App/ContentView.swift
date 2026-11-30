import SwiftUI
import FamilyControls
import ManagedSettings

struct ContentView: View {
    @EnvironmentObject private var model: ScreenTimeModel
    @State private var showPicker = false
    @State private var showInfo = false

    /// Odświeżanie stanu zapisanego przez rozszerzenia (działają w osobnych procesach).
    private let ticker = Timer.publish(every: 4, on: .main, in: .common).autoconnect()

    /// Limit osiągnięty i włączony → ekran lekko się ociepla.
    private var warm: Bool { model.isEnabled && model.limitReached }

    var body: some View {
        ZStack {
            AuroraBackground(warm: warm)

            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                    if model.isAuthorized {
                        dashboard
                    } else {
                        permission
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .familyActivityPicker(isPresented: $showPicker, selection: $model.selection)
        .onChange(of: model.selection) { _, _ in model.selectionChanged() }
        .onReceive(ticker) { _ in model.refresh() }
        .sheet(isPresented: $showInfo) { InfoSheet() }
    }

    // MARK: Nagłówek

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Limit TikToka")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                Text("\(model.limitMinutes) min dziennie. Potem tylko jeszcze minuta.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
            Button {
                showInfo = true
            } label: {
                Image(systemName: "info")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Jak to działa")
        }
    }

    // MARK: Panel główny

    private var dashboard: some View {
        VStack(spacing: 24) {
            orb
            chips
            rows
            toggleButton
            if let error = model.errorMessage {
                errorView(error)
            }
        }
    }

    private var orb: some View {
        ZStack {
            LiquidOrb(level: model.level, warm: warm)
                .frame(width: 252, height: 252)
                .opacity(model.isEnabled ? 1 : 0.55)

            VStack(spacing: 2) {
                if warm {
                    Text("Limit")
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                    Text("osiągnięty")
                        .font(.system(.subheadline, design: .rounded, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                } else {
                    Text("\(model.isEnabled ? model.remainingMinutes : model.limitMinutes)")
                        .font(.system(size: 84, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(model.isEnabled ? "min zostało" : "limit wyłączony")
                        .font(.system(.subheadline, design: .rounded, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .shadow(color: .black.opacity(0.3), radius: 12, y: 2)
            .animation(.smooth, value: model.remainingMinutes)
        }
        .frame(maxWidth: .infinity)
    }

    private var chips: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 14) {
                Chip(text: statusText, dot: statusColor)
                Chip(text: extraText, dot: nil)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var statusText: String {
        if !model.isEnabled { return "Limit wyłączony" }
        return model.limitReached ? "Tarcza włączona" : "Limit włączony"
    }

    private var statusColor: Color {
        if !model.isEnabled { return .gray }
        return model.limitReached ? Palette.coral : Palette.lagoon
    }

    private var extraText: String {
        model.extraCount == 0 ? "Bez dodatkowych minut" : "+\(model.extraCount) min dziś"
    }

    // MARK: Ustawienia (dwa wiersze rozdzielone cienką linią)

    private var rows: some View {
        VStack(spacing: 0) {
            appRow
            Divider().overlay(Color.white.opacity(0.14))
            limitRow
        }
    }

    private var appRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Aplikacja")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                if model.hasApp {
                    ForEach(Array(model.selection.applicationTokens), id: \.self) { token in
                        Label(token)
                            .font(.system(.headline, design: .rounded))
                    }
                } else {
                    Text("Nie wybrano")
                        .font(.system(.headline, design: .rounded))
                }
            }
            Spacer(minLength: 8)
            Button(model.hasApp ? "Zmień" : "Wybierz TikToka") {
                showPicker = true
            }
            .buttonStyle(.glass)
        }
        .padding(.vertical, 16)
    }

    private var limitRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Limit dzienny")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                Text("\(model.limitMinutes) min")
                    .font(.system(.headline, design: .rounded))
                    .contentTransition(.numericText())
                    .animation(.snappy, value: model.limitMinutes)
            }
            Spacer(minLength: 8)
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 14) {
                    StepperButton(
                        systemName: "minus",
                        label: "Zmniejsz limit",
                        disabled: model.limitMinutes <= Shared.minLimit
                    ) {
                        model.setLimit(model.limitMinutes - Shared.limitStep)
                    }
                    StepperButton(
                        systemName: "plus",
                        label: "Zwiększ limit",
                        disabled: model.limitMinutes >= Shared.maxLimit
                    ) {
                        model.setLimit(model.limitMinutes + Shared.limitStep)
                    }
                }
            }
        }
        .padding(.vertical, 16)
    }

    // MARK: Główny przycisk

    private var toggleButton: some View {
        Button {
            model.setEnabled(!model.isEnabled)
        } label: {
            Label(
                model.isEnabled ? "Wyłącz limit" : "Włącz limit",
                systemImage: model.isEnabled ? "pause.fill" : "play.fill"
            )
            .font(.system(.headline, design: .rounded))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .tint(model.isEnabled ? Color.gray : Palette.violet)
        .controlSize(.large)
        .disabled(!model.hasApp)
    }

    private func errorView(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Palette.coral)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button {
                model.dismissError()
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.6))
            .accessibilityLabel("Zamknij komunikat")
        }
    }

    // MARK: Ekran zgody

    private var permission: some View {
        VStack(spacing: 22) {
            Image(systemName: "hourglass")
                .font(.system(size: 60, weight: .light))
                .frame(width: 150, height: 150)
                .glassEffect(.regular, in: Circle())

            VStack(spacing: 8) {
                Text("Czas przed ekranem")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                Text("Aplikacja potrzebuje zgody, żeby mierzyć czas w TikToku i zasłaniać go po przekroczeniu limitu. System poprosi o potwierdzenie.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.7))
            }

            Button {
                model.requestAuthorization()
            } label: {
                Text("Zezwól")
                    .font(.system(.headline, design: .rounded))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(Palette.violet)
            .controlSize(.large)

            if let error = model.errorMessage {
                errorView(error)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }
}

// MARK: - Arkusz „Jak to działa”

private struct InfoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    InfoStep(
                        number: 1,
                        title: "Wybierz TikToka i limit",
                        text: "Aplikacja mierzy czas w TikToku dzięki funkcji Czas przed ekranem."
                    )
                    InfoStep(
                        number: 2,
                        title: "Po limicie TikTok się zasłania",
                        text: "Pojawia się ekran blokady z przyciskiem „Jeszcze minuta”."
                    )
                    InfoStep(
                        number: 3,
                        title: "Dotknij „Jeszcze minuta”",
                        text: "Wrócisz na ekran główny. Otwórz TikToka jeszcze raz — masz 1–2 minuty, np. żeby odpisać. Możesz tak robić bez końca."
                    )
                    InfoStep(
                        number: 4,
                        title: "O północy zaczynasz od nowa",
                        text: "Licznik i tarcza resetują się codziennie."
                    )
                    Text("Czas mierzy system Apple, więc kula może pokazywać wartość z opóźnieniem do kilku minut.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .navigationTitle("Jak to działa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct InfoStep: View {
    let number: Int
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Text("\(number)")
                .font(.system(.headline, design: .rounded))
                .frame(width: 34, height: 34)
                .background(Circle().fill(.white.opacity(0.12)))
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(.headline, design: .rounded))
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
