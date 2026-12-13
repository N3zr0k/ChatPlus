# Chat+

**Chat+** (Ordner `ChatPlus`) speichert deine Flüsternachrichten, damit du sie auch nach dem Ausloggen noch lesen kannst, und macht den Chat etwas angenehmer: Uhrzeit, Datumslinie, Suche, klickbare Links und einfaches Kopieren. Es gibt kein eigenes Addon-Fenster – alles passiert in Blizzard-Chatfenstern, dazu gehört ein eigenes, losgelöstes Blizzard-Chatfenster **„Chat+“** nur für Flüstern.

> Status: `0.1.30-alpha.1` – erste Version, noch nicht im Spiel getestet.

## Funktionen

### Flüsterverlauf
- Ein- und ausgehende Flüsternachrichten werden **accountweit pro Gesprächspartner** gespeichert (`ChatPlus_History`): jeder deiner Charaktere sieht alle Chats. Verläufe älterer Versionen (pro Charakter) werden beim ersten Login automatisch zusammengeführt, Battle.net-Flüstern optional mit BattleTag.
- Nach Login und `/reload` erscheinen die letzten 30 Nachrichten wieder in jedem Chat-Tab, der Flüstern anzeigt – mit Uhrzeit, Klassenfarbe und klickbarem Spielernamen, wie die Original-Zeilen.
- **Alles** oder **nur eine Person**: Link **[Alle zeigen]** in der Kopfzeile, **[Personen]** für eine klickbare Liste aller Gesprächspartner, `/chatplus history` bzw. `/chatplus history Anna`, Rechtsklick auf einen Spieler → **Flüsterverlauf zeigen**.
- Höchstens 500 Einträge pro Person; die ältesten fallen heraus. In den Optionen kann der Verlauf gelöscht werden.

### Chat+-Fenster
- Beim ersten Start legt Chat+ ein eigenes **Blizzard-Chatfenster „Chat+“** an, losgelöst vom normalen Chat (wie bei BugLab). Darin sind alle Kanäle aus, nur **Flüstern** und **Battle.net-Flüstern** sind aktiv. Im allgemeinen Chat sind Flüstern und Battle.net-Flüstern dafür aus, bei jedem Login und auf jedem Charakter (Blizzard speichert Chat-Einstellungen pro Charakter). Wer sie dort wieder sehen will, schaltet das Chat+-Fenster in den Optionen ab.
- Wird das Fenster angedockt vorgefunden (auch nach dem Login), löst Chat+ es wieder heraus.
- Die Reiter haben dieselbe Optik wie Blizzards Chat-Reiter (gleiche Vorlage), inklusive Leuchten bei ungelesenen Nachrichten.
- Favoriten rechts am Fenster nutzen Blizzards Reitergrafik (abgerundet nach außen, offen zum Fenster) und docken seitlich an; alle sind so breit wie der längste Name.
- Am Reiter steht nur der Vorname (ohne Realm bzw. BattleTag-Nummer), der Tooltip zeigt den vollen Namen.
- Namen stehen in der **Klassenfarbe**: bei Freunden die Klasse, die sie gerade spielen, sonst die zuletzt gesehene.
- **Freunde** (Freundesliste oder Battle.net, auch über den gespielten Charakter) stehen **fett** im Reiter; beim Überfahren zeigt der Tooltip dieselben Angaben wie die Freundesliste (Status, Charakter mit Fraktionssymbol, Gebiet, Notiz, Broadcast).
- Neue Nachricht in einem Reiter, der gerade nicht offen ist: Favoriten **leuchten komplett rot** und pulsieren, die anderen Reiter blinken wie bei Blizzard, bis du sie liest. Hinter dem Namen steht die Zahl der ungelesenen Nachrichten, z. B. „Anna (1)“.
- **Ton bei Favoriten**: Schreibt dir ein Favorit, spielt ein eigener Blizzard-Ton (zehn Blizzard-Töne zur Auswahl in einem Dropdown, daneben ein Knopf „Abspielen“ zum Probehören). Ist sein Reiter gerade offen, bleibt es still. Abschaltbar.
- **Linie „Neue Nachrichten“**: Öffnest du den Reiter einer Person mit Ungelesenem, trennt eine rote Linie das Gelesene vom Neuen. Nach 30 Sekunden verschwindet sie wieder.
- Oben links am Reiter zeigt Blizzards Status-Symbol, ob der Freund online, abwesend, beschäftigt oder offline ist.
- **Reiter**:
  - **Alle** – alle Flüsterunterhaltungen.
  - **Bis zu zehn Favoriten** (★) – angepinnte Personen, standardmäßig als Reiter **rechts am Fenster**. In den Optionen geht auch „über dem Fenster“, aber nur bis drei Favoriten; ab dem vierten wechseln sie automatisch nach rechts.
  - **Wechselplatz** – zeigt automatisch die Person mit den **meisten ungelesenen** Nachrichten. Solange er offen ist, springt er nicht weg.
  - **Pfeile < und >** links und rechts vom Wechselplatz blättern durch alle nicht angepinnten Chats (neuester Chat zuerst; am Ende geht es vorne weiter). Gibt es nur einen solchen Chat, sind die Pfeile ausgegraut.
