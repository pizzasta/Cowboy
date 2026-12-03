# Yeehaw Patty: web playtest

This is a browser test build. The real game ships on the App Store and Google Play.

- **Play:** https://yeehaw-patty-playtest-git-web-playtest-pizzasta133.vercel.app/
- **Jump to a scene:** add `/playtest.html` to that address.
- **Deploys:** Vercel project `yeehaw-patty-playtest` builds only this branch.
- **Updates:** every push to `main` is merged in automatically by `sync-web-playtest.yml`.
- **Nothing flows back to `main`:** `web-playtest-guard.yml` blocks it.
- **Saves:** they stay in your browser's local storage. Use a private tab for a fresh save.

## Which build am I playing?

**The one playtest URL:**
https://yeehaw-patty-playtest-git-web-playtest-pizzasta133.vercel.app/playtest.html

It always serves the newest build of the `web-playtest` branch, and that branch only moves after a build has been checked.

Two other links exist but should **not** be used for playtesting:
- `yeehaw-patty-playtest.vercel.app` is the project's production URL. It only changes when a build is promoted, and was stuck on the very first playtest build (no voices).
- `cowboy-yeehawpattyflutter.vercel.app` is a different project that builds `main`.

**Check the stamp:**
- The playtest menu shows, at the top: version · commit · branch · build time · number of voice clips.
- In the game, Settings shows the same version, commit and build time at the very bottom.
- Quote that line in playtest reports.

**Caching:**
- The HTML, `main.dart.js`, the bootstrap and the manifests are served `no-cache` (see `vercel.json`), so a reload picks up a new build.
- Current Flutter ships a service worker that only unregisters itself, so no stale offline copy can stick around.
- If an old build still shows, open the page in a private tab once.

The build runs `tool/vercel_build.sh`, which passes `YP_COMMIT` / `YP_BUILT` and writes `build_info.json`.
