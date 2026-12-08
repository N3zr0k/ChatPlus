# Chat+ – API

Globales Objekt: `ChatPlus` (auch `ns.ChatPlus` innerhalb des Addons).

## Kern

| Funktion | Beschreibung |
| --- | --- |
| `ChatPlus:RegisterModule(name[, table])` | Registriert ein Modul; `OnInitialize`/`OnEnable` werden nachgeholt, wenn Chat+ schon geladen ist. |
| `ChatPlus:GetModule(name)` | Modul-Tabelle oder `nil`. |
| `ChatPlus:RegisterModuleEvent(module, event[, method])` | Event an eine Modulmethode binden (Standard: Methode mit Eventnamen). |
| `ChatPlus:On(message, module[, method])` / `ChatPlus:Fire(message, ...)` | Interne Nachrichten. |
| `ChatPlus:Print(...)` | Chatausgabe mit Addon-Präfix. |
| `ChatPlus:PlaySound(name)` | Spielt einen Ton aus `ChatPlus.SOUNDS` (SOUNDKIT-Name) im Kanal „Master“; `false` bei unbekanntem Namen. |
| `ChatPlus:Debug(fmt, ...)` | Nur bei aktivem Debug; BugLab oder Tab `ChatPlus_Debug`. |
| `ChatPlus:IsSecret(value)` / `ChatPlus:SafeString(value)` | Prüfung auf geheime Werte; `SafeString` liefert nur benutzbare Strings. |
| `ChatPlus:GetTimeFormat()` / `ChatPlus:SetTimeFormat(fmt)` | Blizzards Chat-Zeitstempel (`"none"`, `"%H:%M "`, `"%H:%M:%S "`). |
| `ChatPlus:Colorize(text, key)` | Färbt mit einer Farbe aus `ChatPlus.colors`. |
| `ChatPlus:OpenOptions()` | Öffnet die Optionen (nicht im Kampf). |

Felder: `name`, `title`, `version`, `author`, `icon` (aus der TOC), `db` (Einstellungen), `historyDB`, `colors`.

## Interne Nachrichten

| Nachricht | Argumente | Wann |
| --- | --- | --- |
| `SettingsChanged` | – | Eine Option wurde geändert. |
| `HistoryChanged` | – | Verlauf gelöscht. |
| `HistoryShown` | `frame`, `lastDayKey` | Verlauf wurde in ein Chatfenster geschrieben. |
| `WhisperStored` | `partnerKey`, `record` | Neue Flüsternachricht gespeichert. |
| `HistoryLineChanged` | `partnerKey` | Eine gespeicherte Zeile wurde geändert (z. B. zensierte Nachricht aufgedeckt, `History:Uncensor(lineID)`). |
| `UnreadChanged` | – | Anzahl ungelesener Nachrichten hat sich geändert. |

## Helfer

`ChatPlus.Text`: `Linkify(text)`, `GetURL(link)`, `Strip(text)`, `LinkDisplay(fullLink)`, `Contains(text, needle)`, `FormatDay(t)`, `DayKey(t)`, `DateLine(t)`.

`ChatPlus.ChatFrames`: `Each(callback)`, `Call(name, ...)`, `ContainsGroup(frame, group)`, `AddMessageEventFilter(event, fn)`, `Messages(frame)` (Iterator, Schritt 1 = neueste Zeile), `OnFrame(callback)`, `WatchNewFrames()`.

`ChatPlus.Friends`: `Find(partnerKey)` (nil oder `{ kind = "wow"|"bnet", index, online, status, classFile }`, status = "online"|"afk"|"dnd"|"offline", classFile = gerade gespielte Klasse), `ClassColor(classFile)`, `AddTooltipLines(tooltip, friend)` (Inhalt wie Blizzards Freundes-Tooltip als eigene Zeilen; Blizzards `FriendsTooltip` wird wegen Taint nicht angefasst), `StatusIcon(friend)` (Blizzards Status-Textur), `WhisperTargets(key)`, `WhisperName(key)`, `Whisper(key[, chatFrame[, via]])` (öffnet die Eingabe), `PrimeWhisper(key)` (nächstes Enter flüstert die Person, öffnet nichts), `ResetPrimedWhisper()` (vorherige Chatart zurück).

## Module

| Modul | Funktionen |
| --- | --- |
| `History` | `GetStore()`, `GetPartner(key)`, `GetPartners()`, `GetEntries([filter])`, `Count()`, `Matches(key, name)`, `ResolvePartner(name[, realm])`, `BattleNetKey(id)`, `DisplayName(key)`, `Show(count[, frames[, filter[, unread]]])` → Linie gesetzt, `Prune()`, `PruneChats()` → gelöschte Schlüssel, `NewMessagesLine()`, `ShowAll()`, `ShowPerson(name)`, `ShowPartners()`, `HandleLink(link)`, `Unread(key)`, `UnreadTotal()`, `MarkRead([key])`, `Clear([key])`, `FormatEntry(record, timeFormat)` |
| `Window` | `GetFrame(create)`, `ActivateSlot(slot)` (`"all"`, `"fav1"`, `"fav2"`, `"dyn"`), `Open(key)` (`nil` = Wechselplatz automatisch), `Pin(key)`, `Unpin(key)`, `IsFavorite(key)`, `ActiveKey()`, `RankedPartners(includeFavorites)`, `SwitchCandidates()`, `StepSwitch(step)` (`1` = nächster/älterer, `-1` = vorheriger Chat), `OpenSwitchMenu(owner)` |
| `Links` | `ShowURL(url)`, `CopyTextFor(link, fullLink)` |
| `Search` | `Open(frame)`, `Close()`, `Toggle(frame)`, `Run(query)` |
| `Copy` | `Open(frame)`, `Close()`, `Toggle(frame)`, `GetFrameText(frame)` |
| `DateLine` | `AddToAllFrames(t)`, `ScheduleMidnight()` |
| `Broker` | `SetMinimapButtonShown(shown)`, `ToggleMinimapButton()` |

## Datenformat `ChatPlus_History`

Accountweit eine Tabelle unter dem Schlüssel `account`, darin pro Gesprächspartner eine Liste (älteste zuerst). Alle Charaktere teilen sie:

```lua
ChatPlus_History.account = {
	["Anna-Blackmoore"] = { c = "MAGE", u = 1,              -- u = ungelesen (eingehend)
		{ t = 1762630000, m = "Hi" },                  -- eingehend
		{ t = 1762630060, m = "Hallo zurück", o = true }, -- ausgehend
	},
	["BN:Freund#1234"] = { bn = true,
		{ t = 1762630100, m = "Na?" },
	},
}
```

`GetEntries()` liefert daraus neue Tabellen `{ t, m, o, p = Partner, c, bn }`, nach Zeit sortiert. Ältere Formate werden beim Login automatisch übernommen: das flache Format der ersten Fassung und die Tabellen pro Charakter (`ChatPlus_History["Name-Realm"]`, bis 0.1.18). Gleiche Gesprächspartner werden dabei nach Zeit zusammengeführt, Ungelesenes addiert.
