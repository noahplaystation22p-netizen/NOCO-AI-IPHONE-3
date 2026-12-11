# TIMEPAY – Kurzbefehl-Bausteine

Nach dem Installieren erscheinen diese Aktionen unter **Kurzbefehle → Apps → TIMEPAY**.

| Aktion | Nutzen |
|--------|--------|
| **1 / 2 / 3 / 5 Minute(n) bezahlen** | Öffnet Confirm-UI (Volume↑↑ → Face ID → Zahlung) |
| **Minuten bezahlen** | Beliebige Minuten als Parameter |
| **Bezahlen und entsperren** | Gleicher Confirm-Flow; Unlock läuft nach Face ID |
| **Guthaben abfragen** | Zahl zurück, App muss nicht öffnen |
| **Genug Guthaben?** | true/false vor dem Flow |
| **Guthaben aufstocken** | Nach Aktivitäten Minuten gutschreiben |
| **Heutiger Verbrauch** | Statistik für Automationen |
| **Unlock-Kurzbefehl starten** | Nur Unlock, ohne Abbuchung |

## NFC → 1 Minute (dein Flow)

1. **Kurzbefehle → Automation → NFC-Tag** → Sofort ausführen  
2. Aktion: **TIMEPAY: 1 Minute bezahlen**  
   (optional davor: **Genug Guthaben?**)  
3. TIMEPAY öffnet die Confirm-Animation  
4. **Zweimal Lauter** = bezahlen · **Zweimal Leiser** = abbrechen  
5. **Face ID** → Abbuchung + Pay-Sound → Unlock-Kurzbefehl  

### Unlock-Bridge

In TIMEPAY → **Konto** den **exakten Namen** deines Unlock-Kurzbefehls eintragen  
(z. B. der Kurzbefehl hinter https://www.icloud.com/shortcuts/024873814f69468c943260ac5374d16a — Name 1:1 kopieren).

URL-Schema alternativ: `timepay://pay?minutes=1`

## Tastatur / Aufstocken

Das Zahlen-Keypad in der App ist für **manuelles Zahlen** und **Aufstocken**.  
NFC startet immer den Volume-Confirm-Flow, nicht das Keypad.
