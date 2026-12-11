# TIMEPAY – Shortcuts & Jomo bridge

App-Sperre läuft über **Jomo**. TIMEPAY bucht Minuten und startet danach deinen Unlock-Kurzbefehl.

## Empfohlener NFC-Flow (1 Minute)

1. **Kurzbefehle → Automation → NFC** → Sofort ausführen  
2. Aktion: **TIMEPAY: 1 Minute bezahlen**  
3. TIMEPAY öffnet Confirm-UI  
4. **Zweimal Lauter** → **Face ID** → Abbuchung + Sound  
5. TIMEPAY startet den Unlock-Kurzbefehl (Name in **Konto**)

Optional davor: **TIMEPAY: Genug Guthaben?** (1 Minute).

### Unlock-Kurzbefehl (Bridge)

Lege einen Kurzbefehl an (z. B. aus  
https://www.icloud.com/shortcuts/024873814f69468c943260ac5374d16a ):

1. Aktion **Jomo → Unlock Rule**
2. Regelnamen exakt eintragen
3. Dauer **1 Minute**

Diesen Namen 1:1 in TIMEPAY → **Konto → Unlock-Kurzbefehl** speichern.

URL-Fallback: `timepay://pay?minutes=1`

## Volume-Tasten

| Geste | Wirkung |
|-------|---------|
| Zweimal **Lauter** | Zahlung bestätigen → Face ID |
| Zweimal **Leiser** | Abbrechen |

Die Abbuchung passiert **erst nach Face ID**, nicht beim NFC-Scan.

## Geräte-Checkliste

- [ ] NFC-Automation läuft sofort
- [ ] Confirm-Animation erscheint
- [ ] Volume↑↑ + Face ID bucht 1 Minute
- [ ] Unlock-Kurzbefehl startet danach
- [ ] Volume↓↓ bricht ab ohne Abbuchung
- [ ] Doppelscan wird per Debounce ignoriert

## Sicherheit

Wer Shortcuts auf dem entsperrten iPhone bedienen kann, kann Jomo auch direkt starten — ok für Selbstkontrolle, nicht für Parental Control.
