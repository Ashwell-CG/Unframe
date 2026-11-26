# Phase 1: Environment and APK Inspection

Legend: **VERIFIED** = read directly from the artifact or tool output · **INFERRED** = reasoned from verified facts · **UNKNOWN** = not determinable with the evidence collected.

## 1. Target artefact

| Item | Value | Status |
|---|---|---|
| File | `com.appostrophe.scrl_1.35.2.xapk` (130,664,826 bytes) | VERIFIED |
| Container | XAPK v2: a ZIP holding `manifest.json`, base APK, and 3 config splits | VERIFIED |
| SHA-256 (XAPK) | `8a9899c7b5ee189bdf34bbe45bdd5d37a0197a3dac064eff70c191e3069a7777` | VERIFIED (`sha256sum`) |
| SHA-256 (base APK) | `df851eca2a7710a3f24377ff4c59f7d0048456a9c1f7d7a6005536a793d7e290` | VERIFIED (REA `inspect_apk_signature`) |
| Package | `com.appostrophe.scrl` | VERIFIED (manifest.json, AndroidManifest.xml) |
| App name | SCRL | VERIFIED |
| Version | 1.35.2 (versionCode 310) | VERIFIED |
| minSdk / targetSdk | 32 (Android 12L) / 36 | VERIFIED |
| compileSdk | 37 (codename 17) | VERIFIED (decoded manifest) |
| Splits | `base`, `config.arm64_v8a`, `config.en`, `config.hdpi` | VERIFIED |
| ABI | arm64-v8a only, 33 `.so` files | VERIFIED |

The original XAPK is unmodified. All work runs on copies extracted into `analysis/02-static/xapk/`.

## 2. Signing (base APK)

| Item | Value | Status |
|---|---|---|
| Schemes | v2 + v3 present. v1 absent. v3.1 absent | VERIFIED |
| Signer certificate SHA-256 | `b221b6e51e93fc6125cb3ff7ddf18f596f8f99349086da4e8642bcd3dbdd0364` (same for v2 and v3) | VERIFIED |
| Key rotation lineage | none | VERIFIED |
| Source stamp | present, cert SHA-256 `3257d599a49d2c961a471ca9843f59d341a405884583fc087df4237b733bbd6d` (Google Play source stamp) | VERIFIED (presence) / INFERRED (Play origin) |
| Cryptographic verification | **not performed**: REA reports declared identities only | UNKNOWN (authenticity) |

Evidence: REA `ev_a71ca4f85e91704d7ff8520f1864c338d0f8394bbe1a5cf0634e83915214f9bc` (parent `ev_c0fd8e39…`).

## 3. Declared permissions (selected)

`INTERNET`, `ACCESS_NETWORK_STATE`, `BILLING` / `com.android.vending.BILLING`, `AD_ID`, `ACCESS_ADSERVICES_*`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `FOREGROUND_SERVICE`, `WAKE_LOCK`, `CHECK_LICENSE`, `READ/WRITE_EXTERNAL_STORAGE` (write capped at maxSdk 28). VERIFIED.

The manifest `<queries>` lists root-manager packages (Magisk, SuperSU, …). This is typical of an ad or anti-fraud SDK running root detection. VERIFIED (declaration), INFERRED (purpose).

## 4. Tool availability

| Tool | Before | Action | Version / location |
|---|---|---|---|
| Java | present | none | Oracle JDK 21.0.9 |
| JADX | missing | installed (user-approved) | 1.5.7, `tools/jadx` |
| jadx-headless-mcp (REA bridge) | missing | installed, SHA-256 `6e5eacf5…f75` matches REA's published hash | 0.7.1, `tools/` |
| APKTool | missing | installed (user-approved) | 3.0.3, `tools/apktool.jar` |
| Ghidra | missing | installed (user-approved) | 12.2 PUBLIC, `tools/ghidra_12.2_PUBLIC` |
| Android SDK / ADB / Emulator | missing | installed (user-approved, SDK license accepted with consent) | cmdline-tools 15859902, platform-tools, emulator, `android-34 google_apis_playstore x86_64` |
| REA MCP | present | none | rea-agents 6.10.1 |
| `strings` | missing | replaced with a small Python scanner (scratchpad) | — |

Host: Windows 11, Intel i5-13420H, 16 GB RAM, hypervisor present.