- Das **Symbol neben dem Wechselplatz** (oder Rechtsklick darauf) öffnet ein Menü mit allen Personen, sortiert nach Ungelesenem: *Hier anzeigen*, *Als Favorit anpinnen* (bei zehn Favoriten wird der älteste ersetzt, das Menü sagt welcher), *Favorit lösen*, *Flüsterverlauf zeigen* und zurück auf *Automatisch*; ganz unten *Optionen*. **Rechtsklick auf das Symbol** öffnet die Chat+-Optionen direkt.
- **Chats zusammenführen**: Flüstert ein Battle.net-Freund, der bei dir Favorit ist, mit seinem Charakter (oder du ihm), landet das im selben Reiter wie sein Battle.net-Chat. Bestehende Charakter-Chats werden automatisch dazugeholt, der Charakter-Reiter verschwindet. Jede Zeile zeigt, welcher Weg es war: WoW-Symbol mit Charaktername oder Battle.net-Symbol.
- **Messenger-Ansicht**: Jede Nachricht nimmt im Chat+-Fenster höchstens drei Viertel der Breite ein und bricht danach um, deine von rechts, die der anderen von links. Dafür zeichnet Chat+ die Flüsterzeilen in diesem Fenster selbst.
- **Eigene Nachrichten rechtsbündig**: Im Chat+-Fenster stehen deine Flüsternachrichten rechts in der eingestellten Flüsterfarbe mit der Uhrzeit am Ende, die der anderen links (abschaltbar). Eigene Zeilen lauten „(Symbol) Dein Name an Ziel: Nachricht  Uhrzeit“: das Symbol zeigt den Weg (WoW-Charakter oder Battle.net), beim Charakter-Flüstern stehen dein Charakter und das Ziel in ihrer Klassenfarbe, bei Battle.net alles in der Battle.net-Farbe (dort gibt es keine Klasse), der Text in der Flüsterfarbe des Wegs. Charakter-Zeilen zeigen den Charakter, mit dem sie geschrieben wurden; Battle.net-Zeilen zeigen deinen Battle.net-Accountnamen ohne #Nummer (wie beim Gegenüber), auch bei älteren Zeilen. Ältere Zeilen, bei denen das nicht gespeichert ist, zeigen nur „An Ziel:“. Nach einer Größenänderung baut sich der Reiter neu auf.
- **Klick auf den Reiter einer Person** zeigt nur den Chat, die Eingabe bleibt zu. Drückst du danach **Enter**, flüsterst du dieser Person (Battle.net-Freunde über Battle.net). Ein Klick auf den Namen im Chat öffnet die Antwort sofort (bei Battle.net-Namen im Verlauf ebenfalls). Der Reiter „Alle“ stellt die vorherige Chatart wieder her.
- **Fenster folgt deinem Flüstern**: Schreibst du jemand anderem als der Person im offenen Reiter (Antworten-Taste, /w, Klick auf einen Namen), wechselt das Chat+-Fenster sofort zu dieser Person, damit deine Nachricht zu sehen ist. Ist das Fenster hochgescrollt, springt es beim eigenen Flüstern ans Ende.
- **Rechtsklick auf den Reiter einer Person** öffnet ein Menü: *Über Battle.net flüstern* oder *An <Charakter> flüstern* (der Charakter, den ein Battle.net-Freund gerade spielt), dazu *Favorit lösen* (Favoriten-Reiter) bzw. *Als Favorit anpinnen* und *Chat wählen* (Wechselplatz) und *Chat löschen* (mit Rückfrage; löscht alle gespeicherten Nachrichten dieser Person).
- **Rechtsklick auf einen Spieler** → *In Chat+ öffnen* oder *Als Chat+-Favorit anpinnen*. Rechtsklick auf einen Favoriten-Reiter löst ihn.
- Ein Klick auf einen Namen in der Personenliste (**[Personen]**) öffnet die Person im Chat+-Fenster.
- Die Reiter sind Chat+-eigene Knöpfe (wie bei BugLab): Blizzard kann an ein losgelöstes Fenster per Code keine echten Reiter andocken.

