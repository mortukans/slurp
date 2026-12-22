# Age rating and App Privacy answers

Prepared for version 1.0 with Google AdMob and no other tracking or analytics service. If you add one, the answers change. This is practical guidance, not legal advice.

## Age rating questions

| Question | Answer | Why |
|---|---|---|
| Parental controls, age assurance | No | |
| Unrestricted web access | No | Links open in Safari |
| User content, messages, social media, location sharing | No | |
| Advertising | **Yes** | AdMob |
| Profanity or crude humour | None | The slurp sound is a food sound |
| Horror or fear themes | None | |
| Alcohol, tobacco, drugs | None | There is no alcohol in the game. Keep it so: one wine bottle in the trattoria would mean 13+ |
| Cartoon or fantasy violence | None | A noodle bumps its head and looks surprised. If you have doubts choose "Infrequent", which gives 9+ |
| Realistic violence, sexual content, medical topics | None | |
| Gambling, simulated gambling, contests | None | |
| Loot boxes | No | Every gift and pack shows its content first |

The calculated result is 4+. We recommend choosing the higher rating **9+** if App Store Connect offers it, because the game shows ads and has tracking for ads. Then set `MaxAdContentRating` in Config.plist to `PG`. With 4+ it must be `G`.

**Not a children's app.** The look is cute, so children will play it. Do not choose the Kids Category, do not write "for kids" anywhere, and tell AdMob that the app is not directed at children.

## App Privacy

"Do you or your partners collect data from this app?" **Yes.**

| Data type | Purpose | Linked to the user | Used for tracking |
|---|---|---|---|
| Identifiers: Device ID | Third-party advertising, Analytics | Yes | Yes |
| Usage Data: Advertising Data | Third-party advertising, Analytics | Yes | Yes |
| Usage Data: Product Interaction | Third-party advertising, Analytics | Yes | Yes |
| Location: Coarse Location (from the IP address) | Third-party advertising, Analytics | Yes | Yes |
| Diagnostics: Performance Data | Third-party advertising, Analytics | Yes | No |
| Diagnostics: Crash Data | Analytics | No | No |

The types follow Google's data page for its ad kit, read on 22 December 2026. Google does not say how to answer "linked" and "tracking", so those columns are a careful reading. Compare them with the Privacy Report that Xcode makes from the archive, and read Google's page again before each release.

Not collected by you: name, email, contacts, photos, exact location, purchase history (Apple handles payments). Levels, coins and settings stay on the phone, or in the player's own iCloud if that is switched on.

If you connect an analytics service to `AnalyticsLogging`, add "Product Interaction, Analytics" for it and name it in the privacy policy.

## European Union
- **Trader status.** Money from ads and purchases usually makes you a trader. Address, phone and email then show on your store page in the EU. Decide early which address you use.
- **Consent.** Publish the message for European regulations in AdMob, Privacy & messaging. Without it there is no form, and ads in Europe may not show.

## Export
"Does your app use encryption?" Only the standard encryption of iOS (https). `ITSAppUsesNonExemptEncryption` is already set to false.
