# Yeehaw Patty — store listing

Everything you need to paste into App Store Connect and the Google Play Console.

## Names

| Field | Text | Limit |
|---|---|---|
| App name | Yeehaw Patty | 30 |
| iOS subtitle | Cowgirl vs. Cheeseburger | 30 (24 used) |
| Google Play short description | She asked for no pickles. Now the Drive-Thru pays. Shake, wipe, and blast. | 80 (74 used) |

## Full description

> She asked for NO pickles. They gave her extra. Now the Drive-Thru pays.
>
> Welcome to Yeehaw Patty, a deadpan Wild West arcade shooter where you dual-wield condiments against waves of rogue fast food, angry customers, and a permanently broken ice cream machine.
>
> WHAT YOU'RE UP AGAINST:
> * Shake to Reload: Your Ketchup Cannon clogged? Physically shake your phone like a stubborn Heinz bottle to get back in the fight (or turn on No-Shake Mode for playing in public).
> * Wipe the Ranch: Pop a Dreaded Ranch Packet and scrub your screen like a windshield wiper before the burgers trample you.
> * Do NOT Shoot the Salad: One tap on a Soggy Side Salad ruins your combo and your Tuesday.
> * Hot Sauce Hallucinations: Shoot a Ghost Pepper for 5x points, psychedelic neon skies, and unhinged banjo solos.
> * Zero Pay-to-Win: Unlock the Mustard Repeater, Golden Spatula, and ridiculous hats purely with Greasy Gold earned in-game.
> * The Death Receipt: Every run ends with a freshly printed fast-food receipt roasting your performance.
>
> Served by Alvie the Cat. 100% offline. No accounts required.

## Graphics

| Asset | File | Size |
|---|---|---|
| App icon (both stores) | `app_icon_1024.png` | 1024 × 1024, no transparency |
| Google Play feature graphic | `feature_graphic_1024x500.png` | 1024 × 500 |
| iPhone 6.9" screenshots | `screenshots/ios/01–05` | 1290 × 2796 |
| Android phone screenshots | `screenshots/android/01–05` | 1080 × 1920 |

Screenshot order and captions:

1. **SHE ASKED FOR NO PICKLES.** (the hook: burgers flying, splats everywhere)
2. **SHAKE YOUR PHONE TO UNCLOG.**
3. **WIPE THE RANCH. DODGE THE SALAD.**
4. **SURVIVE THE DRIVE-THRU BOSSES.**
5. **EARN YOUR DEATH RECEIPT.**

The screenshots are real captures of the game (demo mode, web build), so they match what players get. To re-shoot after art changes: `flutter run --dart-define=YP_DEMO=action` (also `clog`, `ranch`, `customer`, `receipt`).

## Privacy

- **Privacy policy URL:** host `privacy-policy.html` anywhere public and paste its link (see the README for hosting options).
- **App Store privacy label:** Data Not Collected.
- **Google Play Data safety:** No data collected, no data shared.
- **Content rating:** cartoon violence against food. No ads, no in-app purchases, no accounts.
- **Contact email:** both stores require a support email on the listing. Add yours in the store consoles (it is not written into the app or this page).
