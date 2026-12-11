# TIMEPAY – Build & Sideload

## Pipeline

1. Push to GitHub (or run **Build iOS IPA** → *Run workflow*).
2. GitHub Actions (`macos-latest`) generates the Xcode project with XcodeGen, builds **unsigned** Release for `iphoneos`, packages two IPAs.
3. Download artifacts:
   - `TIMEPAY-with-nfc.ipa` — includes NFC reader entitlement
   - `TIMEPAY-without-nfc.ipa` — same app, no NFC entitlement
4. Install with **iLoader** on Windows using your free Apple ID.
5. Apps expire after **7 days**; reinstall to refresh. Free accounts are limited to a small number of active sideloaded apps.

CI does **not** store Apple ID secrets. Signing happens only on your PC via iLoader.

## Recommended install order

1. Try **`TIMEPAY-with-nfc.ipa`** first.
2. If resign/install fails (NFC capability / entitlement), install **`TIMEPAY-without-nfc.ipa`** and use Shortcuts NFC (see [SHORTCUTS_JOMO.md](SHORTCUTS_JOMO.md)).
3. Record the outcome in [FEASIBILITY.md](FEASIBILITY.md).

## Local workflow (no Mac required)

```text
git push
→ Actions → download IPA
→ iLoader → Apple ID → install on iPhone
```

## Bundle ID

Default: `com.timepay.app`  
Change in `project.yml` if your sideload tooling needs a unique ID.

## Common failures

| Symptom | Likely cause | What to do |
|---------|--------------|------------|
| iLoader rejects with-nfc IPA / entitlement error | Free Personal Team cannot provision NFC Tag Reading | Use without-nfc IPA + Shortcuts NFC |
| App won’t open after ~7 days | Free provisioning expiry | Re-sign/reinstall with iLoader |
| “Untrusted developer” | Profile not trusted | Settings → General → VPN & Device Management → Trust |
| Build fails at `xcodegen` | Missing `project.yml` or bad paths | Check Actions log; ensure `App/` sources exist |
| Build fails at `xcodebuild` | Swift compile error | Open log; fix source; re-run workflow |
| NFC button does nothing / “not available” | without-nfc build or runtime gate | Expected; use Shortcuts path |
| Double debit on tap | Debounce misconfigured or two triggers (Core + Shortcuts) | Disable Shortcuts automation while testing Core NFC, or vice versa |

## Entitlements

- `entitlements/TIMEPAY.nfc.entitlements` — NDEF reader formats
- `entitlements/TIMEPAY.nonfc.entitlements` — empty capability set (no Family Controls, no NFC)

Never add Family Controls entitlements to this project under free signing.
