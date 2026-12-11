# TIMEPAY – Shortcuts & Jomo bridge

Real app blocking is done by **Jomo**. TIMEPAY only decides whether a payment succeeds and returns that result (or opens an unlock shortcut after an in-app Core NFC pay).

## Prerequisites

1. Install **Jomo** and create a blocking rule/template for the apps you want locked (Always-On / schedule template as in Jomo’s docs).
2. Install **Shortcuts**.
3. Install TIMEPAY (`without-nfc` or `with-nfc` IPA).
4. Prefer **blank** NTAG215 tags for Shortcuts automations (UID trigger; avoids system URL banners).

## A. NFC automation → TIMEPAY Pay → Jomo (recommended)

One automation per physical tag / amount (example: 15 minutes).

### 1. Create the personal automation

1. Shortcuts → Automation → New Automation → **NFC**.
2. Scan the tag → name it e.g. `TIMEPAY 15`.
3. Enable **Run Immediately** (disable Ask Before Running).
4. Add actions:

**Action 1 – Run TIMEPAY pay**

- Search for TIMEPAY / **Pay Screen Time** (App Intent).
- Set **Minutes** to `15` (or 30 / 60 for other tags).
- Optionally set **Tag ID** to a stable label (e.g. `tag-15`).
- Turn off **Show When Run** if available.

**Action 2 – If payment succeeded**

- Add **If** using the result from the Pay intent (success / boolean).
- **Then:** Jomo → **Start Session** (or **Stop Session** / unlock flow matching your template).
  - Pick your always-on block template.
  - Set duration to **15** minutes (match the payment), or use template timing as documented by Jomo.
  - Disable Show When Run.
- **Otherwise:** optional notification “Nicht genug Guthaben”.

Repeat for 30- and 60-minute tags with matching amounts.

### 2. URL-scheme fallback (if Intent is missing after install)

Automation action: **Open URLs**

```text
timepay://pay?minutes=15&tag=tag-15&request=nfc-15
```

Dann einen Kurzbefehl anlegen (Name beliebig, z. B. `TIMEPAY-Unlock` oder dein 1‑Minuten-Unlock):

1. Aktion **Jomo → Unlock Rule**
2. Regelnamen exakt eintragen
3. Dauer z. B. **1 Minute** (oder 15/30/60)

Diesen Namen in TIMEPAY unter **Einstellungen → Unlock-Kurzbefehl** eintragen. Nach erfolgreicher Zahlung startet TIMEPAY ihn per `shortcuts://x-callback-url/run-shortcut` (ohne dass du die App manuell öffnen musst).

> Note: Open URL alone cannot branch on balance. Prefer the App Intent + If result flow.

## B. Core NFC path (with-nfc IPA)

1. Open TIMEPAY → NFC → **Scan & Pay** (or Pay tab).
2. Hold the phone to the tag; TIMEPAY runs the shared pay pipeline.
3. On success, TIMEPAY opens `shortcuts://run-shortcut?name=TIMEPAY-Unlock` (configurable).
4. Ensure that shortcut starts the Jomo session with the correct duration—or use separate unlock shortcuts per amount and map them in Settings later.

**Important:** If the same tag also has a Shortcuts NFC automation, both may fire. While testing Core NFC, disable the automation (or rely on TIMEPAY’s 10s debounce).

## C. Soft layer (not a real lock)

Optional: Automation **App Is Opened** → Open TIMEPAY. This is a reminder/redirect only. Document it as soft protection, not a substitute for Jomo.

## Device checklist

- [ ] NFC automation runs immediately without confirmation
- [ ] Pay Intent declines with empty balance; Jomo does not unlock
- [ ] Pay Intent succeeds with balance; Jomo session starts for paid minutes
- [ ] Double tap within 10s does not double-charge
- [ ] Core NFC pay (if IPA allows) triggers unlock shortcut once
- [ ] Jomo re-blocks after session ends

## Security notes

- Anyone who can run Shortcuts on the unlocked phone can bypass TIMEPAY by calling Jomo directly—acceptable for a self-control tool, not for parental enforcement.
- Do not write custom URL schemes onto tags for background tag reading; use Shortcuts UID automations or in-app Core NFC instead.
