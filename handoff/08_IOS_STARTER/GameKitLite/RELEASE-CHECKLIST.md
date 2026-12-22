# From Xcode to the App Store

Marks: **[checked]** means read on the official page on 22 December 2026. **[check again]** means it comes from general knowledge and was not looked up; confirm it before you rely on it. This is practical guidance, not legal or tax advice.

## 1. Before the archive

- [ ] All tests pass (Cmd+U). The game was played on a real iPhone, on a small one (SE size) and on the largest one.
- [ ] Config.plist and `GADApplicationIdentifier` hold this game's own IDs, `ForceTestAds` is false. The build script stops the archive if not.
- [ ] The SKAdNetwork list was copied again from Google's page.
- [ ] The example board and all sample texts are gone.
- [ ] Every benefit on the paywall works: no ads, 3 free hints, daily coins, pass skins.
- [ ] Airplane mode: the game starts, plays and never waits for an ad.
- [ ] Bought in the sandbox: each product, Restore after deleting the app, cancelled purchase, trial shown only to new subscribers.
- [ ] Ads: none before level 4, none in a level, none on launch, sound stops during the ad and comes back, close button reachable.
- [ ] Consent: with the test region set to EEA in `ConsentManager.swift` the form appears after level 3, and Settings shows "Privacy choices".
- [ ] Silent switch mutes the game. The player's own music keeps playing.

## 2. Archive and upload

1. Raise `CURRENT_PROJECT_VERSION` for each upload, `MARKETING_VERSION` for each release. Run `xcodegen generate`.
2. Choose "Any iOS Device", Product, Archive, then Distribute App, App Store Connect, Upload.
3. Use Xcode 26.2 or newer: Google's SDK needs it since version 13.4 **[checked]**. Apple also requires a recent iOS SDK for uploads **[check again]**: see developer.apple.com/news/upcoming-requirements.
4. TestFlight: at least 5 people for 3 days. Read the crash reports.
5. In App Store Connect select the build, attach **all in-app purchases and the subscriptions** to the version (the first ones must be reviewed together with an app version **[check again]**), fill in the review notes below, submit.
6. Choose "Manually release" the first time, and later "Phased release" for updates.

**Do not submit all five games on one day.** Same account, same shell, same prices: that invites a spam rejection (4.3). Release one, learn from it, then one every two or three weeks.

## 3. Common reasons for rejection, and how to avoid them

The rule numbers come from Apple's App Review Guidelines. Those also named in MARKET.md were researched; read the others again before submitting **[check again]**.

| Rule | What goes wrong | How we avoid it |
|---|---|---|
| 4.3 Spam, 4.1 Copycats | "Another sort game". Name, icon or screenshots look like a hit | Lead with what is different in the first screenshot and first sentence. Never use another game's name, not even in keywords |
| 2.1 Completeness | A product does not load, a placeholder text, a crash, purchases not attached | Paid Apps Agreement active, products "Ready to Submit", test the TestFlight build on a clean phone |
| 2.1 and 5.1.2 Tracking | App Privacy says "tracking" and the reviewer cannot find Apple's tracking window | The review notes say when it appears (after level 3) |
| 5.1.1 Consent | Pressure before the tracking window, or a reward for "Allow" | No screen before it, no reward, the game works the same after "No" |
| 3.1.2 Subscriptions | Price or renewal terms unclear, trial larger than the price, missing links | The paywall shows price, period, trial, renewal, Terms and Privacy. Also put both links in the App Store description |
| 3.1.1 Purchases | No Restore button | On the paywall and in Settings |
| 2.5.18 Ads | No visible close button, ads that do not fit the age rating | Only Google's own ad formats, `MaxAdContentRating` G for 4+ and PG for 9+. Block sensitive categories in AdMob, Blocking controls |
| 2.3.3 Screenshots | Only marketing pictures | Real game screens with short captions |
| 2.3 Metadata | Prices, "free", "No. 1" or other apps in name or subtitle | Keep them out |
| 1.3 Kids | Looks like a children's app but has tracking ads | Not in the Kids Category, no "for kids" in texts, see section 4 |
| 5.6.1 Ratings | "Rate us for coins" | Only Apple's own window, after a win |
| 4.0 Design | Broken on iPad | Reviewers often run iPhone apps on an iPad. Try it there |

## 4. Age rating questionnaire

What each answer leads to on iOS 26 and later **[checked]**: advertising 4+, infrequent cartoon violence 9+, infrequent horror or fear themes 9+, loot boxes 9+, any alcohol reference 13+, infrequent simulated gambling 13+, unrestricted web access 16+.

| Question | Answer | Note |
|---|---|---|
| Parental controls, age assurance | No | |
| Unrestricted web access | No | Links open in Safari |
| User-generated content, social media, messaging and chat, shared location | No | |
| **Advertising** | **Yes** | |
| Profanity or crude humour | None | Gulp: the frog's burp. If it is loud and frequent, choose Infrequent |
| Horror or fear themes | Boo Jars: **Infrequent**. Others: None | Boo Jars then gets 9+ |
| Alcohol, tobacco, drugs | None | Slurp: draw no wine, beer or sake in the restaurants, or it becomes 13+ |
| Cartoon or fantasy violence | None | A bonk, a puff or an "Ouch" is slapstick. If you doubt, choose Infrequent, which gives 9+ |
| Realistic violence, weapons, sexual content, medical, health topics | None | |
| Gambling, simulated gambling, contests | None | |
| Loot boxes | No | True only if no random reward can be bought. Show what is in every paid item |

