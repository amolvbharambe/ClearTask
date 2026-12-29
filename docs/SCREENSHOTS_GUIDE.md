# Screenshots Guide (Privacy-Safe)

To add clean screenshots to `README.md` without exposing personal app titles, usernames, or private files:

## Recommended Shots (`docs/screenshots/`)
1. `overview.png` — Main **Overview** showing the `0–100` Health Score ring, metric cards, and live pill.
2. `explain-my-mac.png` — **Explain My Mac** showing *What's Changed?*, *Worst Moments*, and *Safe Restart Checklist*.
3. `diagnostics.png` — **Diagnostics** showing the 6-Step Check, Battery/Storage, or privacy-redacted Report Preview.
4. `amoled-dark.png` — ClearTask switched to **AMOLED Black (`#000000`)** theme.
5. `custom-palette.png` *(optional)* — **Settings → Customize Full Color Palette** showing themes, accent swatches, contrast check, and saved `.json` presets.
6. `storage-drilldown.png` *(optional)* — **Diagnostics → Storage** showing scan completeness, Largest Files, Old Downloads, and Duplicate Candidates (blur any personal filenames!).
7. `user-guide.png` *(optional)* — Version-matched **End-User Guide** opened from **Help → End-User Guide**.

## How to Capture & Redact Safely
1. Press `Cmd + Shift + 4`, press `Space`, and click the ClearTask window (saves a crisp window PNG with shadow).
2. Switch **Export Report → Hide username & home folder path** ON before photographing Diagnostics.
3. Close or blur any personal browser tabs, corporate apps, or file names shown in **Apps & Tasks**.
4. Save the 4 reviewed PNGs into `docs/screenshots/` and uncomment the image block inside `README.md`.
5. Run an offline compliance check before pushing to GitHub.
