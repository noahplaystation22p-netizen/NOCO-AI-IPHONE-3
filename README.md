# TIMEPAY

Personal screen-time wallet with contactless NFC “payment” UX.

## Constraints

- Free Apple Personal Team / sideload (iLoader)
- Builds on **GitHub Actions** (no local Mac required)
- Real app blocking via **Jomo + Shortcuts** (no Family Controls in this project)
- Dual NFC: Core NFC (`TIMEPAY-with-nfc.ipa`) + Shortcuts NFC fallback (`TIMEPAY-without-nfc.ipa`)

## Docs

- [Docs/FEASIBILITY.md](Docs/FEASIBILITY.md)
- [Docs/BUILD.md](Docs/BUILD.md)
- [Docs/SHORTCUTS_JOMO.md](Docs/SHORTCUTS_JOMO.md)

## Build

1. Push to GitHub (or run the **Build iOS IPA** workflow).
2. Download both IPA artifacts.
3. Install with iLoader — try **with-nfc** first; on entitlement failure use **without-nfc** + Shortcuts NFC.

## URL scheme

```text
timepay://pay?minutes=15&tag=tag-15&request=unique-id
```