Result: Boo Jars 9+, the others 4+. STANDARD.md prefers 9+. App Store Connect lets you choose a higher rating than the calculated one **[check again]**, and for games with tracking ads that is the safer choice for all five. If you do, set `MaxAdContentRating` to PG. Some countries show other numbers.

**Children.** The look is cute, so children will play. Rules on ads for children (COPPA in the US, GDPR in Europe) apply if a game is directed at them. So: no Kids Category, no "kids" in texts, keywords or ad campaigns, and answer truthfully in AdMob that the app is not directed at children. If you ever do want to address children, tracking and personalised ads must go. Ask a lawyer if in doubt.

**Age laws.** Some US states are bringing in age checks for app stores, and Apple offers a Declared Age Range interface for them **[check again]**. See what App Store Connect asks for on the day.

## 5. App Privacy answers (with AdMob, no other analytics)

The data types are those Google lists for its SDK **[checked]**, page "data disclosure", as of SDK 13.12. Google does not say how to answer "linked" and "tracking", so those two columns are my cautious reading: compare them with the Privacy Report from Xcode.

"Do you or your partners collect data?" Yes.

| Data type | Purpose | Linked to the user | Used for tracking |
|---|---|---|---|
| Identifiers: Device ID | Third-party advertising, Analytics | Yes | Yes |
| Usage data: Advertising data | Third-party advertising, Analytics | Yes | Yes |
| Usage data: Product interaction | Third-party advertising, Analytics | Yes | Yes |
| Location: Coarse location (from the IP address) | Third-party advertising, Analytics | Yes | Yes |
| Diagnostics: Performance data | Third-party advertising, Analytics | Yes | No |
| Diagnostics: Crash data | Analytics | No | No |

Not collected by us: name, email, purchases (Apple handles them), contacts, photos, precise location. Coins and progress stay on the phone, or in the player's own iCloud.

The privacy policy must say the same: Google AdMob, the data above, the consent form, how to change the choice (Settings, Privacy choices), and a contact email.

## 6. European Union

**Trader status (Digital Services Act)** **[checked]**. You must decide it yourself in App Store Connect; Apple names income from ads and purchases as a sign that you are a trader. Five games made to earn money: expect the answer to be "trader".

- Where: Business, Agreements, Compliance, Digital Services Act.
- A company shows the address of its D-U-N-S number plus the phone and email you enter. A private person enters an address or P.O. box, a phone and an email.
- **These details are public on the App Store page in all 27 EU countries.** Do not enter a home address or private phone without thinking. A P.O. box is allowed with proof that it is yours.
- Codes are sent to the phone and email, and Apple wants a document showing name and address. Start early, because the check takes time.

**Consent.** In the EEA, the UK and Switzerland, Google requires a certified consent form for ads **[check again]**. UMP is Google's own. It only appears once the message is published in AdMob, Privacy & messaging. Players may refuse; then ads are less personal and earn less, and the game works the same.

**Refunds and VAT.** Apple sells to the player, collects the VAT on purchases and handles refunds **[check again]**. Ad income comes from Google: ask your accountant how to declare it in your country.

## 7. App Store Small Business Program

Apple takes 15% instead of 30% if you earned at most 1 million US dollars in the last calendar year **[check again]**. It is not automatic: enrol at developer.apple.com/app-store/small-business-program after signing the Paid Apps Agreement. Do it before the first sale. It does not affect ad income.

## 8. Review notes template

    Hello,

    GAME_TITLE is an original puzzle game: ONE SENTENCE ON WHAT IS NEW.
    No account or sign-in is needed.

    How to see everything quickly:
    - Tracking request (App Tracking Transparency): it appears once, after finishing level 3
      (about 3 minutes), before any ad is loaded. In the EU, UK and Switzerland Google's consent
      form comes first. If "Allow Apps to Request to Track" is off in iOS Settings, it does not appear.
    - Ads: the first full-screen ad can appear after level 4, always between levels. The banner starts at level 6.
    - Rewarded ads: optional, for example "Watch an ad, keep playing" after a fail.
    - Purchases: Home, "Remove ads" for the subscription and the one-time purchase; Home, "Shop" for coins.
    - Restore purchases: on the "Remove ads" screen and in Settings.
    - Subscribers get: no forced ads, 3 free hints a day, daily coins and pass-only skins.

    The game is for a general audience and is not in the Kids Category.
    There are no loot boxes and no paid random items.

    Contact: NAME, EMAIL, PHONE

Record a one-minute video from the first launch to the tracking window and attach it. It answers the most common question before it is asked.

## 9. After approval

- [ ] Open the store page in an EU country and in the US. Check price, trial text and links.
- [ ] Install from the store. Real ads can take hours to start. Do not tap them.
- [ ] Link the app in AdMob, check that app-ads.txt is found (allow a day).
- [ ] Week 1: watch the crash-free share, how many players come back on day 1 and day 7, ads per player per day, and reviews about ads.
- [ ] If reviews complain about ads, raise `minGapSeconds` in the hosted config first. No update is needed.

## Sources

- developers.google.com/admob/ios/quick-start, /banner, /interstitial, /app-open, /privacy, /privacy/strategies, /privacy/data-disclosure, /3p-skadnetworks
- developers.google.com/ad-manager/mobile-ads-sdk/ios/rel-notes (latest listed: 13.13.0, 16 November 2026)
- developer.apple.com/help/app-store-connect: age ratings values and definitions; Digital Services Act trader requirements
