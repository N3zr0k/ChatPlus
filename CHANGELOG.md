# Changelog

## 0.1.32-alpha.1
- Mouse over a player name in any chat shows a tooltip for friends (status, character, zone, note, broadcast) and guild members (rank, level, class, zone or last online, note, officer note if allowed); other players get none. Option under Links, on by default.

## 0.1.31-alpha.1
- Own Battle.net whispers in the Chat+ window show your Battle.net account name (without #number) instead of the character name.

## 0.1.30-alpha.1
- Minimap icon 3 px smaller (15 px) so the logo sits inside the round border.
- The Chat+ entry in the AddOns list of the settings window shows the logo.

## 0.1.29-alpha.1
- New Chat+ logo (speech bubble with a blue plus) in the addon list, on the minimap button, in the addon compartment, on the minimized window icon, in the broker tooltip and in the options.

## 0.1.28-alpha.1
- Option "Minimize in combat" (off by default): the Chat+ window minimizes when combat starts and opens again afterwards (can be turned off); a window minimized by hand stays minimized.

## 0.1.27-alpha.1
- The minimized Chat+ window stays minimized after a reload or relog; window place and size are kept account-wide (Blizzard keeps them per character), the icon keeps its place.

## 0.1.26-alpha.1
- Minimized Chat+ window shows an action button style icon instead of Blizzard's bar: it pulses while whispers are unread, a red badge shows the count; left-click opens, right-click replies to the last whisper, shift-right-click opens the options, drag moves it.
- While minimized, new whispers show in a small popup next to the icon that fades in and out; it stays while the mouse is over it, left-click opens that chat, right-click replies.
- Option "Minimize the window automatically after" (off default, 30 sec to 10 min without use) and an option to turn the popup off.
- Option "Keep chats that are not pinned" (10, 20 default, 30, 50, 100): the oldest read chats above it are deleted at login and when it changes, with a note on memory and loading time.

## 0.1.25-alpha.1
- Arrow buttons around the switch slot ("All  < Chat >") page through the chats that are not pinned, newest conversation first, wrapping around at both ends.

## 0.1.24-alpha.1
- An own whisper to someone other than the open person switches the Chat+ window to that person; a scrolled-up window jumps to the newest line.
- Fixed: whispers and Battle.net whispers still showed in the general chat on other characters; they are now switched off there at every login while the Chat+ window is on.

## 0.1.23-alpha.1
- The friend tooltip on a tab shows the faction icon in front of the character (Blizzard's friend list icons).
- Character whispers check the faction again (confirmed in Forever): a Battle.net friend playing the other faction gets no character entry, and a character whisper explains why.
- Fixed: whispering a character from the right-click menu (and from name links) failed for names with a space; the whisper target is set directly instead of parsing "/w Name".

## 0.1.22-alpha.1
- Own Battle.net lines use no class colors: both names stay in the Battle.net whisper color.
- Own lines always show the character that wrote them; lines without a recorded writer show "To Target:" instead of the logged-in character. Folding old per-character histories keeps the writer.

## 0.1.21-alpha.1
- Own lines in the Chat+ window read "<source icon> Me to Target: message  time": own character and target in their class colors; the own character is stored with each line.

## 0.1.20-alpha.1
- Fixed: "Show message" on a censored whisper did nothing in the Chat+ window; the real text now replaces the notice there and in the stored history.

## 0.1.19-alpha.1
- Whisper history is stored account-wide (one conversation per person for all characters); per-character histories of older versions are merged at login.
- The chat symbol next to the tabs opens the options: right-click directly, or "Options" at the end of its menu.

## 0.1.18-alpha.1
- Right-click on the switch slot tab offers "Pin as favorite" for the person shown there.

## 0.1.17-alpha.1
- Fixed: after login the whisper history was replayed into the general chat when whispers only show in the Chat+ window.
- The switch icon sits 5 px lower.

## 0.1.16-alpha.1
- The switch icon next to the tabs is now about as tall as a tab (30 px instead of 18 px).
- Search and copy buttons moved out of the chat into Blizzard's button column next to the frame, below the minimize button.
- Switching to a person's tab no longer opens a whisper; the next Enter whispers that person, "All" restores the previous chat type.
- The favorite sound is picked from a dropdown (Blizzard's menu dropdown) with a "Play" button next to it; ten Blizzard sounds to choose from.

## 0.1.15-alpha.1
- Own sound for new whispers from a favorite (Blizzard sound kits: Battle.net toast, whisper, ready check, raid warning; preview when picked; off while that tab is open; can be turned off).
- A "New messages" line before the first unread whisper when a person's tab is opened; it is removed after 30 seconds.
- History retention: always, 30, 90, 180 days or 1 year. Older lines are dropped at login and when the setting changes, for all characters; empty conversations go, favorites stay.

## 0.1.14-alpha.1
- A favorite tab with unread messages glows red all over (red tab and a red pulse) instead of the yellow glow; the unread count stays behind the name.

## 0.1.13-alpha.1
- Chat+ supports WoW Forever only (TOC interface 16001). Forever has no real realms: characters are whispered and matched by name alone, realm, realm ID and faction are no longer checked.
- Fixed: own lines still ended at different places on the right; own lines are now right-justified on the chat line itself instead of being pushed by a measured spacer (spacer kept as fallback).

## 0.1.12-alpha.1
- Clicking a character name in a whisper line whispers the bare name on the own realm (was "Name-Realm", which did not resolve on every realm).

## 0.1.11-alpha.1
- Character names in whisper lines use the class color of that character (stored per line for merged chats).
- Own whispers always start with "To Name:" again: the character (WoW icon, whisper color) or the Battle.net name (Battle.net whisper color).
- Fixed: right-aligned lines ended at different places; text is now measured inside the chat frame (same font object and scale).

## 0.1.10-alpha.1
- Fixed: clicking a character's tab whispered "Name-Realm" even on the own realm; own-realm characters are whispered by name alone.
- Merged chats mark every line with the way it went: WoW icon and character name, or the Battle.net icon; character lines keep the character whisper color.
- Own whispers in the Chat+ window use the configured whisper colors again instead of the class color.
- Fixed: the time of own whispers was sometimes not at the right edge (a nearly full line wrapped again); more room is kept at the edge.

## 0.1.9-alpha.1
- Existing character chats of a favorite Battle.net friend are merged into the friend's tab automatically (at login, when friend data changes, when pinning); the character tab disappears.
- Fixed: merging did not recognize a friend's character when the realm's display name differs from the name in chat; the own realm ID is compared as well.
- Fixed: own Battle.net whispers in the Chat+ window were shown in the Battle.net whisper color (white for some settings) instead of the class color.
- Messenger view in the Chat+ window: every whisper takes at most three quarters of the width (own ones from the right, the others from the left) and wraps after that; incoming whispers are redrawn by Chat+ for this.
- Own right-aligned whispers in the Chat+ window: message in the own class color, time at the end; "To Name:" only on the All tab.
- Right-click menu on a person's tab can delete the chat (with confirmation): stored messages, unread count and favorite place.

## 0.1.8-alpha.1
- Whispers with the character a favorite Battle.net friend is playing go into that friend's conversation instead of a new one.
- Character whisper to a friend on the own realm uses the bare name (the realm built from the display name did not always resolve).
- Own whispers are right-aligned in the Chat+ window (live and in the history; option, on by default).
- Fixed: the tab menu offered a character whisper to friends playing another game version or realm group, other region or faction.

## 0.1.7-alpha.1
- Right-click on a person's tab opens a menu: whisper via Battle.net or to the character being played, plus unpin or choose chat.

## 0.1.6-alpha.1
- Clicking a person's tab opens a whisper to them; Battle.net names in the replayed history are clickable like player names.
- The "All" tab no longer marks whispers as read, so unread counts stay behind the names until that person's tab is opened, you reply, or their history is shown.
- Fixed: clicking a tab moved its name up.

## 0.1.5-alpha.1
- Favorite tabs on the right edge rebuilt from the chat tab art without rotation (rounded right corners, open towards the window); all side tabs share the width of the longest name.
- Friend info and click hints in one tooltip.
- Favorite tabs on the right edge blink while they have unread whispers (they only glowed before).
- Fixed: hovering a friend tab tainted the friend list (ADDON_ACTION_FORBIDDEN on SearchFriends); the friend info is now shown in Chat+'s own tooltip lines.

## 0.1.4-alpha.1
- Up to ten favorites; with more than three they always sit as tabs on the right edge of the window.
- Favorite tabs on the right edge use the chat tab art turned a quarter, docked flush to the window; height follows the font, width the name.
- Tabs show only the first name (no realm, BattleTag without number); tooltips keep the full name.
- Friend tabs show the friend list status icon (online, away, busy, offline) on their upper left corner.
- Fixed: the friend tooltip on Chat+ tabs did not show while the friend list was closed.

## 0.1.3-alpha.1
- Chat+ tabs of friends (WoW friend list or Battle.net, also through the played character) show the name in bold (outlined).
- Hovering a friend's tab shows Blizzard's friend tooltip next to the click hints.
- Person tabs show the name in the class color of the character the friend plays now, otherwise the class last seen.

## 0.1.2-alpha.1
- Search and copy icons in the chat frame are grey, yellow on mouseover.
- Chat+ tabs use Blizzard's chat tab art (ChatTabArtTemplate), including the glow for unread whispers.
- Fixed: the Chat+ window stayed docked in the general chat on first start; it is now detached whenever found docked (like BugLab).
- Fixed: on 12.0 the window got the default channels; message groups are set through the frame methods now.
- First start turns off whispers and Battle.net whispers in the general chat (they show in Chat+).

## 0.1.1-alpha.1
- Unread whispers counted per person (kept across logout): count on Chat+ tabs, minimap button, Titan Panel text and tooltip.
- Chat+ window limited to four tabs: All, two pinned favorites (right of the window or above), and a switch slot showing the most unread chat.
- Switch icon with a menu of all people: show, pin/unpin favorite, back to automatic.
- Read when the tab is active and the Chat+ window visible, when you reply, or when you open the person's history.

## 0.1.0-alpha.1
- First version: whisper history per character, shown again in the normal chat frame after login.
- Chat timestamps (Blizzard's own) switchable in the options; date line at midnight and inside the history.
- Search bar above the chat frame (Enter older, Shift+Enter newer match).
- Clickable web addresses; Ctrl+C on hovered links copies address, player or item name.
- Copy view over the chat frame: select a part or everything, then Ctrl+C.
- Whispers stored per conversation partner; history for everyone or one person (/chatplus history [name], clickable people list).
- Own undocked Blizzard chat window "Chat+" with only whispers and Battle.net whispers; tabs "All" plus one per attached person.
- Right-click on a player: Attach to Chat+, Show whisper history.
- Options (overview + General), minimap button, addon compartment, Titan Panel via LibDataBroker.
