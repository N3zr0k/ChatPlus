# Farbschema

| Rolle | Hex | Verwendung im Addon |
| --- | --- | --- |
| Hauptfarbe | `#8EC5E8` | Addon-Name, Überschriften, Verlaufs-Kopfzeile |
| Akzentfarbe | `#B8DDF2` | Abschnittstitel in den Optionen, Werte im Broker-Tooltip |
| Neutral hell | `#EEF4F8` | Klick-Hinweise (Taste) im Broker-Tooltip |
| Neutral dunkel | `#9AA7B0` | Datumslinie, Zeit im Verlauf, Trennlinien, Fußzeile |
| Schiefer | `#4F6272` | Debug-Präfix |
| Link | `#4FC3F7` | Klickbare Webadressen, „Alle zeigen“-Link |
| Alarm | `#FF1A1A` | Abzeichen mit Ungelesen-Zahl am Symbol des minimierten Fensters |

Die Werte stehen ausschließlich in `ChatPlus/Core/Core.lua` (`palette`) und werden über `ChatPlus.colors` bzw. `ChatPlus:Colorize(text, key)` genutzt.
