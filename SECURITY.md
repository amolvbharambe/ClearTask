# Security Policy

## Reporting a Vulnerability
Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report potential issues privately through **GitHub Security Advisories** on this repository once published (under the **Security → Report a vulnerability** tab), or contact the maintainer (`@amolvbharambe`) through GitHub profile channels with:
- Clear steps to reproduce
- macOS version and CPU architecture (`arm64` / `x86_64`)
- Expected vs. actual behavior

## Scope & Security Design
- **100% offline:** ClearTask contains no networking client code, analytics SDKs, cloud accounts, or background updater daemons.
- **Standard-user only:** ClearTask does not require `sudo`/root privileges, privileged helpers, or Full Disk Access.
- **No automatic destructive actions:** No auto-cleaning, auto-killing, or editing of startup `.plist` files.
- **Report privacy redaction:** Exported `HTML`/`TXT`/`JSON` diagnostic reports mask usernames and home folder paths by default and escape HTML output.
- **Supported versions:** Only the latest major release (`v2.0.x`) receives security fixes.