### Minimiertes Fenster
- Minimierst du das Chat+-Fenster (Blizzards Minimieren-Knopf), erscheint statt Blizzards kleiner Leiste ein **Symbol im Stil eines Aktionsknopfs** (Blizzards Aktionsleisten-Grafik). Es steht dort, wo das Fenster oben links war, und lässt sich **ziehen**; die Position bleibt gespeichert.
- **Bleibt minimiert** über einen Reload oder Neu-Einloggen hinweg. Position und Größe des Fensters merkt sich Chat+ selbst, accountweit (Blizzard speichert sie nur pro Charakter); das Symbol behält seinen Platz.
- Bei ungelesenen Flüsternachrichten **pulsiert** das Symbol und ein **rotes Abzeichen** zeigt die Zahl (ab 1000 „999+“).
- **Linksklick** öffnet das Fenster wieder, **Rechtsklick** antwortet der letzten Person, die dir geschrieben hat, **Umschalt-Rechtsklick** öffnet die Optionen.
- **Nachrichten-Popup**: Kommt bei minimiertem Fenster eine Flüsternachricht, blendet neben dem Symbol ein kleines Fenster mit Name, Uhrzeit und Text ein und nach 6 Sekunden wieder aus. Mit der Maus darüber bleibt es stehen, bis du weggehst. **Linksklick** öffnet den Chat dieser Person, **Rechtsklick** antwortet ihr direkt. In den Optionen abschaltbar.
- **Im Kampf minimieren** (Optionen, Standard aus): Beginnt ein Kampf, minimiert sich das Fenster; nach dem Kampf öffnet es sich wieder (abschaltbar). Hattest du es selbst minimiert, bleibt es zu.
- **Automatisch minimieren** (Optionen, Standard aus): *30 Sek.*, *1*, *2*, *5* oder *10 Min.* ohne Benutzung. Als Benutzung zählen: Maus über dem Fenster oder seinen Reitern, Mausrad im Fenster, eigene Flüsternachricht, Tippen im Chat. Eingehende Nachrichten zählen nicht, die zeigt ja das Symbol.

### Aufbewahrungsdauer
- In den Optionen unter Flüsterverlauf: *Immer*, *30 Tage*, *90 Tage*, *180 Tage* oder *1 Jahr*. Ältere Nachrichten löscht Chat+ beim Einloggen und sofort beim Umstellen. Leere Unterhaltungen verschwinden, Favoriten bleiben angepinnt.
- **Nicht angepinnte Chats behalten**: *10*, *20* (Standard), *30*, *50* oder *100*. Über dieser Zahl löscht Chat+ die ältesten nicht angepinnten Chats beim Einloggen und sofort beim Umstellen. Favoriten und Chats mit ungelesenen Nachrichten bleiben. Mehr Chats brauchen mehr Speicher und können das Laden beim Einloggen verlangsamen.

### Ungelesene Nachrichten
- WoW kennt keinen Gelesen-Status für Chatzeilen; Chat+ zählt selbst mit, pro Person, auch über das Ausloggen hinaus.
- **Als gelesen** gilt: der Reiter der Person ist aktiv und das Chat+-Fenster sichtbar, du antwortest der Person, oder du rufst ihren Verlauf auf. Der Reiter „Alle“ markiert nichts als gelesen, damit die Zahl hinter den Namen stehen bleibt.
- Anzeige: Zahl am Reiter („Anna (3)“, „Alle (5)“), rotes Abzeichen am Symbol des minimierten Fensters, Zahl am Minimap-Symbol, Text in Titan Panel und Zeile im Tooltip.
- Grenze: Liest du nur im normalen Chat, bleibt die Nachricht ungelesen, bis du antwortest oder den Reiter anklickst. Die Reiter sind Chat+-eigene Knöpfe: Blizzard kann an ein losgelöstes Fenster per Code keine echten Reiter andocken.
- Nachrichten, die das Spiel in gesperrten Situationen nur als „geheime“ Werte liefert (z. B. in Begegnungen), können nicht gelesen und daher nicht gespeichert werden.

### Darstellung
- **Uhrzeit** vor jeder Chatzeile: Aus, `12:30` oder `12:30:45`. Chat+ nutzt dafür die Zeitstempel des Spiels (dieselbe Einstellung wie in Blizzards Chat-Optionen) – so muss nichts am Chat selbst umgebaut werden.
- **Datumslinie**: `— — — Sonntag, 08.11.2026 — — —` um Mitternacht und zwischen den Tagen im Verlauf.

### Suche
- Lupe außen in Blizzards Knopfleiste neben dem Chatfenster (unter dem Minimieren-Knopf, ohne Knopfleiste oben rechts im Fenster) öffnet eine Suchleiste direkt über diesem Fenster.
- Treffer werden an den unteren Fensterrand gescrollt, die Anzeige zeigt `3/12`.
- **Enter** = älterer Treffer, **Umschalt+Enter** = neuerer Treffer, Pfeile ebenso, **Esc** schließt und springt wieder ans Ende.

