# Yeehaw Patty: web playtest

This is a browser test build. The real game ships on the App Store and Google Play.

- **Play:** https://yeehaw-patty-playtest-git-web-playtest-pizzasta133.vercel.app/
- **Jump to a scene:** add `/playtest.html` to that address.
- **Deploys:** Vercel project `yeehaw-patty-playtest` builds only this branch.
- **Updates:** every push to `main` is merged in automatically by `sync-web-playtest.yml`.
- **Nothing flows back to `main`:** `web-playtest-guard.yml` blocks it.
- **Saves:** they stay in your browser's local storage. Use a private tab for a fresh save.
