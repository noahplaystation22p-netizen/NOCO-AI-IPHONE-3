# TIMEPAY – Feasibility

## Environment

- Free Apple Personal Team / sideloading only (no paid Developer Program)
- No local Mac/Xcode; IPA built on GitHub Actions, installed with iLoader
- NTAG215 tags + NFC-capable iPhone

## Definitely possible

- SwiftUI app, local SwiftData ledger, payment animation + sound
- Custom URL scheme `timepay://` and App Intents for Shortcuts
- Local notifications (not remote push)
- Unsigned IPA in CI + resign via iLoader
- Shortcuts NFC automation (tag UID, Run Immediately) without app NFC entitlement
- Real app blocking via **Jomo** Shortcuts actions (`Start Session`, `Stop Session`, `Start Rule`, `Stop Rule`)

## Likely possible (device verification required)

- App Intent success/failure driving a conditional Jomo action in Shortcuts
- Live Activities with `pushType: nil` (no APNs)
- Widgets via App Groups
- Multiple tags → fixed amounts (15 / 30 / 60)

## Must test on device

| Test | Pass criteria |
|------|----------------|
| Install `TIMEPAY-with-nfc.ipa` via iLoader | Installs, or document exact resign error |
| If NFC IPA installs: Core NFC scan of NTAG215 | Reader session starts, UID/NDEF read, pay pipeline runs |
| Install `TIMEPAY-without-nfc.ipa` | Always installable under free signing |
| Shortcuts NFC → Pay Intent → Jomo | Runs without extra confirmation when configured |
| Double-tap debounce | No double debit within ~10s |
| Insufficient balance | Decline UI, no unlock shortcut |

## Not available / do not assume

- Family Controls, ManagedSettings, DeviceActivity (paid program + entitlement)
- Core NFC Tag Reading as a **guaranteed** free-team capability (Apple’s table does not grant it to free accounts)
- Associated Domains / Universal Links, remote push, iCloud, Apple Pay

## Dual NFC conclusion

| Path | Role |
|------|------|
| **Shortcuts NFC** | Guaranteed tap path under free sideload |
| **Core NFC in-app** | Preferred UX when `with-nfc` IPA resigns and runtime allows; otherwise soft-disabled |

Both feed the same payment pipeline. Blocking stays in Jomo; TIMEPAY never claims a system shield it cannot apply.

## Device test log (fill after first install)

- Date:
- iOS version:
- iLoader result (with-nfc):
- iLoader result (without-nfc):
- Core NFC runtime:
- Shortcuts → Pay → Jomo:
