# Yeehaw Patty: App Store & Art Kit

Copy and paste these straight into App Store Connect and your image generator.

---

## 1. App Store Connect text

| Field | Limit | Paste this |
|---|---|---|
| **App Name** | 30 | `Yeehaw Patty` |
| **Subtitle** | 30 | `Cowgirl vs. Cheeseburger` |
| **Keywords** | 100 | `western,cowboy,burger,shooter,arcade,quickdraw,gunslinger,tap,reflex,food,funny,offline,duel,fries` |
| **Primary Category** | — | Games ▸ Arcade |
| **Secondary Category** | — | Games ▸ Casual |
| **Age Rating** | — | Infrequent/Mild Cartoon or Fantasy Violence. You're shooting food. |

**Keyword rules followed:** commas with no spaces. No words repeated from the name or subtitle, since Apple already indexes those. 98 of 100 characters used.

**Promotional Text** (170 max, editable without a new build):
> The Manager's Special approaches. Fifteen taps. No substitutions. Draw fast, aim true, and whatever you do — do not shoot the salad.

**Description:**
> It's high noon on a dusty desert road, and the cheeseburgers are coming.
>
> YEEHAW PATTY is a deadpan quick-draw arcade game. One stone-faced cowgirl. One revolver. An endless stampede of glistening, hyper-realistic fast food.
>
> TAP TO DRAW
> Tap a burger to blast it into a shower of lettuce, pickles and cheese. One thumb is all you need.
>
> KNOW YOUR ENEMY
> • Classic Cheeseburger: one shot, one splat.
> • Double Bacon Melt: armored. Hit it twice.
> • Golden Curly Fry: fast, rare, worth a fortune.
> • The Soggy Side Salad: DO NOT SHOOT. She has standards.
>
> HIGH NOON
> Land 10 shots in a row and time slows down. Letterbox bars slide in, the desert turns gold, and every hit is worth double.
>
> THE MANAGER'S SPECIAL
> Every 30 seconds a towering Triple-Decker charges down the road. Tap fast or get trampled.
>
> THE GREASY GOLD WEAPON SHOP
> Spend your earnings on the Ketchup Cannon, the Mustard Repeater, or the legendary Golden Spatula (CLANG).
>
> • 100% offline. No accounts, no ads, no tracking.
> • Haptic feedback on every shot and every splat.
> • Built for one-handed play.
>
> She died doing what she loved: refusing to eat a side salad.

**App Privacy:** Data Not Collected.

---

## 2. The look: one style line for every image

To make the joke land, every image must look like the **same expensive movie poster**. Start **every** prompt below with this style line:

> **STYLE:** hyper-realistic cinematic photograph, shot on 85mm film, dramatic golden-hour rim lighting, deep warm shadows, subtle film grain, dusty atmospheric haze, color graded like a gritty Western epic (burnt orange, amber, teal shadows), ultra-detailed textures, completely serious tone, 8k

For every object (everything except the background), **end** the prompt with:

> **isolated on a plain flat white background, centered, whole object fully in frame, no text, no shadow on the ground**

The white background makes Canva's background remover work cleanly.

---

## 3. Prompts for each image

| File name | Prompt (after the STYLE line) |
|---|---|
| `bg_desert_sunset` | Vertical 9:19.5 frame. Empty dirt road running straight away from the camera to a vanishing point on the horizon, about 40% down from the top. Red mesas and saguaro cacti on both sides, a huge setting sun just above the horizon, tumbleweed, drifting dust. Nobody in the shot. Ominous and epic. *(Do not add the "isolated" ending.)* |
| `cowgirl_idle` | Full-body cowgirl gunslinger seen from the front, standing in a wide stance. Weathered brown hat, red shirt, leather vest, jeans, boots. Hand hovering over a holstered revolver. Dead-serious, unblinking stare straight into the camera, like a movie poster. Feet at the bottom of the frame. |
| `cowgirl_shoot` | The same cowgirl, same outfit and stance, with her right arm raised. She is firing a revolver up and to the right of the frame. Small muzzle smoke. Same flat, unimpressed expression. |
| `burger_classic` | Glistening gourmet cheeseburger shot like a luxury fast-food commercial. Sesame bun with a glossy sheen, melted cheddar dripping, crisp lettuce, tomato, juicy char-grilled patty, droplets of grease catching the light. |
| `burger_double_bacon` | Massive double bacon cheeseburger: two thick patties, crispy bacon strips, double melted cheese oozing down the sides, glossy bun. Absurdly heroic, commercial-perfect. |
| `golden_curly_fry` | One perfect golden curly fry spiral, glowing and crispy, lit like a precious jewel, with sparkles of salt. |
| `hazard_soggy_salad` | Sad, limp Caesar salad inside a cheap fogged-up plastic clamshell container. Wilted romaine, exactly three croutons, condensation on the lid. Lit dramatically, like it's the saddest object on earth. |
| `boss_triple_decker` | Colossal triple-decker cheeseburger towering like a monster: three patties, bacon, cheese avalanche, a toothpick with a tiny red flag on top. Shot from a low angle so it looks menacing and enormous. |
| `splat_ketchup` | Top-down view of a dramatic ketchup splatter, glossy, with droplets flying out. |
| `splat_mustard` | Top-down view of a dramatic bright yellow mustard splatter, glossy, with droplets. |
| `flying_pickle` | One round pickle chip, crinkle-cut, glistening, sharp focus. |
| `flying_lettuce` | One torn piece of crisp green lettuce, with water droplets. |
| `flying_cheese` *(optional)* | One small torn shard of melted orange cheddar. |
| `icon_cowboy_hat` *(optional)* | One small brown leather cowboy hat, seen from the front. |
| **App icon** (1024×1024) | Close-up of the serious cowgirl's face under her hat, holding a glistening cheeseburger like a revolver, against a burning sunset. Square, bold, readable at small sizes, no text. *(No "isolated" ending, and no transparency: Apple rejects icons with alpha.)* |

**Tips for consistent results**
- Generate the cowgirl first. Then reuse that same image as the reference/"character" image when you generate `cowgirl_shoot`, so she's the same person.
- Make objects at least 1024px on the long side. Bigger is fine, because the game scales them down.
- After removing backgrounds, crop each PNG tight to the object.

---

## 4. Lining up your art in the game

After you add the background and the cowgirl, run the game once and check:

- **Burgers appear above or below the horizon?** Change `horizonFromTop` at the top of `GameScene.swift`. It runs from 0 (top of image) to 1 (bottom). The default is 0.42.
- **Gunshot flash not at her gun?** Change `muzzleOffset`. `x` is measured from her center (0.36 means to the right). `y` runs from her feet (0) to the top of her hat (1).

---

## 5. App Store screenshots

Apple needs at least 3 screenshots at **1320 × 2868** (6.9" iPhone). Take them in the iPhone 17 Pro Max simulator with ⌘S. Good moments to capture:

1. Mid-fight, with burgers coming down the road and a ketchup splat. Caption: **"DRAW FAST."**
2. HIGH NOON, with the gold tint and letterbox bars. Caption: **"HIGH NOON. DOUBLE POINTS."**
3. The boss banner. Caption: **"THE MANAGER'S SPECIAL APPROACHES."**
4. "REALLY? A SALAD?" Caption: **"DO NOT SHOOT THE SALAD."**
5. The game-over card with an epitaph. Caption: **"SHE DIED DOING WHAT SHE LOVED."**
