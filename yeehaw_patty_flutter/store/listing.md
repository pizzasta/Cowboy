# Yeehaw Patty: store listing

Everything to paste into App Store Connect and the Google Play Console. Character limits are noted. Counts were checked against the text below.

## Names

| Field | Text | Limit |
|---|---|---|
| App name (both stores) | `Yeehaw Patty` | 30 |
| iOS subtitle | `Cowgirl vs. Cheeseburger` | 30 (24 used) |
| Google Play short description | `She asked for no pickles. Now the Drive-Thru pays. Tap, wipe, and blast.` | 80 (72 used) |
| iOS keywords | `western,cowboy,burger,shooter,arcade,quickdraw,gunslinger,tap,reflex,food,funny,offline,cat,fries` | 100 (97 used) |
| Category | Games ▸ Arcade (secondary on iOS: Games ▸ Casual) | |

The keywords are separated by commas with no spaces. They don't repeat words from the name or subtitle, because Apple indexes those already.

## iOS promotional text (170, editable without a new build)

> Ten waves, six endings and a Night Shift that never ends. Tap to unclog, wipe the ranch, and whatever you do, do not shoot the salad.

## Full description (both stores; under 4,000)

> She asked for NO pickles. They gave her extra. Now the Drive-Thru pays.
>
> Yeehaw Patty is a deadpan Wild West arcade shooter. One stone-faced cowgirl. A row of condiment-loaded weapons. Ten waves of rogue fast food coming down a dusty desert road.
>
> TAP TO DRAW
> Tap a burger to blast it into lettuce, pickles and cheese. One thumb is all you need.
>
> WHAT YOU'RE UP AGAINST
> • Tap to Unclog: when your weapon clogs, hammer it like a stubborn ketchup bottle. Four quick taps and you're back in the fight.
> • Wipe the Ranch: a Dreaded Ranch Packet bursts across the screen. Scrub it off like a windshield wiper.
> • Do NOT Shoot the Salad: one tap on a Soggy Side Salad ruins your combo and your Tuesday.
> • Drive-Thru Bosses: the Manager's Special and friends don't go down quietly.
> • Hot Sauce Hallucinations: neon skies, unhinged banjo solos, and 5× points.
>
> THE GREASY GOLD SHOP
> Earn gold in play and spend it on the Ketchup Cannon, the Mustard Repeater, or the legendary Golden Spatula. Each one plays differently. Unlock hats and outfits by pulling off ridiculous feats.
>
> SECRETS ON THE ROAD
> Six endings to find, and more road past the stand for anyone who earns it. Linda from Accounting is looking for 400 gallons of missing ranch. Something in the sky has noticed. Alvie the Cat runs the register, and he has opinions.
>
> THE DEATH RECEIPT
> Every shift ends with a freshly printed fast-food receipt roasting your performance.
>
> FAIR AND OFFLINE
> • No ads. No in-app purchases. No accounts. No tracking.
> • Plays fully offline.
> • Playable without sound: every spoken line is captioned on screen, and warnings show as banners and vibration.
> • Separate music, sound effects and voice volumes, plus haptics, reduced motion and reduced flashing options.
> • Photosensitivity warning: contains flashing lights. Reduced Flashing softens them.
> • Casual, Classic and Outlaw difficulty.
> • Built for one-handed portrait play.

## Release notes: version 1.0.0

> First release. Saddle up.

## Screenshots and graphics

| Asset | File | Size |
|---|---|---|
| App icon (App Store) | `app_icon_1024.png` | 1024 × 1024, no transparency |
| App icon (Google Play) | `app_icon_512.png` | 512 × 512, 32-bit PNG, under 1 MB |
| Google Play feature graphic | `feature_graphic_1024x500.png` | 1024 × 500 |
| iPhone 6.9" screenshots | `screenshots/ios/01–05` | 1290 × 2796 |
| Android phone screenshots | `screenshots/android/01–05` | 1080 × 1920 |

Screenshot order and captions:

