# Security Policy

## Reporting a Vulnerability
Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report potential issues privately through **GitHub Security Advisories** at:
https://github.com/amolvbharambe/ClearTask/security/advisories/new

Include:
- Clear steps to reproduce
- macOS version and CPU architecture (`arm64` / `x86_64`)
- Expected vs. actual behavior

## Response & Reporting Timeline (SLA)
ClearTask is an independent, offline open-source project maintained on a best-effort volunteer basis. Target response timelines for confirmed reports:
- **Initial acknowledgment:** within **24–72 hours**
- **Triage & early warning assessment:** within **24 hours** for critical issues affecting confidentiality/safety
- **Status update / severity note:** within **72 hours** to **7 days**
- **Fix release / final advisory:** target within **14 days** (or coordinated disclosure window up to 30 days for complex fixes)

*Regulatory note for organizational adopters:* ClearTask itself transmits no telemetry and holds no user accounts. Organizations subject to **EU Cyber Resilience Act (EU CRA 24h / 72h / 14d)** or **India CERT-In (6h incident reporting)** obligations remain responsible for their own internal incident reporting timelines when deploying third-party software.

## Scope & Security Design
- **100% offline:** ClearTask contains no networking client code, analytics SDKs, cloud accounts, or background updater daemons.
- **Standard-user only:** ClearTask does not require `sudo`/root privileges, privileged helpers, or Full Disk Access.
- **No automatic destructive actions:** No auto-cleaning, auto-killing, or editing of startup `.plist` files.
- **Report privacy redaction:** Exported `HTML`/`TXT`/`JSON` diagnostic reports mask usernames and home folder paths by default and escape HTML output.
- **Supported versions:** Only the latest release (`v2.5.x`) receives security fixes.
