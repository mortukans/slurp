# Info.plist keys

XcodeGen writes all of these from `project.yml`. Use this list if you set the project up by hand.

| Key | Value | Why |
|---|---|---|
| GADApplicationIdentifier | The game's AdMob app ID, `ca-app-pub-…~…` | The Google SDK stops the app at launch without it. For testing: `ca-app-pub-3940256099942544~1458002511` |
| NSUserTrackingUsageDescription | "This lets our ad partners show you ads that fit you better. The game works the same either way." | Text in Apple's tracking window. The app crashes on the request without it |
| SKAdNetworkItems | 50 entries, see `Template/project.yml` | Lets advertisers measure installs without tracking, which raises ad prices |
| ITSAppUsesNonExemptEncryption | NO | The app only uses normal https, so App Store Connect stops asking |
| UILaunchScreen, UIColorName | LaunchBackground | Launch colour from the asset catalogue |
| UISupportedInterfaceOrientations | Portrait only | |
| UIStatusBarHidden | YES | |
| CFBundleDisplayName | The name under the icon, about 12 characters | |

Not needed:

- `UIAppFonts`: `FontRegistry.swift` registers the fonts.
- `NSAppTransportSecurity`: leave it out. Everything uses https.
- Notification text: iOS has no key for it.
- Location, camera, photos, contacts: the games never ask.

SKAdNetwork: the list was read from https://developers.google.com/admob/ios/3p-skadnetworks on 22 December 2026 through an automatic reader. Google changes it, so copy it again from the page before each release. If you add other ad networks later (mediation), add their identifiers too.

Capabilities (Signing & Capabilities tab): In-App Purchase. Add iCloud with "Key-value storage" only if `UseCloudSave` is true. Local reminders need no capability.

## Privacy manifest

`PrivacyInfo.xcprivacy` covers this app's own code: it stores settings in UserDefaults (reason CA92.1), collects nothing and does no tracking itself. The Google SDK has its own manifest from version 11.2.0. In Xcode, right-click the archive and choose Generate Privacy Report to see everything together, and compare it with the App Privacy answers. If you add an analytics service, add what it collects.