1. **SHE ASKED FOR NO PICKLES.** Burgers flying, splats everywhere.
2. **TAP FAST TO UNCLOG.**
3. **WIPE THE RANCH. DODGE THE SALAD.**
4. **SURVIVE THE DRIVE-THRU BOSSES.**
5. **EARN YOUR DEATH RECEIPT.**

These are real captures of the game (December 2026 build), taken in demo mode from the web build. To re-shoot them after art changes, build the web app with `--dart-define=YP_DEMO=url`, open `?demo=action` (and `clog`, `ranch`, `customer`, `receipt`) at 430 × 932 and 360 × 640 with 3× scaling, then frame the captures with `python3 tool/branding/compose_store_screenshots.py <captures folder>`. The `YP_DEMO` define is only for screenshots: CI fails if a store build passes it.

## App Store privacy ("App Privacy" in App Store Connect)

- **Data collection:** answer **No, we do not collect data from this app**. The label then reads **Data Not Collected**.
- **Why that's accurate:**
  - Progress and settings stay in on-device storage (`UserDefaults` / `SharedPreferences`).
  - There's no networking code, no analytics, no ads and no crash-reporting SDK.
  - The battery level is read on the device and never stored or sent. The game uses no motion sensors.
- **Privacy manifest:** `ios/Runner/PrivacyInfo.xcprivacy` declares no tracking and no collected data. Its one required-reason API is UserDefaults (CA92.1, the app's own data).
- **Encryption:** `ITSAppUsesNonExemptEncryption = NO` is already in Info.plist, so there's no export-compliance question per upload.
- **Privacy policy URL:** required by both stores. The playtest site already serves it: `https://yeehaw-patty-playtest.vercel.app/privacy-policy.html` (a copy of `store/privacy-policy.html` in `web/`; a test keeps them identical). A page on your own domain is better long-term.

## Google Play Data safety form

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **No** |
| Is all of the user data collected by your app encrypted in transit? | Not applicable (nothing is collected) |
| Do you provide a way for users to request that their data be deleted? | Not applicable. Saves are local; uninstalling deletes them, as does Settings → Reset All Progress. |

Other Play Console declarations:

| Declaration | Answer |
|---|---|
| Ads | **No, my app does not contain ads** |
| App access | **All functionality is available without special access** |
| Target audience | **13 and older** (recommended). Choosing under-13 groups opts into the Families policy and extra review. The game itself has nothing that fails it, but the cartoon revolver is better rated for 13+ unless you specifically want the kids' category. |
| News app | No |
| Government app | No |
| Financial features | None |
| Health | None |

## Age rating guidance

The owner answers these questionnaires. The answers below describe what is actually in the build.

**What's in the game:**
- The player fires cartoon condiment weapons (a revolver, a ketchup cannon, a mustard repeater and a spatula) at anthropomorphic food. Defeated burgers get X-eyes and fade away.
- No humans or animals can be harmed. Shooting the customer or the salad only costs the player.
- There's no blood or gore. The splats are ketchup and mustard.
- There's no sexual content, profanity, drugs, alcohol, tobacco or gambling with real money.
  - The "gamble" screen only bets in-game gold, which can't be bought.
- There's no user-generated content, chat or web access.

**Apple (App Store Connect → Age Rating):**
- **Cartoon or Fantasy Violence:** answer **Infrequent/Mild**, or **Frequent/Intense** if you'd rather be conservative. Shooting cartoon food is constant, but it's mild.
- **Every other content category:** None.
- **Expected rating:** 9+ (mild) or 13+ (frequent).
- **Simulated gambling:** answer **None**. The in-game gold wager isn't designed to mimic casino gambling. If you're unsure, answering "Infrequent/Mild" is the safe option.
- **Unrestricted web access:** No.
- **Messaging and chat, and user-generated content:** No.
- **Advertising and in-app purchases:** No.

**Google Play (IARC questionnaire):**
- **Category:** Game.
- **Violence:** yes, cartoon or fantasy violence against non-human, non-realistic characters, with no blood.
- **Expected results:** PEGI 7, ESRB Everyone 10+, USK 6.
- **Everything else:** No.

## Contact details

Both stores require a support email, and Apple also wants a support URL. Add yours in the store consoles. They are not written into the app or this page.
