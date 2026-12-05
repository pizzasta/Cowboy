# Release checklist: what only the owner can do

Everything here needs your developer accounts, signing keys, money, or a decision only you can make. Everything else is done and in the repository. The exact steps for each item are in `README.md` under "Release builds and store submission".

## Launch order: Android first

Google Play goes first; the App Store follows once Android is stable.

1. **Start the Google Play account now.** Identity verification takes a few days. A new *personal* account must then run a closed test with at least 12 testers for 14 days in a row before Production unlocks; an *organization* account (your LLC, with a D-U-N-S number) skips that. Either way, start early: it is the longest wait in the whole release.
2. **Recruit the 12 testers** (friends, family, a Discord) while the account is verified. They need a Google account and must stay opted in for all 14 days.
3. **Internal test → closed test → Production.** Use the 14 days for the real-device checks below on two or three different Android phones, including one older or cheaper phone.
4. **Then Apple.** The iOS build is already set up in CI. Fixes found on Android carry straight over.

## Legal (before the first upload)

- [ ] Work through `docs/LEGAL_COMPLIANCE.md`: a lawyer's read, an LLC, art provenance, a trademark search, and a support page with an accessibility contact.

## Decisions (before the first upload; they're permanent)

- [ ] **Bundle and application ID.** Keep `com.yeehawpatty.game` on both stores, or change it now. It can never change after the first upload.
- [ ] **iPhone only.** iPad is currently off (`TARGETED_DEVICE_FAMILY = 1`). Turning it on later means adding iPad screenshots, and testing on an iPad.
- [ ] **Minimum OS versions.** iOS 16.0 and Android 7.0 (API 24) are set now.
- [ ] **Age-rating answers.** Choose mild or frequent cartoon violence; `store/listing.md` explains the trade-off.
- [ ] **Play target audience.** 13+ is recommended. Choosing under 13 brings in the Families policy.

## Apple (App Store)

- [ ] **Apple Developer Program membership** ($99 a year), active.
- [ ] **Register the bundle ID** `com.yeehawpatty.game` at developer.apple.com → Certificates, IDs & Profiles → Identifiers.
- [ ] **Create the app in App Store Connect:** name *Yeehaw Patty*, primary language English (U.S.), and the bundle ID above.
- [ ] **Sign and upload.** Open the CI archive (or build on your Mac) in Xcode 26, then Organizer → Distribute App → App Store Connect. Xcode creates the distribution certificate for your team.
- [ ] **Fill in the version page** from `store/listing.md`: subtitle, promotional text, description, keywords, support URL, release notes and screenshots (`store/screenshots/ios/`).
- [ ] **App Privacy:** Data Not Collected.
- [ ] **Age rating** questionnaire.
- [ ] **Privacy policy URL.**
- [ ] **TestFlight:** install the build and play through the device checks below.
- [ ] **Submit for Review.**

## Google (Play Store)

- [ ] **Google Play developer account** (one-time $25), including identity verification.
- [ ] **Create the upload key** (`keytool`, in the README). Back it up in two places.
- [ ] **Add the four `ANDROID_UPLOAD_*` repository secrets.** Re-run *Release builds*, then check that the artifact is called `yeehaw-patty-release-aab`, not the `…DEBUG-SIGNED…` name.
- [ ] **Create the app in the Play Console** and keep Play App Signing on.
- [ ] **Store listing, Data safety, Content rating (IARC), Target audience, Ads ("No") and App access**, all from `store/listing.md`. Use the feature graphic `store/feature_graphic_1024x500.png` and the screenshots in `store/screenshots/android/`.
- [ ] **Upload the AAB** to Internal testing and install it from the tester link.
- [ ] **New personal accounts only:** a closed test with at least 12 testers for 14 days, before Production unlocks.
- [ ] **Promote to Production.**

## Both stores

- [x] **Host the privacy policy.** Live at `https://yeehaw-patty-playtest.vercel.app/privacy-policy.html` (with terms and an accessibility contact at `/legal.html`). Move it to your own domain whenever you like.
- [ ] **Support email** (both stores) and a **support URL** (Apple).
- [ ] **Branch protection.** Under Settings → Branches → `main`, require the *Keep web-playtest out of main* and *Stability and web checks* checks.

## Test on a real device (it can't be done from the cloud)

Do these on at least one iPhone (TestFlight) and one Android phone (internal test):

- [ ] **First launch:** the pickle intro plays, then the title. Linda appears in a corner in Wave 1.
- [ ] **Tap to unclog** works: four taps clear a clog.
- [ ] **Haptics** follow the Phone Jiggle setting.
- [ ] **Audio:**
  - [ ] Music, sound effects and voice sliders each work.
  - [ ] The menu theme plays on the main menu only (in a browser: after the first tap), fades out when a shift starts and back in on returning to the menu, never twice at once, and follows the music slider (0 = silent).
  - [ ] The silent switch mutes the game on iPhone.
  - [ ] Your own music keeps playing alongside the game.
  - [ ] A phone call pauses the game, which resumes cleanly.
- [ ] **Backgrounding:** leaving the app mid-run pauses it.
- [ ] **Android Back** opens Pause.
- [ ] **Saves survive** force-quit and a reboot.
- [ ] **Airplane mode:** everything works.
- [ ] **Layout:** nothing sits under the notch, Dynamic Island or gesture bar.
- [ ] **Share Receipt** opens the share sheet. On iOS, saving the image asks for Photos "add" permission.
- [ ] **Rate the game** shows the system review dialog. It may not appear in TestFlight; that's normal.
- [ ] **Performance:** a long Night Shift stays smooth on an older phone.

## Optional before or after 1.0

- [ ] **Record the voice lines** in `docs/VOICE_RECORDING.md`. Alvie's seven lines need a male voice. Process each one with `python3 tool/audio/process_voice.py <recording> vo_alvie_<line>` (the `vo_alvie_` name picks the Alvie preset) and drop the result into `assets/audio/`. The game plays them automatically once they're there and is complete without them.
