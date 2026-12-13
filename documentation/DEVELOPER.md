# Chat+ – Entwickler-Doku

## Aufbau

```
ChatPlus/
  ChatPlus.toc        Metadaten, einzige Quelle für Titel/Version/Autor/Icon; lädt nur ChatPlus.xml
  ChatPlus.xml        Ladeliste: Libs, Locales, Core, Helper, Options, Commands, Module
  Libs.xml            alle Libraries (LibStub, CallbackHandler, LibDataBroker, LibDBIcon)
  Core/
    Core.lua          Addon-Objekt, Locale, Farben, Einstellungen, Zeitstempel-CVar, Events, Nachrichten, Modulsystem, Debug
    Options.lua       Optionen: Hauptseite Chat+ + Unterkategorie Allgemein (Widgets aus Binds)
    Commands.lua      /chatplus, /cp
    Helper/
      Text.lua        URLs verlinken, Escape-Codes entfernen, Datumslinie, Wochentage
      ChatFrames.lua  Chatfenster aufzählen, Nachrichtengruppen, Filter, Nachrichtenpuffer, neue Fenster
  Modules/
    History.lua       Flüstern speichern und im Chat wiedergeben
    DateLine.lua      Datumslinie um Mitternacht und nach dem Verlauf
    Links.lua         URL-Filter, Klick auf eigene Links, Strg+C beim Hovern
    NameTooltip.lua   Tooltip bei Maus über Spielernamen (Freunde, Gilde); Hook OnHyperlinkEnter/Leave, Gildenliste als Cache (veraltet bei GUILD_ROSTER_UPDATE)
    Search.lua        Suchleiste über dem Chatfenster
    Copy.lua          Kopieransicht über dem Chatfenster
    ChatButtons.lua   Such- und Kopier-Button je Chatfenster
    Window.lua        losgelöstes Blizzard-Chatfenster "Chat+" mit eigenen Reitern (Alle + je Person)
    Menu.lua          Rechtsklick-Einträge über Menu.ModifyMenu
    Minimize.lua      Symbol + Popup bei minimiertem Chat+-Fenster, automatisch minimieren
    Broker.lua        LibDataBroker, Minimap, Addon-Compartment
  Locales/            deDE, enUS, frFR
  Media/
    Icon.tga          32x32, Addon-Icon aus der TOC (ChatPlus.icon): Addon-Liste, Minimap, Compartment, Minimier-Symbol
    Logo.tga          128x128, großes Logo (ChatPlus.logo): Optionen-Kopf, Broker-Tooltip
```

Vorlage der TGAs: `documentation/assets/Logo.png` (bereinigt, 512 px) bzw. `Logo-Original.png`.

## Ablauf

1. `ADDON_LOADED` → `ChatPlus:OnInitialize()` lädt `ChatPlus_Settings`/`ChatPlus_History` und ruft `OnInitialize` jedes Moduls (Events, Chatfilter, Optionsseiten).
2. `PLAYER_LOGIN` → `OnEnable` jedes Moduls (Charakter-Schlüssel, Hooks an Chatfenstern, Buttons, Mitternachts-Timer).
3. `PLAYER_ENTERING_WORLD` (Login/Reload) → nach 2 s gibt `History:Show(30)` den Verlauf in alle Fenster mit der Gruppe `WHISPER`/`BN_WHISPER` aus.
4. Ebenfalls nach 2 s sucht oder erstellt `Window` das Fenster „Chat+“ (einmalig: alle Gruppen und Kanäle aus, dann `WHISPER` + `BN_WHISPER`, abgedockt wie bei BugLab) und zeigt den aktiven Reiter.
5. Keine OnUpdate-Schleife: Mitternacht über einen `C_Timer` pro Tag, Strg+C über `MODIFIER_STATE_CHANGED`, nur solange ein Link unter der Maus ist.

## Taint & Secret Values

- **Kein Ersetzen von `AddMessage`.** Die Uhrzeit kommt aus Blizzards CVar `showTimestamps`, URLs über `ChatFrame_AddMessageEventFilter` (bzw. `ChatFrameUtil.AddMessageEventFilter`).
- An Chatfenstern gibt es nur Post-Hooks: `hooksecurefunc(frame, "AddMessage")` (merkt sich die letzte Klartext-Zeile) und `HookScript` für `OnHyperlinkEnter/Leave/Click`.
- Jeder Text aus Events oder `GetMessageInfo` läuft durch `ChatPlus:SafeString()`; geheime Werte gelten als „fehlt“ und werden weder gespeichert, durchsucht noch kopiert. Im Filter wird geheimer Text unverändert durchgereicht.
- Eigene Links nutzen den Typ `addon:ChatPlus:…`, den Blizzards `SetItemRef` ohne Fehler ignoriert.

## Chat+-Fenster

- Blizzard kann an ein losgelöstes Fenster per Code keine Reiter andocken. Die Reiter sind deshalb eigene Buttons über dem Fenster; Umschalten leert das Fenster (`frame:Clear()`) und gibt den Verlauf des Reiters aus.
- Live-Flüstern zeigt Blizzard selbst (Nachrichtengruppen). Ist ein Personen-Reiter aktiv, blendet ein Chatfilter Flüstern anderer Personen **nur in diesem Fenster** aus (Filter bekommen das Fenster als erstes Argument). Unbekannte Absender (geheime Werte) bleiben sichtbar.
- Feste Plätze: `all`, `fav1` … `fav10`, `dyn`. `ChatPlus_Settings.window` hält `favorites` (max. 10, ab 4 seitlich), `slot` (aktiv), `pick` (manuell gewählter Chat für den Wechselplatz) und `favoritesSide`.
- Der Wechselplatz rechnet bei `UnreadChanged` neu (meiste ungelesen, dann neueste Unterhaltung, Favoriten ausgenommen), außer er ist gerade aktiv.
- Das Wechselmenü nutzt `MenuUtil.CreateContextMenu`; ohne diese Schnittstelle erscheint die klickbare Personenliste im Chat.

