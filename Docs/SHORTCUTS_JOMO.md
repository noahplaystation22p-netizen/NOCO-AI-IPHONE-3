# TIMEPAY ↔ Jomo — so baust du es

## Aufbau (zwei Kurzbefehle, klar getrennt)

| Was | Rolle |
|-----|--------|
| **TIMEPAY: 1 Minute bezahlen** | Wird von der **NFC-Automation** gestartet |
| **Dein Jomo-Kurzbefehl** (z. B. „1 Minute Unlock“) | Wird von TIMEPAY **nach Face ID** gestartet |

`TIMEPAY-Unlock` ist **kein** fertiger Kurzbefehl — den Namen musst du selbst setzen.

## Schritt für Schritt

### 1. Jomo-Kurzbefehl
In **Kurzbefehle** deinen Befehl mit **Jomo → Unlock Rule** (1 Minute) öffnen.  
Oben den **exakten Namen** merken/kopieren.

### 2. In TIMEPAY verknüpfen
**Konto** → Feld „Dein Jomo- / Unlock-Kurzbefehl“ → Namen einfügen → **Testen**.  
Wenn Shortcuts „existiert nicht“ sagt: Name falsch geschrieben.

### 3. NFC-Automation
1. Automation → **NFC** → Sofort ausführen  
2. Aktion: **TIMEPAY: 1 Minute bezahlen**  
3. **Nicht** den Jomo-Befehl in die Automation legen

### 4. Nutzen
Tag scannen → Animation → **2× Lauter** → Face ID → grüner Haken + Sound → Jomo läuft.
