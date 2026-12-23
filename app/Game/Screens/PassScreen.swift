import SwiftUI

enum PassPlan: Hashable {
    case yearly, monthly
}

/// 19_pass: the No-Ads Pass paywall. Replaces the look of GameKitLite's PaywallView.
/// App Review needs all of these, and all are here: a close button from the first frame, price and period,
/// trial terms only for people who may get the trial, renewal terms, Restore, Terms, Privacy.
/// Every price string comes from StoreKit (`Product.displayPrice`); while one is nil its button is disabled.
struct PassScreen: View {
    /// Yearly pass price, e.g. "€19.99".
    let yearlyPrice: String?
    /// Monthly pass price, e.g. "€3.99".
    let monthlyPrice: String?
    /// The yearly trial in words, e.g. "7 days", from the product's introductory offer.
    /// nil when this Apple Account may not get the trial (then no "free" wording is shown anywhere).
    let trialPeriod: String?
    /// "Save 58%" badge on the yearly plan, worked out from the two StoreKit prices; nil hides it.
    var savePercent: Int?
    /// Remove Ads price for the "Or pay once" link; nil hides the link (already ad-free, or not loaded).
    var removeAdsPrice: String?
    /// The player has the pass: shows "Your pass is active" instead of the plans.
    var isActive: Bool = false
    /// A purchase or restore is running.
    var isBusy: Bool = false
    var initialPlan: PassPlan = .yearly
    let onSubscribe: (PassPlan) -> Void
    let onRemoveAds: () -> Void
    let onRestore: () -> Void
    let onTerms: () -> Void
    let onPrivacy: () -> Void
    let onClose: () -> Void

    @State private var plan: PassPlan?

    init(
        yearlyPrice: String?,
        monthlyPrice: String?,
        trialPeriod: String?,
        savePercent: Int? = nil,
        removeAdsPrice: String? = nil,
        isActive: Bool = false,
        isBusy: Bool = false,
        initialPlan: PassPlan = .yearly,
        onSubscribe: @escaping (PassPlan) -> Void,
        onRemoveAds: @escaping () -> Void,
        onRestore: @escaping () -> Void,
        onTerms: @escaping () -> Void,
        onPrivacy: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.yearlyPrice = yearlyPrice
        self.monthlyPrice = monthlyPrice
        self.trialPeriod = trialPeriod
        self.savePercent = savePercent
        self.removeAdsPrice = removeAdsPrice
        self.isActive = isActive
        self.isBusy = isBusy
        self.initialPlan = initialPlan
        self.onSubscribe = onSubscribe
        self.onRemoveAds = onRemoveAds
        self.onRestore = onRestore
        self.onTerms = onTerms
        self.onPrivacy = onPrivacy
        self.onClose = onClose
    }