- Messenger-Ansicht: Flüsterzeilen werden im Chat+-Fenster selbst ausgegeben (`ChatFrames:AddMessengerLines`), bei ¾ der Breite umgebrochen. Eigene Zeilen werden rechtsbündig über die Zeile selbst: die Einträge im `historyBuffer` merkt sich Chat+ (schwache Schlüssel), ein `AddOnDisplayRefreshedCallback` setzt danach je sichtbarer Zeile `SetJustifyH("RIGHT")` bzw. `"LEFT"`. Ohne diese Schnittstelle bleibt der gemessene Spacer (`RightAlign`) als Rückfall.
- Ton bei Favoriten: `ChatPlus.SOUNDS` (SOUNDKIT-Namen mit ID-Fallback), gespielt in `Window:WhisperStored` über `ChatPlus:PlaySound`.
- Linie „Neue Nachrichten“: `History:Show(count, frames, filter, unread)` setzt sie vor die erste ungelesene eingehende Zeile und gibt zurück, ob sie gesetzt wurde. `Window:ScheduleNewLineRemoval` entfernt sie nach 30 s per `C_Timer.NewTimer` und `RemoveMessagesByPredicate` (Fallback: Reiter neu aufbauen).
- Aufbewahrung: `History:Prune()` (Einloggen und Optionswechsel), `history.keepDays` (0 = immer). Anzahl nicht angepinnter Chats: `History:PruneChats()` mit `history.maxChats` (Standard 20); Favoriten und Chats mit Ungelesenem bleiben, `Window` lässt gelöschte Chats über die Nachricht `ChatsPruned` los.
- Minimiert (`Modules/Minimize.lua`): Post-Hooks auf `FCF_MinimizeFrame`, `FCF_MaximizeFrame` und `FCF_Close` (kein Ersatz von Blizzard-Code). Beim Minimieren wird Blizzards `frame.minFrame` versteckt und ein eigener Button (Aktionsknopf-Grafik `UI-Quickslot2`, Abzeichen aus Farbfläche + `TempPortraitAlphaMask`) gezeigt; Puls per Animation (Scale + Alpha, `BOUNCE`), keine OnUpdate. Position in `window.miniPoint`. Zustand `window.minimized` und Fensterplatz `window.framePlace` (links, unten, Breite, Höhe; gespeichert per Post-Hook auf `FCF_SavePositionAndDimensions`, erst nachdem der Platz nach dem Login zurückgesetzt wurde) stellt `Minimize:RestoreState` 2,5 s nach dem Login wieder her. Kampf: `PLAYER_REGEN_DISABLED` minimiert (`window.combatMinimize`), `PLAYER_REGEN_ENABLED` öffnet wieder (`window.combatRestore`), nur wenn Chat+ selbst für den Kampf minimiert hat; Chatfenster sind nicht geschützt, daher keine Kampfsperre. Popup bei `WhisperStored` (eingehend, Fenster minimiert), Haltezeit per `C_Timer.NewTimer`. Automatisch minimieren: einmaliger Timer (`window.autoMinimize` Sekunden, 0 = aus), neu gestartet bei OnShow/OnLeave/OnMouseWheel des Fensters und eigenem Flüstern; beim Ablauf wird bei Maus über Fenster/Reitern oder offener Eingabe verlängert.
- Nur WoW Forever: dort gibt es keine echten Realms. Charaktere werden nur über den Namen verglichen und angeflüstert (`Friends:WhisperName`), Realm und realmID werden nicht geprüft, die Fraktion schon (im Spiel bestätigt: die andere Fraktion bekommt kein Charakter-Flüstern).

## Nachrichtenpuffer

Ob `GetMessageInfo(1)` die neueste oder älteste Zeile ist, ist nicht dokumentiert. `ChatFrames:Messages(frame)` vergleicht die zuletzt hinzugefügte Zeile mit beiden Enden und liefert immer „Schritt 1 = neueste Zeile“ (= Scroll-Offset 0). Suche und Kopieren bauen darauf auf.

## Konventionen

- Keine Lua-Dateien im Addon-Wurzelordner.
- Keine harten Abhängigkeiten; Libraries mit `LibStub(name, true)` optional.
- Clients über vorhandene APIs erkennen (`ChatFrameUtil` vs. alte Globals, `C_CVar` vs. `GetCVar`, `C_BattleNet` vs. `BNGetFriendInfoByID`).
- Neue Texte immer in `deDE`, `enUS` und `frFR`; Debug-Zeilen englisch.
- Lint: `luacheck .` (Konfiguration in `.luacheckrc`).
- Mock-Tests ohne Spiel: `lua5.1 .tests/run.lua` (nicht im Paket).

## Eigenes Modul

Intern (Datei in `Modules/`, Eintrag in `Modules/Modules.xml`):

```lua
local _, ns = ...
local MyModule = ns.ChatPlus:RegisterModule("MyModule")

function MyModule:OnInitialize()
	ns.ChatPlus:RegisterModuleEvent(self, "CHAT_MSG_GUILD", "OnGuild")
	ns.ChatPlus:On("SettingsChanged", self)
end
```

Extern als eigenes Addon (`## Dependencies: ChatPlus` in dessen TOC):

```lua
local MyModule = ChatPlus:RegisterModule("MyAddon")
```

Details zur Schnittstelle: [API.md](API.md).
