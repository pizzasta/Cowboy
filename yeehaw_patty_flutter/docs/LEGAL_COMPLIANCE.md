# Legal and accessibility checklist

**This is not legal advice.** It is an engineer's review of what is actually in
the build, set against the laws and lawsuits that usually reach small mobile
games in the US. It lowers risk but can't guarantee you won't be sued; anyone
can file a lawsuit. Have a lawyer licensed in your state read this page, the
store listing and the privacy policy once before the first release. An hour of
a lawyer's time is enough.

Last reviewed: December 5, 2026.

## Summary

| Area | Risk | Status |
|---|---|---|
| Deaf and hard-of-hearing access | Low | Every spoken line is captioned. Warnings also show as banners and vibration. Nothing depends on sound alone. |
| Other accessibility (motion, vision, motor) | Low to medium | Settings has Reduced Motion, Reduced Flashing, High Visibility and Casual difficulty. Menus have screen-reader labels and survive 2× system text. The gameplay itself needs sight and quick taps. |
| Seizures (photosensitive epilepsy) | Low | Audited (`docs/PHOTOSENSITIVITY.md`). A warning shows on every launch and in the store listing. |
| Privacy (COPPA, CCPA and other state laws) | Very low | No data is collected, sent or sold. There are no accounts, ads, analytics or network code. |
| App-store age laws (Utah, Texas, Louisiana, California) | Low, but check | See below. These mainly put duties on Apple and Google. |
| Gambling | Very low | The gold wager uses in-game gold only, and gold can't be bought. |
| Intellectual property | **Medium, needs you** | Fonts and voices are licensed, and their licenses ship in the app. **Where the art came from is not recorded anywhere.** See below. |
| Business structure | **Needs you** | Publish under an LLC, not your own name. |

## 1. Accessibility, including deaf and hard-of-hearing players

**The law.** Most US accessibility lawsuits over apps are brought under:
- the ADA (Title III);
- state laws such as California's Unruh Act, which sets statutory damages of $4,000 per violation, and New York's human-rights laws.

Courts disagree on whether an app with no physical store counts as a "place of public accommodation." Plaintiffs' firms mostly sue retailers, restaurants and services rather than games, but no app is immune. Courts and settlements use WCAG 2.1 Level AA as the benchmark.

**What the game does for players who can't hear:**
- Every spoken line is captioned in some form, with no setting to turn on:
  - Alvie's and Patty's lines appear in speech bubbles;
  - announcements appear in the intercom banner;
  - cutscene lines appear on their cards;
  - the Settings voice test prints its line.
- Hazards and events are shown by banners, with haptics where they matter:
  - clog: "CLOGGED! TAP THE GUN 4 TIMES!";
  - ranch on the lens;
  - the angry customer;
  - High Noon;
  - wave starts;
  - the UFO.
- No score, warning or story beat is carried by sound alone.
- Music, sound effects and voices have separate volume controls. The game works fully muted.

**For other disabilities:**
- Reduced Motion, Reduced Flashing and High Visibility settings.
- Casual difficulty.
- Large tap targets.
- Every menu still fits at 2× system text size (covered by `test/small_screen_ui_test.dart`).
- Buttons have screen-reader labels.

**What can't be fixed.** Tapping moving targets needs sight and reasonably quick
hands. The ADA does not require changing what a product fundamentally is. Say so
plainly rather than claiming "fully accessible."

**What you should do:**
1. Put an accessibility contact email on your support page, next to the
   privacy policy. Answer complaints quickly and kindly. Most demand letters
   start with a complaint that went unanswered.
2. Never describe the game as "fully accessible" or "ADA compliant." The
   listing now says only what is true: it is playable without sound, every line
   is captioned, and it has motion and flashing options.

## 2. Seizures

No US law requires a seizure warning for games. Showing one is standard
industry practice and it matters if anyone ever claims negligence.
- The flashing effects were measured frame by frame against the
  photosensitivity guidelines, and they pass (`docs/PHOTOSENSITIVITY.md`).
- A photosensitivity warning now shows:
  - on the loading screen at every launch;
  - on the first-launch intro;
  - in the store description.

## 3. Privacy

The game collects nothing. That rules out most privacy exposure:
- **COPPA** (children under 13): it applies when you collect personal information from children. You don't. Target 13+ in Google Play anyway, as `store/listing.md` recommends.
- **CCPA/CPRA and other state privacy laws**:
  - They have revenue or data-volume thresholds you are unlikely to meet.
  - They regulate personal data, and the game has none.
