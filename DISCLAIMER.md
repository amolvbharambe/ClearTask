# Disclaimer

- **Independent open-source project:** ClearTask is an independent open-source hobby project developed on personal time and hardware. It is **not affiliated with, endorsed by, or representative of Apple Inc. or any employer**.
- **No warranty:** Provided **"AS IS"** without warranty of any kind (see [LICENSE](LICENSE)). Always save your open work before quitting or force-quitting any application.
- **Standard macOS permissions & limits:** Standard non-admin apps cannot terminate `root`-owned or System Integrity Protection (SIP) processes, and Apple Silicon restricts exact per-process GPU percentages for standard apps.
- **Estimates vs. measurements:** App Power Drain is a relative software estimate based on CPU activity and wake-ups (not an exact watt-meter reading). Temperature is reported strictly via Apple's public `ProcessInfo.thermalState` API (`Nominal / Fair / Serious / Critical`).
- **Local builds:** Local unsigned/ad-hoc signed builds may trigger macOS Gatekeeper when copied between Macs (**Right-click → Open** or **System Settings → Privacy & Security → Open Anyway**).
