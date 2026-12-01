# Yeehaw Patty gameplay revisions
Claude owns the three endings; do not replace ending logic or existing save keys.
## Prototype committed
- Pickle Taunt: timed bonus hit; needs visible taunt animation.
- Slider Stampede: tap parent to split into three fast mini burgers; needs separate box and slider art.
- 99¢ Special: bonus gold.
- Double Bacon: existing two-hit armor with foil-ripped message; needs foil art.
## Remaining implementation backlog
- Transparent individual normal/damaged/defeated PNGs for each enemy; remove all reference-sheet labels and backgrounds. Add distinct facial expressions, flags, foil fragments and box opening animation.
- Random encounters: Health Inspector (temporary weapon confiscation), Karen Stampede (receipts), Flying Fries, Grease Spill, Drive-Thru Disaster, Emotional Support Pickle (protective companion).
- Enemy variants: Fake Vegan (decoy), Refund Burger (returns once), Karen Combo (summons reinforcements), Expired Special (temporary cloud), Emotional Burger (enrages), Wrong Order (reverses on miss), Frozen Patty (ice armor).
- Weapons: Ketch-Up Killer, Mustard Mayhem, Pickle Launcher, cheese minigun; preserve existing weapon IDs and balance.
- Achievements: Well Done (1000 burgers), Beef With Management (final boss), Minimum Wage Survivor (one HP), Shake It Cowgirl (50 unclogs), Employee of the Month (perfect boss), Unpaid Overtime (30 minutes), USDA Unapproved (secret ending), Full Menu (all endings).
- Contextual jokes for repeated pauses, deaths, excessive shaking, long sessions and returning players.
- Outfits: Trailer Park, Corporate, Rodeo, Lunch Lady, Retirement, Undercover Health Inspector, Five-Star General. Earn with Greasy Gold.
- Shareable game-over card: score, burgers, elapsed time, gold, cause of death, funny epitaph; native share sheet.
- Employee handbook: discoveries for enemies, bosses, weapons, events and endings.
- Offline daily challenges: mustard only, 100 burgers without damage, no unclogs, starter weapon boss. Persist date and claimed reward.
- Polish: slow-motion boss finish, splat particles, combos, audio, haptics, rare loot, responsive controls, escalating waves.
- Locations: gas station, county fair, fast-food restaurant.
- Coordinate ending rewards, 0/3 counter and Franchise Wars New Game+ with Claude after ending branch merges.
## Acceptance
Build iOS 16+ simulator with Xcode 26; test on physical iPhone, including motion accessibility fallback, pause/resume, save migration, performance, enemy hitboxes and all ending paths. No network or third-party dependencies. Prototype is not a verified build.
