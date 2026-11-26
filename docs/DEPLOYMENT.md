# Deployment (prepared, nothing deployed)

No public deployment exists. Do not deploy without the owner's approval.

## Web
- Build: `flutter build web --release` (add `--wasm` for Skwasm, which needs cross-origin isolation headers `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp`).
- Output: static files in `build/web`. Any static host works (GitHub Pages, Cloudflare Pages, Netlify, Firebase Hosting). No backend is required.
- Sub-path hosting (for example GitHub Pages): build with `--base-href /Unframe/`.
- Serve with HTTPS, long-cache hashed assets, no-cache for `index.html` and `flutter_service_worker.js`.
- `.github/workflows/deploy-web.yml` builds and uploads the web artifact on manual trigger only. The publish step is intentionally absent.

## Android
- Release signing keys and `key.properties` are never committed. Configure signing locally or in CI secrets when releasing.
- `applicationId` is provisional (`com.unframe.unframe`). Decide the final id before the first Play upload because it cannot change afterwards.

## iOS
- Requires a Mac with Xcode, a bundle id and an Apple developer account. Not verified in this repository.
