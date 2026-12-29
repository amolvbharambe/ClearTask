# Contributing to ClearTask

Thanks for your interest in making macOS easier to understand for everyone!

## Principles
1. **Plain English first:** Every feature, setting, toggle, and action should stay understandable to everyday users (include a `?` help popover in `Sources/HelpCatalog.swift`).
2. **100% offline & zero dependencies:** Pure Swift 5 + SwiftUI + AppKit compiled with Apple's built-in `swiftc` compiler (no third-party packages or cloud SDKs).
3. **Honest measurements:** Never invent temperatures or fake per-app wattage; label estimates clearly.
4. **Safety first:** No automatic RAM purging, auto-killing, or silent startup modifications.

## Before Opening a Pull Request
1. Run the zero-dependency regression test suite:
   ```bash
   bash Tests/run_tests.sh
   ```
2. Build both architectures (`arm64` and `x86_64`):
   ```bash
   bash build.sh
   ```
3. Review [docs/PRIVACY_VERIFICATION.md](docs/PRIVACY_VERIFICATION.md) and confirm zero networking code or personal data leaks (if using `releaseguard audit .`, note that the 5 `eu_gdpr_email_leak` WARNs on Apple Retina `icon_*@2x.png` filenames inside `build.sh` are expected false positives — do not rename `@2x.png`).
4. Do not commit compiled `.app`, `.dmg`, `.zip`, `.DS_Store`, or personal logs/reports.

## Inbound License
By submitting a pull request, you confirm that you have the right to submit the code and agree that it will be licensed under the repository's **MIT License**.