- **CalOPPA** requires a posted privacy policy from apps that collect personal information. You have one anyway (`store/privacy-policy.html`), and both stores require one.
- **Keep it true.** If you ever add analytics, ads, crash reporting, accounts or leaderboards:
  - update the privacy policy, Apple's privacy label and Google's Data safety form first;
  - talk to the lawyer again.

## 4. App-store age laws

Several states have passed "app store accountability" laws. These include:
- Utah;
- Texas (SB 2420);
- Louisiana;
- California (the Digital Age Assurance Act, AB 1043).

They mostly require app stores to check users' ages and get parental consent for minors. Developers' main duty is to use the age signal Apple or Google provides and respect it. Some of these laws were challenged in court, and their dates and status changed during 2025–2026. **Ask your lawyer which ones are in force when you launch.**

Things that keep this simple for this game:
- no purchases;
- no accounts;
- no chat;
- no data;
- an honest age rating (9+ or 13+ on Apple, Teen or Everyone 10+ on Google).

## 5. Gambling and loot boxes

The Drive-Thru gamble bets in-game gold. Gold can only be earned by playing and
can't be bought or cashed out. Under US state law, gambling needs three
elements: something paid, chance, and a prize of value. With nothing paid and
no prize of real value, this isn't gambling.

**Keep it that way.** Never sell gold, never sell anything that can be gambled,
and never add paid random rewards. Belgium, the Netherlands and some US bills
treat paid loot boxes as gambling.

## 6. Intellectual property

| Asset | Status |
|---|---|
| Fonts: Rye and Courier Prime (SIL Open Font License), Special Elite (Apache 2.0) | Licensed. Their license texts now ship in the app: Settings → Credits & Licenses. |
| Voices: Piper with the LibriTTS-R model (CC BY 4.0) | Licensed. The credit is shown in Settings and on the licenses page, as CC BY requires. |
| Music and sound effects | The menu theme is original (`assets/audio/README.txt`). **Confirm the other tracks' sources too.** |
| **Art (Patty, Alvie, Linda, backdrops, key art)** | **Unknown: nothing in the repository says who made it or under what terms.** |
| Code packages | Listed automatically on the licenses page. |
| Name "Yeehaw Patty" | Not checked. |

**What you should do:**
1. **Art provenance.**
   - **Drawn by you or a hired artist:** keep a signed agreement that assigns you the rights.
   - **Made with an AI image tool:**
     - Keep a record of which tool, and check that its terms allow commercial use.
     - The US Copyright Office won't register purely AI-generated images. Others could copy them, but you can still use them.
     - Don't prompt with living artists' names or with existing characters.
2. **Trademark.**
   - Search "Yeehaw Patty" on USPTO's Trademark Center and in both app stores before launch.
   - Registering the name in class 9 (downloadable games) costs about $350.
3. **Parody of fast food.**
   - The game uses only generic names ("Drive-Thru", "Manager's Special"). There are no real brands, logos or mascots; this review searched for them.
   - Keep it that way.

## 7. Business and liability

- **Form an LLC** and publish under it: the Apple developer account, the Google Play account and the bank account. If someone sues, they sue the company, not your house. Apple requires a D-U-N-S number for an organization account. That is free but takes a few days.
- **Terms of use.**
  - Apple's standard license agreement (EULA) covers iOS.
  - For Google Play, link a short terms page next to the privacy policy. Base it on Apple's standard EULA.
  - Both stores already disclaim most warranties for you.
- **Insurance.** A small general-liability or media-liability policy is cheap peace of mind once the game earns money. Ask the lawyer whether it's worth it at your size.
- **Honest listing.** Everything the store listing claims (no ads, no purchases, offline, captioned) was checked against the build. Re-check after every update. The FTC and state consumer-protection laws treat false listing claims as deceptive.

## Before you submit

- [ ] A lawyer has read this page, `store/listing.md` and `store/privacy-policy.html`.
- [ ] The app is published under an LLC.
- [ ] Art provenance is recorded (artist agreement, or AI tool and its terms).
- [ ] The trademark search for "Yeehaw Patty" is done.
- [ ] A support page is live with the privacy policy, terms and an accessibility contact email.
- [ ] The age-rating questionnaires are answered as in `store/listing.md`.
