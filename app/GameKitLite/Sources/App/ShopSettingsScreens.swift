import StoreKit
import SwiftUI

// MARK: - Shop

struct ShopScreen: View {
    @EnvironmentObject private var economy: Economy
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @State private var note: String?

    private let openPaywall: () -> Void
    private let close: () -> Void

    init(openPaywall: @escaping () -> Void, close: @escaping () -> Void) {
        self.openPaywall = openPaywall
        self.close = close
    }

    private let packs: [ProductKind] = [.coinsSmall, .coinsMedium, .coinsLarge]

    var body: some View {
        VStack(spacing: 14) {
            Text("Coins \(economy.coins)")
                .font(theme.font(.display, size: 30))
                .foregroundStyle(theme.color(.text))
            ForEach(packs, id: \.self) { kind in
                if let product = store.products[kind] {
                    Button("\(product.displayName)  \(product.displayPrice)") { Task { await buy(kind) } }
                }
            }
            if store.products.isEmpty {
                Button("Try again") { Task { await store.loadProducts() } }
            }
            if !store.isPass {
                Button("Remove ads", action: openPaywall)
            }
            if let note = note {
                Text(note).font(theme.font(.body, size: 15)).foregroundStyle(theme.color(.text))
            }
            Spacer()
            Button("Back", action: close)
        }
        .buttonStyle(GlossyButtonStyle(theme: theme, height: 54))
        .disabled(store.isPurchasing)
        .padding(20)
    }

    private func buy(_ kind: ProductKind) async {
        switch await store.buy(kind) {
        case .success: note = "Thank you! Your coins are here."
        case .pending: note = "Your purchase is waiting for approval."
        case .cancelled: note = nil
        case .failed: note = "The purchase did not go through. You can try again."
        }
    }
}

// MARK: - Settings

struct SettingsScreen: View {
    @EnvironmentObject private var services: GameServices
    @EnvironmentObject private var save: SaveStore
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var consent: ConsentManager
    @Environment(\.theme) private var theme
    @State private var showsSubscriptions = false
    @State private var note: String?

    private let close: () -> Void

    init(close: @escaping () -> Void) {
        self.close = close
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Toggle("Music", isOn: setting(\.musicOn))
                Toggle("Sounds", isOn: setting(\.soundOn))
                Toggle("Vibration", isOn: setting(\.hapticsOn))
                Toggle("Daily puzzle reminder", isOn: Binding(
                    get: { save.data.settings.reminderOn },
                    set: { isOn in setReminder(isOn) }
                ))

                row("Restore purchases") {
                    Task {
                        let found = await store.restore()
                        note = found ? "Your purchase is active again." : "No earlier purchase was found."
                    }
                }
                if store.isPass {
                    row("Manage subscription") { showsSubscriptions = true }
                }
                if consent.needsPrivacyRow {
                    row("Privacy choices") { Task { await consent.showPrivacyOptions() } }
                }
                if let url = services.appConfig.termsURL {
                    Link("Terms", destination: url).frame(minHeight: 44)
                }
                if let url = services.appConfig.privacyURL {
                    Link("Privacy policy", destination: url).frame(minHeight: 44)
                }
                if let note = note {
                    Text(note)
                }
                Button("Back", action: close)
                    .buttonStyle(GlossyButtonStyle(theme: theme, height: 54))
            }
            .font(theme.font(.bodyBold, size: 18))
            .foregroundStyle(theme.color(.text))
            .tint(theme.color(.accent))
            .padding(20)
        }
        .manageSubscriptionsSheet(isPresented: $showsSubscriptions)
    }

    private func row(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }

    private func setting(_ path: WritableKeyPath<GameSettings, Bool>) -> Binding<Bool> {
        return Binding(
            get: { save.data.settings[keyPath: path] },
            set: { isOn in save.update { $0.settings[keyPath: path] = isOn } }
        )
    }

    private func setReminder(_ isOn: Bool) {
        if isOn {
            Task {
                let granted = await services.notifications.turnOn()
                if !granted { note = "Allow notifications for this game in the Settings app." }
            }
        } else {
            services.notifications.turnOff()
        }
    }
}