    private var chosen: PassPlan { plan ?? initialPlan }
    private var hasTrial: Bool { chosen == .yearly && trialPeriod != nil }
    private var chosenPrice: String? { chosen == .yearly ? yearlyPrice : monthlyPrice }

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            let udo: CGFloat = height < 740 ? 62 : (height > 900 ? 132 : 88)
            ZStack(alignment: .topLeading) {
                ScrPageBackground(world: 6, horizon: 0.34)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        ScrUdo(pose: "udo_happy", hat: nil, width: udo)
                            .overlay(alignment: .top) {
                                Image("hat_crown")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: udo)
                                    .offset(y: -udo * 0.375)
                                    .accessibilityHidden(true)
                            }
                            .padding(.top, (height < 740 ? 8 : 16) + udo * 0.5)
                            .padding(.bottom, -10)
                        Panel(title: L("pass.title")) {
                            content(compact: height < 740)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
                GlossyIconButton(icon: SlurpIcon.close, color: .plum, size: 46, accessibilityLabel: L("ad.close"), action: onClose)
                    .padding(.leading, 12)
                    .padding(.top, 6)
            }
        }
        .dynamicTypeSize(...SlurpTypeCap.page)
    }

    @ViewBuilder
    private func content(compact: Bool) -> some View {
        VStack(spacing: compact ? 8 : 12) {
            if isActive {
                ScrPanelText(text: L("pass.active"), size: 19)
            }
            VStack(alignment: .leading, spacing: compact ? 4 : 8) {
                ForEach(1...5, id: \.self) { i in
                    HStack(spacing: 11) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 29, height: 29)
                            .background(
                                Circle()
                                    .fill(LinearGradient(colors: [ScrColor.plus, ScrColor.herb], startPoint: .top, endPoint: .bottom))
                                    .background(Circle().fill(ScrColor.herbDark).offset(y: 2))
                            )
                            .accessibilityHidden(true)
                        Text(L("pass.b\(i)"))
                            .font(SlurpFont.heavy(compact ? 15.5 : 17))
                            .foregroundStyle(ScrColor.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
            if !isActive {
                plans
                    .padding(.top, 10)
                Text(noteText)
                    .font(SlurpFont.heavy(15))
                    .foregroundStyle(ScrColor.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                GlossyButton(ctaText, color: .green, size: .big) { onSubscribe(chosen) }
                    .disabled(chosenPrice == nil || isBusy)
                Text(legalText)
                    .font(SlurpFont.body(12.5))
                    .foregroundStyle(ScrColor.panelText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let removeAdsPrice {
                    Button(action: onRemoveAds) {
                        Text(L("pass.or").replacingOccurrences(of: "€7.99", with: removeAdsPrice))
                            .font(SlurpFont.heavy(14.5))
                            .underline()
                            .foregroundStyle(ScrColor.hex(0x6B1F4A))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy)
                }
            }
            HStack(spacing: 4) {
                link(L("pass.restore"), onRestore).disabled(isBusy)
                link(L("pass.terms"), onTerms)
                link(L("pass.privacy"), onPrivacy)
            }
        }
    }

    private var plans: some View {
        HStack(spacing: 11) {
            planButton(.yearly, title: L("pass.year"), price: priceLine(.yearly))
                .overlay(alignment: .top) {
                    if let savePercent {
                        Text(L("pass.save").replacingOccurrences(of: "58", with: "\(savePercent)"))
                            .font(SlurpFont.display(13))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 11)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ScrColor.badgeRed))
                            .offset(y: -12)
                    }
                }
            planButton(.monthly, title: L("pass.month"), price: priceLine(.monthly))
        }
    }

    private func planButton(_ item: PassPlan, title: String, price: String) -> some View {
        let isOn = chosen == item
        let shape = RoundedRectangle(cornerRadius: 21, style: .continuous)
        return Button {
            plan = item
        } label: {
            VStack(spacing: 2) {
                Text(title)
                    .font(SlurpFont.display(18))
                    .foregroundStyle(ScrColor.text)
                Text(price)
                    .font(SlurpFont.body(15))
                    .foregroundStyle(ScrColor.panelText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 66)
            .padding(.horizontal, 6)
            .background(shape.fill(isOn ? ScrColor.hex(0xF1FFE2) : .white))
            .overlay(shape.strokeBorder(isOn ? ScrColor.herb : ScrColor.hex(0xDCB98A), lineWidth: isOn ? 4 : 2.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
    }

    private func link(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(SlurpFont.heavy(14.5))
                .underline()
                .foregroundStyle(ScrColor.hex(0x6B1F4A))
                .padding(.horizontal, 11)
                .frame(minWidth: 64, minHeight: 44)
        }
        .buttonStyle(.plain)
    }

    // MARK: Texts. The strings file carries example prices (€19.99, €3.99, €7.99) and "7 days";
    // they are always replaced by the StoreKit values here.

    private func priceLine(_ item: PassPlan) -> String {
        switch item {
        case .yearly: return L("pass.year.price").replacingOccurrences(of: "€19.99", with: yearlyPrice ?? "…")
        case .monthly: return L("pass.month.price").replacingOccurrences(of: "€3.99", with: monthlyPrice ?? "…")
        }
    }

    private func trial(_ text: String) -> String {
        text.replacingOccurrences(of: "7 days", with: trialPeriod ?? "7 days")
    }

    private var noteText: String {
        let price = chosenPrice ?? "…"
        if hasTrial { return trial(L("pass.year.note")).replacingOccurrences(of: "€19.99", with: price) }
        if chosen == .yearly {
            return L("pass.month.note").replacingOccurrences(of: "€3.99", with: price)
                .replacingOccurrences(of: "a month", with: "a year")
        }
        return L("pass.month.note").replacingOccurrences(of: "€3.99", with: price)
    }

    private var ctaText: String {
        hasTrial ? trial(L("pass.cta.trial")) : L("pass.cta.month")
    }

    private var legalText: String {
        let price = chosenPrice ?? "…"
        if hasTrial { return trial(L("pass.legal.year")).replacingOccurrences(of: "€19.99", with: price) }
        if chosen == .yearly {
            return L("pass.legal.month").replacingOccurrences(of: "€3.99", with: price)
                .replacingOccurrences(of: "every month", with: "every year")
                .replacingOccurrences(of: "the month ends", with: "the year ends")
        }
        return L("pass.legal.month").replacingOccurrences(of: "€3.99", with: price)
    }
}

#Preview("Pass, trial") {
    PassScreen(
        yearlyPrice: "€19.99", monthlyPrice: "€3.99", trialPeriod: "7 days", savePercent: 58, removeAdsPrice: "€7.99",
        onSubscribe: { _ in }, onRemoveAds: {}, onRestore: {}, onTerms: {}, onPrivacy: {}, onClose: {}
    )
}

#Preview("Pass, no trial, monthly") {
    PassScreen(
        yearlyPrice: "$19.99", monthlyPrice: "$3.99", trialPeriod: nil, savePercent: 58, removeAdsPrice: nil,
        initialPlan: .monthly,
        onSubscribe: { _ in }, onRemoveAds: {}, onRestore: {}, onTerms: {}, onPrivacy: {}, onClose: {}
    )
}

#Preview("Pass, loading") {
    PassScreen(
        yearlyPrice: nil, monthlyPrice: nil, trialPeriod: nil,
        onSubscribe: { _ in }, onRemoveAds: {}, onRestore: {}, onTerms: {}, onPrivacy: {}, onClose: {}
    )
}

#Preview("Pass, active") {
    PassScreen(
        yearlyPrice: "€19.99", monthlyPrice: "€3.99", trialPeriod: nil, isActive: true,
        onSubscribe: { _ in }, onRemoveAds: {}, onRestore: {}, onTerms: {}, onPrivacy: {}, onClose: {}
    )
}
