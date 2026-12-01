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

## Additional 10/10 design backlog (not implemented)
- Receipt of Shame: shareable native receipt with burgers destroyed, misses, pickles disrespected, complaints, fictional emotional damage, gold, termination reason and decorative barcode.
- Rare events: UFO Abduction, Burger Funeral, The Snitch, Employee Walkout, Food Fight, Golden Bun (500 gold, balance in testing), The Intern, Witness Protection. Telegraph effects and avoid unfair unavoidable damage.
- Secret bosses: Burger Cartel (bodyguards), Drive-Thru Demon (orders and receipt attacks), FDA Violation (damage-triggered mutation phases).
- Alvie contextual dialogue: misses, kill streaks, rare enemies, expensive purchases, near-death and occasional emergency power-ups. Rate-limit dialogue and avoid repetition.
- Broken Vending Machine: gameplay-earned tokens only, random cosmetic rewards, collectibles or temporary bonuses; no real-money or paid random rewards.
- Shift modifiers: Black Friday (double spawns), Understaffed (one life), Budget Cuts (starter weapon), Extra Greasy (faster enemies), No Refunds (no healing), Employee Appreciation Day (double gold), OSHA Nightmare (environment hazards). Balance rewards and track scores separately where needed.
- Interactive environments: shoot cacti, windows, signs, tumbleweeds, condiment barrels and abandoned vehicles for hidden coins, chain reactions and collectibles.
- Corporate conspiracy collectibles: confidential memos, failed experiments, complaints, ingredient lists, missing employee posters and classified pickle research. Coordinate lore with Claude's endings; do not modify ending logic.
- Never-Ending Shift: unlock after story completion; endless escalating waves, randomized bosses and separate personal high scores.
- Original or appropriately licensed audio: ketchup shots, foil ripping, pickle squeaks, cash register crits, order bell boss cue, distorted drive-thru announcements, Western music and fast-food jingles.
- Accessibility: adjustable screen shake, reduced flashing, independent sound/music controls, tap alternative to physical shaking; persist preferences.
### Suggested priority
1. Receipt of Shame and native sharing.
2. Rare events.
3. Alvie dialogue.
4. Shift modifiers.
5. Interactive environments.
Keep all features offline and compatible with portrait iOS 16+. Validate core gameplay before expanding scope; preserve existing saves and coordinate with the endings branch.
