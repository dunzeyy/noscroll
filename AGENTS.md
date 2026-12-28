# NoScroll privacy fork

- Never add a mandatory app account, analytics, usage reporting or remote rule fetching.
- Keep blocking on-device. Preserve the authentication guard.
- Do not commit the private rule-signing key.
- iOS verifies the signature of every bundled rule. Keep the rules and engine copies in sync.
- The iOS release is built using the Build iOS IPA workflow without account credentials or a signing service.
- The default iOS build excludes Snapchat because its mobile web client is unavailable.
- Links to other sites (iOS): the web view shows only the service's domains (from the bundle's `match`) and the sign-in pages of Google, Apple and Facebook (`ServiceLinks` in NoScrollCore, tests `ServiceLinksTests`). Any other main-frame page opens in the in-app Safari sheet (SFSafariViewController), so the app gives no unrestricted web access.
- Sign-in pages: the engine is inert on an auth route and on any page with a password field (`hasPasswordField` in `engine/src/engine.ts`; Facebook serves its login form at "/"). iOS shows one sign on every service: a 44 pt bar under the title, "Sign-in page: NoScroll is paused". A tap explains the pause. The bar goes away when the engine says `ready` on the next page.
- YouTube: the Shorts tab of the current mobile site is `ytm-pivot-bar-item-renderer` with `.pivot-bar-item-tab` and the class `shorts` (bar drawn before the page data) or `pivot-shorts` (bar drawn from the page data). The rule matches both with `[class*='shorts']` (the rule lint reads `.shorts` as a hashed class). It has no link and no aria-label, and it opens `/shorts/` with no video id. `shorts-route` is a route block `^/shorts(/|\?|$)` → `/`, checked on load and on every in-page address change. Fixture: `engine/test/fixtures/youtube-pivot-current.html`. The `youtube-live` job of `ci.yml` runs `probe/probe.spec.ts -g YouTube` in headless WebKit (iPhone profile) against live m.youtube.com with `ios/NoScroll/Resources/noscroll.js` and `rules/youtube.json`.