### Links
- Webadressen (`https://…`, `www.…`) werden zu klickbaren Links. Ein Klick zeigt die Adresse markiert in einem kleinen Fenster – WoW kann keinen Browser öffnen.
- **Strg+C beim Hovern**: Maus über einen Link, **Strg** (Mac: Cmd) halten, **C** drücken. Kopiert wird die Adresse, der volle Spielername (`Name-Realm`) oder der Gegenstands-/Zaubername. Ein kleiner Tooltip zeigt, was kopiert wird.
- **Infos zu Namen**: Maus über einen Spielernamen in irgendeinem Chat (Flüstern, Gilde, Gruppe, /sagen …) zeigt einen Tooltip, aber nur bei **Freunden** und **Gildenmitgliedern**. Freunde: Status, Charakter mit Fraktion, Stufe und Klasse, Gebiet, Notiz (Battle.net: Broadcast). Gildenmitglieder: Gilde, Rang, Stufe und Klasse, online mit Gebiet oder „zuletzt online vor …“, öffentliche Notiz und die Offiziersnotiz, wenn du sie sehen darfst. Bei anderen Spielern erscheint nichts. Die Gildenliste kommt vom Server, direkt nach dem Einloggen fehlt sie ein paar Sekunden. Abschaltbar unter Links.

### Kopieren
- Notiz-Symbol direkt unter der Lupe: legt den Text des Fensters als markierbaren Text **über dasselbe Fenster**.
- Mit der Maus einen Teil markieren oder **Alles markieren** klicken, dann **Strg+C**.
- Hintergrund: Chatzeilen lassen sich in WoW nicht markieren und Addons haben keinen Zugriff auf die Zwischenablage. Kopiert wird deshalb immer über ein Textfeld.

## Bedienung

| Zugang | Aktion |
| --- | --- |
| Linksklick Minimap / Addon-Fach / Titan Panel | Optionen |
| Rechtsklick Minimap / Addon-Fach / Titan Panel | Ganzen Flüsterverlauf zeigen |
| `/chatplus` oder `/cp` | Optionen |
| `/chatplus history [Name]` | Ganzen Flüsterverlauf bzw. den mit einer Person zeigen |
| `/chatplus people` | Klickbare Liste aller Gesprächspartner |
| `/chatplus tab Name` | Person im Chat+-Fenster öffnen (Favoriten-Reiter oder Wechselplatz) |
| Rechtsklick auf einen Spieler | In Chat+ öffnen / Als Favorit anpinnen / Flüsterverlauf zeigen |
| `/chatplus minimap` | Minimap-Symbol an/aus |

## Optionen

Blizzard-Optionsfenster → **Chat+** (Übersicht) → **Allgemein**:

- Darstellung: Beschreibungen, Uhrzeit, Datumslinie
- Flüsterverlauf: speichern, Battle.net, Anzeige nach Login, Status, Verlauf zeigen/löschen, Personen auflisten
- Chat+-Fenster: an/aus, Favoriten-Reiter rechts oder oben, Ton bei Favoriten, automatisch und im Kampf minimieren, Nachrichten-Popup bei minimiertem Fenster
- Links: klickbare Webadressen, Strg+C auf Links, Infos zu Namen im Chat
- Buttons im Chatfenster: Suche, Kopieren
- Minimap & Titan Panel
- Entwickler: Debug-Ausgabe (BugLab oder eigener Chat-Tab `ChatPlus_Debug`)

Einstellungen gelten accountweit (`ChatPlus_Settings`), der Verlauf liegt getrennt davon (`ChatPlus_History`).

## Installation

Ordner `ChatPlus` in den Ordner `Interface\AddOns\` der WoW-Forever-Installation kopieren. Chat+ läuft nur in Forever (TOC-Interface 16001); dort gibt es keine echten Realms, Charaktere werden nur über den Namen angeflüstert. An Charaktere der anderen Fraktion kommt Charakter-Flüstern nicht an; Chat+ bietet es dann nicht an und sagt beim Versuch Bescheid (Battle.net geht immer).

## Bekannte Grenzen

- Nicht im Spiel getestet (siehe Status).
- Die Suche findet nur, was im Puffer des Chatfensters steht; ältere Flüsternachrichten zuerst per **[Alle zeigen]** in den Chat holen.
- Die Datumslinie im laufenden Chat erscheint um Mitternacht, nicht beim ersten Login des Tages.
- Die Rechtsklick-Einträge nutzen `Menu.ModifyMenu`; ein Client ohne diese Schnittstelle bekommt keine Einträge (dann `/chatplus tab Name`).
- Battle.net-Namen werden im Kopierfenster als `[Battle.net]` gezeigt, weil das Spiel sie nur geschützt herausgibt.

## Lizenz

MIT, siehe [LICENSE](LICENSE).
