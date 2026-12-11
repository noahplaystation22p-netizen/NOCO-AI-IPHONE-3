# TIMEPAY – Kurzbefehl-Bausteine

Nach dem Installieren erscheinen diese Aktionen unter **Kurzbefehle → Apps → TIMEPAY**.

| Aktion | Nutzen |
|--------|--------|
| **1 / 2 / 3 / 5 Minute(n) bezahlen** | Feste Beträge, gut für NFC-Automationen |
| **Minuten bezahlen** | Beliebige Minuten als Parameter |
| **Bezahlen und entsperren** | Abbuchung + dein Unlock-Kurzbefehl (z. B. Jomo 1 Min) |
| **Guthaben abfragen** | Zahl zurück, App muss nicht öffnen |
| **Genug Guthaben?** | true/false vor dem Unlock |
| **Guthaben aufstocken** | Nach Aktivitäten Minuten gutschreiben |
| **Heutiger Verbrauch** | Statistik für Automationen |
| **Unlock-Kurzbefehl starten** | Nur Unlock, ohne Abbuchung |

## Typischer NFC-Flow (1 Minute)

1. Automation **NFC** → Run Immediately  
2. **TIMEPAY: Genug Guthaben?** (1 Minute)  
3. **Wenn ja** → **TIMEPAY: Bezahlen und entsperren** (1 Minute)  
   - oder: **1 Minute bezahlen** → **Wenn erfolgreich** → dein Jomo-Unlock-Kurzbefehl  
4. Unlock-Kurzbefehl-Name in TIMEPAY-Einstellungen eintragen  

Standardzahlung in der App ist **1-Minuten-Schritte** (Chips: 1 / 2 / 3 / 5 / 10).
