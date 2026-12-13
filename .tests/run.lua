-- Mock run outside the game: loads the addon in TOC/XML order against a minimal fake API.
-- Run from the repo root: lua5.1 .tests/run.lua
local ROOT = "ChatPlus/"

local secret = setmetatable({}, { __tostring = function() return "<secret>" end })
date, time = os.date, os.time
function issecretvalue(v) return v == secret end

local function Object(extra)
	local o = extra or {}
	o.scripts, o.hooks, o.events = {}, {}, {}
	return setmetatable(o, { __index = function(_, k)
		-- Widget methods start upper case; lower case keys are fields and stay nil like in the game.
		if type(k) == "string" and k:find("^%l") then return nil end
		return function(self, ...)
			if k == "SetScript" then local name, fn = ...; self.scripts[name] = fn
			elseif k == "HookScript" then local name, fn = ...; self.hooks[name] = self.hooks[name] or {}; table.insert(self.hooks[name], fn)
			elseif k == "RegisterEvent" then self.events[(...)] = true
			elseif k == "UnregisterEvent" then self.events[(...)] = nil
			elseif k == "CreateFontString" then return Object()
			elseif k == "CreateTexture" then return Object({ FlashAnim = false })
			elseif k == "GetFontString" then self.fs = rawget(self, "fs") or Object(); return self.fs
			elseif k == "GetStringWidth" or k == "GetWidth" then return 60
			elseif k == "IsMouseOver" then return false
			elseif k == "GetText" then return rawget(self, "text") or ""
			elseif k == "SetText" then self.text = ...
			elseif k == "IsShown" then return rawget(self, "shown")
			elseif k == "Show" then self.shown = true
			elseif k == "Hide" then self.shown = false
			elseif k == "HasFocus" then return rawget(self, "focus")
			elseif k == "SetFocus" then self.focus = true
			elseif k == "ClearFocus" then self.focus = false
			elseif k == "GetFrameLevel" then return 1
			elseif k == "SetTextColor" then self.color = { ... }
			elseif k == "SetFontObject" then self.font = ...
			elseif k == "SetTexture" then self.texture = ...
			elseif k == "SetShown" then self.shown = (...) and true or false
			elseif k == "CreateAnimationGroup" then return Object()
			elseif k == "CreateAnimation" then return Object()
			elseif k == "SetLooping" then self.looping = ...
			elseif k == "SetWidth" then self.w = ...
			elseif k == "IsPlaying" then return rawget(self, "playing")
			elseif k == "Play" then self.playing = true
			elseif k == "GetTexture" then return rawget(self, "texture")
			elseif k == "SetVertexColor" then self.vertex = { ... }
			elseif k == "Stop" then self.playing = false
			elseif k == "GetFont" then return "Fonts\\FRIZQT__.TTF", 10
			end
		end
	end })
end

local frames = {}
function CreateFrame(_, name, _, template)
	-- Templates are not mocked; the art template's absence exercises the hand-built fallback.
	if template == "ChatTabArtTemplate" then error("no template") end
	local f = Object()
	if name then _G[name] = f end
	frames[#frames + 1] = f
	return f
end

-- Chat frame: index 1 is the newest line, like CircularBuffer.
local function ChatFrame(name)
	local f = Object({ lines = {} })
	f.AddMessage = function(self, text, r, g, b) table.insert(self.lines, 1, text); self.colors = { r, g, b } end
	f.GetNumMessages = function(self) return #self.lines end
	f.GetMessageInfo = function(self, i) return self.lines[i] end
	f.SetScrollOffset = function(self, o) self.offset = o end
	f.ScrollToBottom = function(self) self.offset = 0 end
	f.messageTypeList = name == "ChatFrame1" and { "WHISPER", "SAY" } or {}
	-- 12.0: message groups are ChatFrameMixin methods.
	f.groups = {}
	for _, g in ipairs(f.messageTypeList) do f.groups[g] = true end
	f.isDocked = 1
	f.AddMessageGroup = function(self, g) self.groups[g] = true end
	f.RemoveMessageGroup = function(self, g) self.groups[g] = nil end
	f.RemoveAllMessageGroups = function(self) self.groups = {} end
	f.RemoveAllChannels = function() end
	f.ContainsMessageGroup = function(self, g) return self.groups[g] == true end
	_G[name] = f
	return f
end
NUM_CHAT_WINDOWS = 3
local chat1, chat2, chat3 = ChatFrame("ChatFrame1"), ChatFrame("ChatFrame2"), ChatFrame("ChatFrame3")
COMBATLOG = chat2
DEFAULT_CHAT_FRAME = chat1
UIParent = Object(); GameTooltip = Object(); ChatFontNormal = {}
function hooksecurefunc(a, b, c)
	if type(a) == "table" then local orig = a[b]; a[b] = function(...) local r = orig(...); c(...); return r end
	else local orig = _G[a]; _G[a] = function(...) local r = orig(...); b(...); return r end end
end
local filters = {}
-- Several filters per event, called like Blizzard does: any true hides the line.
local filterList = {}
function ChatFrame_AddMessageEventFilter(event, fn)
	filterList[event] = filterList[event] or {}
	table.insert(filterList[event], fn)
	filters[event] = function(frame, ev, ...)
		local text = ...
		for _, f in ipairs(filterList[event]) do
			local hide, newText = f(frame, ev, text, select(2, ...))
			if hide then return true end
			if newText then text = newText end
		end
		return false, text
	end
end
function ChatFrame_RemoveAllMessageGroups(f) f.groups = {} end
function ChatFrame_RemoveAllChannels() end
function ChatFrame_AddMessageGroup(f, g) f.groups = f.groups or {}; f.groups[g] = true end
function FCF_OpenNewWindow(name)
	local f = ChatFrame("ChatFrame4")
	f.Clear = function(self) self.lines = {} end
	f.windowName = name
	NUM_CHAT_WINDOWS = 4
	return f
end
function FCF_UnDockFrame(f) f.undocked = true; f.isDocked = nil end
function FCF_MinimizeFrame(f, side)
	f.minimized, f.minSide = true, side
	f.minFrame = f.minFrame or Object()
	f.minFrame.shown, f.shown = true, false
end
function FCF_SavePositionAndDimensions() end
function FCF_MaximizeFrame(f) f.minimized = false; f.minFrame.shown = false; f.shown = true end
function GetNormalizedRealmName() return "Blackmoore" end
function GetAddOnMetadata(_, key) return ({ Title = "|cff8EC5E8Chat+|r", Version = "0.1.24-alpha.1", Author = "N3zr0k" })[key] end
function GetLocale() return "deDE" end
local cvars = { showTimestamps = "none" }
function GetCVar(k) return cvars[k] end
function SetCVar(k, v) cvars[k] = v end
local timers = {}
C_Timer = { After = function(s, fn) timers[#timers + 1] = { s = s, fn = fn } end }
C_ChatInfo = { censored = {}, texts = {} }
function C_ChatInfo.IsChatLineCensored(id) return C_ChatInfo.censored[id] == true end
function C_ChatInfo.UncensorChatLine(id) C_ChatInfo.censored[id] = nil end
function C_ChatInfo.GetChatLineText(id) return C_ChatInfo.texts[id] end
function UnitFullName() return "Sven", "Blackmoore" end
function GetChatWindowInfo(i) local f = _G["ChatFrame" .. i]; return f and f.windowName or ("Tab" .. i) end
function GetPlayerInfoByGUID() return "Mage", "MAGE" end
function UnitClass() return "Magier", "MAGE" end
function UnitName() return "Sven" end
ChatTypeInfo = { WHISPER = { r = 1, g = 0.5, b = 1 }, WHISPER_INFORM = { r = 1, g = 0.5, b = 1 },
	BN_WHISPER = { r = 0, g = 1, b = 0.96 }, BN_WHISPER_INFORM = { r = 0, g = 1, b = 0.96 } }
CHAT_WHISPER_GET = "%s flüstert: "; CHAT_WHISPER_INFORM_GET = "An %s: "
SlashCmdList = {}; StaticPopupDialogs = {}
function StaticPopup_Show(name, _, _, data) _G.lastPopup = { name = name, data = data } end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function IsControlKeyDown() return false end
function IsShiftKeyDown() return false end
-- Friends: Bernd is a WoW friend playing a paladin now, Zoe a Battle.net friend on her priest.
GameFontNormalSmall = Object()
function CreateFont(name) local f = Object(); _G[name] = f; return f end
LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Magier", PALADIN = "Paladin", PRIEST = "Priester" }
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, PRIEST = { r = 1, g = 1, b = 1 } }
C_FriendList = {
	GetNumFriends = function() return 1 end,
	GetFriendInfoByIndex = function() return { name = "Bernd", connected = true, className = "Paladin", afk = true, level = 80, area = "Dornogal" } end,
}
function BNGetNumFriends() return 1 end
C_BattleNet = { GetFriendAccountInfo = function() return { battleTag = "Zoe#1234", gameAccountInfo = {
	isOnline = true, clientProgram = "WoW", characterName = "Zoe", realmName = "Blackmoore", className = "Priester" } } end }
FRIENDS_BUTTON_TYPE_BNET, FRIENDS_BUTTON_TYPE_WOW = 2, 3
FriendsFrame = Object({ IsVisible = function() return false end })
FriendsTooltip = Object({ GetParent = function(self) return self.parent end, SetParent = function(self, p) self.parent = p end })
FriendsTooltip.parent = FriendsFrame
FriendsListButtonMixin = {
	OnEnter = function(self) FriendsTooltip.button = self; FriendsTooltip.shown = true end,
	OnLeave = function() FriendsTooltip.button = nil; FriendsTooltip.shown = false end,
}
function InCombatLockdown() return false end
function GetCurrentKeyBoardFocus() return nil end

-- Load order from the XML files.
local ns = {}
local function Load(path)
	local chunk = assert(loadfile(ROOT .. path))
	chunk("ChatPlus", ns)
end
local function LoadXML(path)
	local dir = path:match("^(.*/)") or ""
	for line in io.lines(ROOT .. path) do
		local file = line:match('<Script file="([^"]+)"')
		local include = line:match('<Include file="([^"]+)"')
		file = file and file:gsub("\\", "/")
		include = include and include:gsub("\\", "/")
		if file and not file:find("^Libs/") then Load(dir .. file) end
		if include and not include:find("^Libs") then LoadXML(dir .. include) end
	end
end
LoadXML("ChatPlus.xml")

local passed, failed = 0, 0
local function check(name, cond, info)
	if cond then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. (info and (": " .. tostring(info)) or "")) end
end

local core = _G.ChatPlusCoreFrame
core.scripts.OnEvent(core, "ADDON_LOADED", "ChatPlus")
core.scripts.OnEvent(core, "PLAYER_LOGIN")
local CP = ChatPlus
check("settings defaults", ChatPlus_Settings.history.enabled == true)
check("title from toc", CP.title == "Chat+", CP.title)

-- Text helpers
local T = CP.Text
local linked = T:Linkify("schau auf https://example.com/a?b=1. und www.wowhead.com")
check("linkify https", linked:find("|Haddon:ChatPlus:url:https://example.com/a%?b=1|h", 1) ~= nil, linked)
check("linkify trailing dot kept outside", linked:find("|h|r%. und") ~= nil, linked)
check("linkify www", linked:find("url:www.wowhead.com|h") ~= nil, linked)
local item = "|cff9d9d9d|Hitem:123::::|h[http://x.y]|h|r"
check("linkify leaves links", T:Linkify(item) == item)
check("strip", T:Strip("|cffff0000rot|r |Hplayer:A|h[A]|h || x") == "rot [A] / x", T:Strip("|cffff0000rot|r |Hplayer:A|h[A]|h || x"))
check("no pipe after strip", not T:Strip("|K1|k |T1|t a|b"):find("|", 1, true))
check("url from link", T:GetURL("addon:ChatPlus:url:https://a.b:8080/x") == "https://a.b:8080/x")
check("weekday de", T:FormatDay(os.time({ year = 2026, month = 11, day = 8, hour = 12 })) == "Sonntag, 08.11.2026", T:FormatDay(os.time({ year = 2026, month = 11, day = 8, hour = 12 })))

-- History: one list per partner
local H = CP:GetModule("History")
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "hallo https://foo.de", "Anna-Blackmoore", "", "", "", "", 0, 0, "", 0, 1, "Player-1-2")
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER_INFORM", "hi", "Anna-Blackmoore")
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "moin", "Bernd-Blackmoore")
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", secret, "Bob")
local store = H:GetStore()
check("grouped per partner", #store["Anna-Blackmoore"] == 2 and #store["Bernd-Blackmoore"] == 1)
check("secret skipped", store.Bob == nil)
check("class per partner", store["Anna-Blackmoore"].c == "MAGE")
check("outgoing flag", store["Anna-Blackmoore"][2].o == true)
check("count", select(1, H:Count()) == 3 and select(2, H:Count()) == 2)
check("filter short name", #H:GetEntries("anna") == 2)
check("filter full key", #H:GetEntries("Bernd-Blackmoore") == 1)
check("merged all", #H:GetEntries() == 3)
ChatPlus_Settings.history.maxPerPartner = 2
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "dritte", "Anna-Blackmoore")
check("trim per partner", #store["Anna-Blackmoore"] == 2 and store["Anna-Blackmoore"][1].m == "hi")
ChatPlus_Settings.history.maxPerPartner = 500
table.insert(store["Anna-Blackmoore"], 1, { t = os.time() - 86400 * 3, m = "alt https://a.de" })
check("merged order oldest first", H:GetEntries()[1].m == "alt https://a.de")
check("resolve short", H:ResolvePartner("Anna") == "Anna-Blackmoore")
check("resolve new", H:ResolvePartner("Neu", "Other Realm") == "Neu-OtherRealm")

-- Migration of the flat 0.1 format
ChatPlus_History["Alt-Realm"] = { { t = 1, m = "x", n = "Kim-Realm", c = "MAGE" }, { t = 2, m = "y", b = "Tag#1", o = true } }
local realFullName = UnitFullName
UnitFullName = function() return "Alt", "Realm" end
H:OnEnable()
UnitFullName = realFullName
local migrated = H:GetStore()
check("migrate player", migrated["Kim-Realm"] and migrated["Kim-Realm"][1].m == "x" and migrated["Kim-Realm"].c == "MAGE")
check("migrate bn", migrated["BN:Tag#1"] and migrated["BN:Tag#1"].bn == true and migrated["BN:Tag#1"][1].o == true)
H:OnEnable()
check("back on own character", H.key == "Sven-Blackmoore")
check("old character store folded away", ChatPlus_History["Alt-Realm"] == nil and ChatPlus_History.account ~= nil)
-- Account-wide: the same partner on two characters becomes one conversation, sorted by time, unread added up.
ChatPlus_History["Twink-Realm"] = { ["Kim-Realm"] = { u = 2, c = "MAGE", { t = 0, m = "vom twink" }, { t = 3, m = "spaeter" } },
	["Ole-Realm"] = { { t = 5, m = "von mir", o = true } } }
H:OnEnable()
local kim = H:GetStore()["Kim-Realm"]
check("characters share one history", ChatPlus_History["Twink-Realm"] == nil and #kim == 3 and kim[1].m == "vom twink" and kim[2].m == "x" and kim[3].m == "spaeter" and kim.u == 2,
	kim and (kim[1].m .. "," .. tostring(kim.u)))
UnitFullName = function() return "Twink", "Realm" end
H:OnEnable()
check("other character sees the same history", H:GetStore()["Kim-Realm"] == kim)
check("folded own line keeps its writer", H:GetStore()["Ole-Realm"][1].me == "Twink")
local ownLine = H:FormatOwn({ t = 0, m = "alt", o = true, p = "Ole-Realm" }, "%H:%M")
check("own line without writer shows no logged-in name", not ownLine:find("Sven", 1, true) and ownLine:find("Ole", 1, true) ~= nil, ownLine)
local twinkLine = H:FormatOwn(H:GetStore()["Ole-Realm"][1], "%H:%M")
check("own line shows its writer", twinkLine:find("Twink an ", 1, true) ~= nil, twinkLine)
H:GetStore()["Ole-Realm"] = nil
UnitFullName = realFullName
H:OnEnable()
migrated["Kim-Realm"], migrated["BN:Tag#1"] = nil, nil

core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD", true, false)
check("replay scheduled", #timers >= 1)
for _, t in ipairs(timers) do if t.s == 2 then t.fn() end end
local shown = table.concat(chat1.lines, "\n")
check("replay in whisper frame", shown:find("Flüsterverlauf") ~= nil, shown)
check("replay not in combat log", #chat2.lines == 0)
check("replay not in non-whisper frame", #chat3.lines == 0)
check("date line in replay", shown:find("— — — — —") ~= nil)
check("replayed url linkified", shown:find("url:https://a.de") ~= nil)
check("player link whispers own-realm name alone", shown:find("|Hplayer:Anna|h", 1, true) ~= nil)
check("people link", shown:find("addon:ChatPlus:partners") ~= nil)
do
	-- Whispers moved away from every frame (Chat+ window shows them): the login replay must not land in the default frame.
	local saved = chat1.groups
	chat1.groups = {}
	local before = #chat1.lines
	H.replayed = nil
	timers = {}
	core.scripts.OnEvent(core, "PLAYER_ENTERING_WORLD", false, true)
	for _, t in ipairs(timers) do if t.s == 2 then t.fn() end end
	check("no replay into general without whisper groups", #chat1.lines == before, #chat1.lines - before)
	chat1.groups = saved
end

-- Partner list and person link
local before = #chat1.lines
H:HandleLink("addon:ChatPlus:partners")
check("partner list", #chat1.lines == before + 3, #chat1.lines - before)
check("person link in list", table.concat(chat1.lines, "\n"):find("addon:ChatPlus:person:Anna%-Blackmoore") ~= nil)
ChatPlus_Settings.window.enabled = false
H:HandleLink("addon:ChatPlus:person:Bernd-Blackmoore")
ChatPlus_Settings.window.enabled = true
check("person history without window", chat1.lines[2]:find("moin") ~= nil, chat1.lines[2])

-- Filter
local _, newText = filters.CHAT_MSG_SAY(nil, "CHAT_MSG_SAY", "geh auf www.test.de", "x")
check("filter linkifies", newText and newText:find("url:www.test.de") ~= nil)
check("filter skips secret", filters.CHAT_MSG_SAY(nil, "CHAT_MSG_SAY", secret) == false)

-- Search: newest line is index 1, offsets count from the bottom
chat1:AddMessage("eins Kuchen")
chat1:AddMessage("zwei")
chat1:AddMessage("drei kuchen")
local S = CP:GetModule("Search")
S:Open(chat1)
S:Run("KUCHEN")
check("search first hit newest", chat1.offset == 0, chat1.offset)
-- Next older match
local count = chat1:GetNumMessages()
check("buffer size", count > 3)

-- Copy: oldest first
local C = CP:GetModule("Copy")
local txt = C:GetFrameText(chat1)
check("copy oldest first", txt:find("eins Kuchen\nzwei\ndrei kuchen$") ~= nil, txt:sub(-40))
check("copy no pipes", not txt:find("|", 1, true))

-- Same with a buffer where index 1 is the oldest line: the order is detected from the newest line.
chat3.AddMessage = function(self, text) table.insert(self.lines, text) end
hooksecurefunc(chat3, "AddMessage", function(self, text) self.chatPlusLast = text end)
chat3:AddMessage("a"); chat3:AddMessage("b"); chat3:AddMessage("c")
check("copy oldest-first buffer", C:GetFrameText(chat3) == "a\nb\nc", C:GetFrameText(chat3))

-- Links copy text
local Links = CP:GetModule("Links")
check("copy url", Links:CopyTextFor("addon:ChatPlus:url:https://x.de", "") == "https://x.de")
check("copy player", Links:CopyTextFor("player:Anna-Blackmoore:12", "|Hplayer:Anna-Blackmoore|h[Anna]|h") == "Anna-Blackmoore")
check("copy item", Links:CopyTextFor("item:1", "|cff|Hitem:1|h[Ruhestein]|h|r") == "Ruhestein")
check("copy secret", Links:CopyTextFor(secret, secret) == nil)

-- Chat+ window: created once, undocked, only whisper groups; tabs per person
local W = CP:GetModule("Window")
check("window created at login", W.frame ~= nil)
check("window groups", W.frame and W.frame.groups and W.frame.groups.WHISPER and W.frame.groups.BN_WHISPER and not W.frame.groups.SAY)
check("window undocked", W.frame and W.frame.undocked and not rawget(W.frame, "isDocked"))
check("general chat whispers off", not chat1.groups.WHISPER and not chat1.groups.BN_WHISPER and chat1.groups.SAY)
do
	-- Every session (any character): whispers leave the general chat again while the Chat+ window is on.
	local frame = W.frame
	chat1.groups.WHISPER, chat1.groups.BN_WHISPER = true, true
	W.frame = nil
	W:GetFrame(false)
	check("general chat whispers off every session", not chat1.groups.WHISPER and not chat1.groups.BN_WHISPER and W.frame == frame)
	check("existing window keeps its other groups", W.frame.groups.WHISPER and W.frame.groups.BN_WHISPER)
end
W:Open("Anna-Blackmoore")
check("open uses switch slot", ChatPlus_Settings.window.slot == "dyn" and ChatPlus_Settings.window.pick == "Anna-Blackmoore" and W:ActiveKey() == "Anna-Blackmoore")
check("tab shows only person", not table.concat(W.frame.lines, "\n"):find("moin"))
check("person filter hides others", filters.CHAT_MSG_WHISPER(W.frame, "CHAT_MSG_WHISPER", "x", "Bernd-Blackmoore") == true)
filters.CHAT_MSG_WHISPER(W.frame, "CHAT_MSG_WHISPER", "partnerzeile", "Anna-Blackmoore")
check("person filter keeps partner", W.frame.lines[1]:find("partnerzeile", 1, true) ~= nil)
check("filter other frames untouched", filters.CHAT_MSG_WHISPER(chat1, "CHAT_MSG_WHISPER", "x", "Bernd-Blackmoore") == false)
W:ActivateSlot("all")
check("back to all", W:ActiveKey() == "all")
check("all tab shows everyone", table.concat(W.frame.lines, "\n"):find("moin") ~= nil)

-- Unread: own read mark per partner
W.frame.IsVisible = function() return true end
W:ActivateSlot("all")
local Hm = CP:GetModule("History")
check("all tab keeps unread counts", Hm:UnreadTotal() > 0, Hm:UnreadTotal())
Hm:MarkRead()
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "live", "Anna-Blackmoore")
check("live whisper on all tab stays unread", Hm:Unread("Anna-Blackmoore") == 1)
Hm:MarkRead()
W.frame.IsVisible = function() return false end
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "neu 1", "Anna-Blackmoore")
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "neu 2", "Anna-Blackmoore")
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "neu", "Zoe-Blackmoore")
check("unread per person", Hm:Unread("Anna-Blackmoore") == 2 and Hm:Unread("Zoe-Blackmoore") == 1)
check("unread total", Hm:UnreadTotal() == 3)
check("counter stored", Hm:GetPartner("Zoe-Blackmoore").u == 1)
local brokerObj = CP:GetModule("Broker").dataObject
check("broker text", brokerObj == nil or brokerObj.text:find("3") ~= nil)
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER_INFORM", "antwort", "Anna-Blackmoore")
check("reply marks read", Hm:Unread("Anna-Blackmoore") == 0 and Hm:UnreadTotal() == 1)
W.frame.IsVisible = function() return true end
W:Open(nil)
W:LayoutTabs()
check("switch slot follows most unread", W.dynKey == "Zoe-Blackmoore", W.dynKey)
W:ActivateSlot("dyn")
check("tab activation marks read", Hm:UnreadTotal() == 0)
-- Frozen while active: more unread elsewhere does not pull the open chat away
W.frame.IsVisible = function() return false end
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "a", "Anna-Blackmoore")
core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "b", "Anna-Blackmoore")
check("switch slot frozen while active", W:ActiveKey() == "Zoe-Blackmoore")
W:ActivateSlot("all")
check("switch slot moves after leaving", W.dynKey == "Anna-Blackmoore", W.dynKey)

-- Favorites: up to ten, the oldest gives way; pinned people leave the switch slot
W:Pin("Anna-Blackmoore")
check("pin activates favorite", ChatPlus_Settings.window.slot == "fav1" and W:ActiveKey() == "Anna-Blackmoore")
W:Pin("Bernd-Blackmoore")
W:Pin("Zoe-Blackmoore")
local fav = ChatPlus_Settings.window.favorites
check("three favorites kept", #fav == 3 and fav[1] == "Anna-Blackmoore" and fav[3] == "Zoe-Blackmoore")
check("switch slot skips favorites", W.dynKey ~= "Bernd-Blackmoore" and W.dynKey ~= "Zoe-Blackmoore", W.dynKey)
W:Unpin("Anna-Blackmoore")
W:Open("Bernd-Blackmoore")
check("open favorite uses its tab", ChatPlus_Settings.window.slot == "fav1")
W:Unpin("Bernd-Blackmoore")
check("unpin returns to all", #fav == 1 and ChatPlus_Settings.window.slot == "all")

-- More than three favorites always go to the right edge, even with "above the window" chosen.
local function TabFor(slot)
	for _, f in ipairs(frames) do
		if rawget(f, "slot") == slot then return f end
	end
end
local saved = { unpack(fav) }
ChatPlus_Settings.window.favoritesSide = "top"
for i = 1, 11 do W:Pin("Extra" .. i .. "-Blackmoore") end
check("max ten favorites", #fav == 10 and fav[1] == "Extra2-Blackmoore" and fav[10] == "Extra11-Blackmoore", #fav)
check("tenth favorite tab on the side", TabFor("fav10").shown and TabFor("fav10").side)
local widths = {}
for i = 1, 10 do widths[TabFor("fav" .. i).w] = true end
local distinct = 0
for _ in pairs(widths) do distinct = distinct + 1 end
check("side tabs equally wide", distinct == 1)
for i = 2, 11 do W:Unpin("Extra" .. i .. "-Blackmoore") end
W:Pin("Extra1-Blackmoore"); W:Pin("Extra2-Blackmoore"); W:Pin("Extra3-Blackmoore")
check("three favorites above when chosen", #fav == 3 and TabFor("fav1").side == false and TabFor("fav3").side == false)
for i = 1, 3 do W:Unpin("Extra" .. i .. "-Blackmoore") end
ChatPlus_Settings.window.favoritesSide = "right"
for i, key in ipairs(saved) do fav[i] = key end
W:ActivateSlot("all")
W.frame.IsVisible = function() return true end

-- Time format
CP:SetTimeFormat("%H:%M ")
check("cvar set", cvars.showTimestamps == "%H:%M ")

-- Slash
SlashCmdList.CHATPLUS("tab Bernd")
check("slash tab", W:ActiveKey() == "Bernd-Blackmoore")
SlashCmdList.CHATPLUS("history")
check("slash history", table.concat(chat1.lines, "\n"):find("Flüsterverlauf") ~= nil)

-- Favorites on the right edge use the rotated art, the top row the normal one.
local favTab, allTab
for _, f in ipairs(frames) do
	if rawget(f, "slot") == "fav1" then favTab = f elseif rawget(f, "slot") == "all" then allTab = f end
end
W:LayoutTabs()
check("favorite tab on side art", favTab.side and favTab.sideArt and favTab.sideArt.Left.shown and favTab.sideArt.Corner.shown and favTab.Left.shown == false)
check("side tab height", favTab.h == nil or favTab.h == 22)
check("all tab normal", allTab.side == false and allTab.Left.shown and allTab.sideArt == nil)
do
	local partner = Hm:GetPartner(W:KeyForSlot("fav1"))
	local before = partner.u
	partner.u = 2
	W:UpdateTabs()
	local alert = favTab.alertSide or {}
	check("unread favorite glows red", #alert == 4 and alert[1].shown and alert[1].FlashAnim.playing and alert[1].vertex[2] < 0.5
		and favTab.sideArt.Left.vertex[2] < 0.5 and not favTab.sideArt.glow.shown, #alert)
	partner.u = before
	W:UpdateTabs()
	check("read favorite stops glowing", not alert[1].shown and not alert[1].FlashAnim.playing and favTab.sideArt.Left.vertex[2] == 1)
end
ChatPlus_Settings.window.favoritesSide = "top"; W:LayoutTabs()
check("side tab glow can blink", favTab.sideArt.glow.FlashAnim and favTab.sideArt.glow.FlashAnim.looping == "BOUNCE")
check("favorite tab normal on top", favTab.side == false and favTab.Left.shown and favTab.sideArt.Left.shown == false)
ChatPlus_Settings.window.favoritesSide = "right"; W:LayoutTabs()

-- Reply: a person's tab and Battle.net names in the history open a whisper
local tells = {}
ChatFrameUtil = ChatFrameUtil or {}
ChatFrameUtil.SendTell = function(name) tells[#tells + 1] = name end
ChatFrameUtil.SendBNetTell = function(name) tells[#tells + 1] = "bn:" .. name end
do
	local tab = TabFor("fav1")
	local key = W:KeyForSlot("fav1")
	if tab and key then
		local attrs = { chatType = "SAY", stickyType = "SAY" }
		local box = { SetAttribute = function(_, k, v) attrs[k] = v end, GetAttribute = function(_, k) return attrs[k] end }
		ChatFrameUtil.ChooseBoxForSend = function() return box end
		local count = #tells
		tab.scripts.OnClick(tab, "LeftButton")
		local expected = key:match("^(.-)%-Blackmoore$") or key
		check("tab click opens no whisper", #tells == count)
		check("tab click primes Enter whisper by bare name", attrs.chatType == "WHISPER" and attrs.stickyType == "WHISPER" and attrs.tellTarget == expected, tostring(attrs.tellTarget))
		TabFor("all").scripts.OnClick(TabFor("all"), "LeftButton")
		check("all tab restores chat type", attrs.chatType == "SAY" and attrs.stickyType == "SAY" and attrs.tellTarget == nil)
		ChatFrameUtil.ChooseBoxForSend = nil
		CP.Friends:Whisper("Fremd-Anderswo", nil, "character")
		check("realm part dropped (Forever)", tells[#tells] == "Fremd")
	end
end
local zoeGame = { isOnline = true, clientProgram = "WoW", characterName = "Zoe", realmName = "Blackmoore", className = "Priester",
	realmID = 1, wowProjectID = 1, factionName = "Horde", isInCurrentRegion = true }
C_BattleNet.GetFriendAccountInfo = function() return { battleTag = "Zoe#1234", accountName = "|Kq1|k", gameAccountInfo = zoeGame } end
WOW_PROJECT_ID = 1
function UnitFactionGroup() return "Horde" end
CP:GetModule("History"):HandleLink(CP:GetModule("History").TELL_PREFIX .. "BN:Zoe#1234")
check("bn name link opens bn whisper", tells[#tells] == "bn:|Kq1|k", tostring(tells[#tells]))
local zt = CP.Friends:WhisperTargets("BN:Zoe#1234")
check("bn friend whisper targets", zt.bn == "|Kq1|k" and zt.character == "Zoe", tostring(zt.character))
zoeGame.wowProjectID = 2
check("no character whisper into other game version", CP.Friends:WhisperTargets("BN:Zoe#1234").character == nil)
zoeGame.wowProjectID = 1; zoeGame.factionName = "Alliance"
check("no character whisper to other faction", CP.Friends:WhisperTargets("BN:Zoe#1234").character == nil
	and CP.Friends:WhisperTargets("Zoe-Blackmoore").character == nil)
do
	local printed
	local realPrint = CP.Print
	CP.Print = function(_, text) printed = text end
	local ok = CP.Friends:Whisper("BN:Zoe#1234", nil, "character")
	CP.Print = realPrint
	check("other faction whisper explains", ok == false and printed and printed:find("anderen Fraktion", 1, true) ~= nil, tostring(printed))
end
zoeGame.factionName = "Horde"
CP.Friends:Whisper("BN:Zoe#1234", nil, "character")
check("whisper played character on own realm by name", tells[#tells] == "Zoe")
zoeGame.realmName = "Die Aldor"
check("realm never appended (Forever)", CP.Friends:WhisperTargets("BN:Zoe#1234").character == "Zoe")
zoeGame.realmName = "Blackmoore"

-- A favorite Battle.net friend's character joins the friend's conversation.
do
	local favs = ChatPlus_Settings.window.favorites
	check("no merge without favorite", CP.Friends:MergeKey("Zoe-Blackmoore") == "Zoe-Blackmoore")
	favs[#favs + 1] = "BN:Zoe#1234"
	check("merge into favorite bn friend", CP.Friends:MergeKey("Zoe-Blackmoore") == "BN:Zoe#1234")
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "vom char", "Zoe-Blackmoore")
	local bnPartner = Hm:GetPartner("BN:Zoe#1234")
	check("char whisper stored under bn friend", bnPartner and bnPartner.bn and bnPartner[#bnPartner].m == "vom char")
	table.remove(favs)
	-- Display realm name differs from the chat's normalized one: the own realm ID still matches.
	function GetRealmID() return 1 end
	favs[#favs + 1] = "BN:Zoe#1234"
	zoeGame.realmName = "Black Moore Realm 1 PvE"
	check("realm name ignored (Forever)", CP.Friends:MergeKey("Zoe-Blackmoore") == "BN:Zoe#1234")
	zoeGame.realmID = 2
	check("realm id ignored (Forever)", CP.Friends:MergeKey("Zoe-Blackmoore") == "BN:Zoe#1234")
	zoeGame.realmID = 1; zoeGame.realmName = "Blackmoore"
	table.remove(favs)
	-- Existing character chat: folded into the favorite automatically, the character tab disappears.
	local savedSlot, savedPick, savedDyn = ChatPlus_Settings.window.slot, ChatPlus_Settings.window.pick, W.dynKey
	Hm:GetStore()["Zoe-Blackmoore"] = { c = "PRIEST", u = 2, { t = 1, m = "alt 1" }, { t = 5, m = "alt 2", o = true } }
	favs[#favs + 1] = "BN:Zoe#1234"
	W.dynKey = nil; ChatPlus_Settings.window.pick = "Zoe-Blackmoore"
	W:MergeChats()
	local merged = Hm:GetPartner("BN:Zoe#1234")
	check("old char chat merged", Hm:GetPartner("Zoe-Blackmoore") == nil and merged[1].m == "alt 1")
	check("char tab gone", ChatPlus_Settings.window.pick == nil and W.dynKey ~= "Zoe-Blackmoore")
	table.remove(favs)
	ChatPlus_Settings.window.slot, ChatPlus_Settings.window.pick, W.dynKey = savedSlot, savedPick, savedDyn
	W:LayoutTabs()
end
do
	local entries = {}
	local root = { CreateTitle = function() end, CreateDivider = function() end, SetTooltip = function() end,
		CreateButton = function(self, text, fn) entries[#entries + 1] = { text = text, fn = fn }; return self end }
	MenuUtil = { CreateContextMenu = function(_, fill) fill(nil, root) end }
	W:OpenTabMenu(Object(), "dyn", "BN:Zoe#1234")
	check("tab menu offers both whispers", entries[1] and entries[1].text == "Über Battle.net flüstern" and entries[2] and entries[2].text:find("Zoe", 1, true), entries[2] and entries[2].text)
	entries[1].fn()
	check("tab menu bn whisper", tells[#tells] == "bn:|Kq1|k")
	local deleteEntry
	for _, e in ipairs(entries) do if e.text == "Chat löschen" then deleteEntry = e end end
	check("tab menu offers delete", deleteEntry ~= nil)
	local pinEntry
	for _, e in ipairs(entries) do if e.text == "Als Favorit anpinnen" then pinEntry = e end end
	check("switch tab menu offers pin", pinEntry ~= nil)
	local favs = ChatPlus_Settings.window.favorites
	local count = #favs
	pinEntry.fn()
	check("pin from tab menu", #favs == count + 1 and favs[#favs] == "BN:Zoe#1234")
	local opened = 0
	local realOpen = CP.OpenOptions
	CP.OpenOptions = function() opened = opened + 1 end
	W.switchButton.scripts.OnClick(W.switchButton, "RightButton")
	entries = {}
	W:OpenSwitchMenu(W.switchButton)
	for _, e in ipairs(entries) do if e.text == "Optionen" then e.fn() end end
	check("chat symbol opens options (right-click and menu)", opened == 2, opened)
	CP.OpenOptions = realOpen
	table.remove(favs)
	W:LayoutTabs()
	deleteEntry.fn()
	check("delete asks first", lastPopup and lastPopup.name == "CHATPLUS_DELETE_CHAT" and lastPopup.data == "BN:Zoe#1234")
	MenuUtil = nil
end
check("bn history name is a link", CP:GetModule("History"):FormatEntry({ t = 0, m = "x", p = "BN:Zoe#1234", bn = true }, "%H"):find("tell:BN:Zoe#1234", 1, true) ~= nil)

-- Own whispers right-aligned in the Chat+ window
do
	W:ActivateSlot("all")
	W.frame.GetFont = function() return "Fonts\\ARIALN.TTF", 14, "" end
	W.frame.GetWidth = function() return 400 end
	local before = #W.frame.lines
	local hidden = filters.CHAT_MSG_WHISPER_INFORM(W.frame, "CHAT_MSG_WHISPER_INFORM", "bis gleich", "Anna-Blackmoore")
	local line = W.frame.lines[1]
	check("own whisper replaced in window", hidden == true and #W.frame.lines == before + 1)
	check("own whisper right-aligned", line:find("^|TInterface\\Common\\spacer:1:%d+|t") ~= nil and line:find("bis gleich", 1, true) ~= nil, line)
	check("own whisper time last", line:find("bis gleich  |c%x+%d%d:%d%d|r$") ~= nil, line)
	check("own whisper keeps partner on all tab", line:find("Anna", 1, true) ~= nil, line)
	check("own whisper in configured color", W.frame.colors and W.frame.colors[1] == 1 and W.frame.colors[2] == 0.5)
	check("own whisper elsewhere untouched", filters.CHAT_MSG_WHISPER_INFORM(chat1, "CHAT_MSG_WHISPER_INFORM", "x", "Anna-Blackmoore") == false)
	check("incoming whisper redrawn left", filters.CHAT_MSG_WHISPER(W.frame, "CHAT_MSG_WHISPER", "hi", "Anna-Blackmoore") == true
		and W.frame.lines[1]:find("hi", 1, true) and not W.frame.lines[1]:find("spacer", 1, true))
	-- Wrapping at three quarters: 6 px per visible character, frame 400 px -> 300 px per line.
	local Fr = CP.ChatFrames
	local realWidth = Fr.TextWidth
	Fr.TextWidth = function(_, _, text)
		local visible = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", "")
		return #visible * 6
	end
	local long = ("wort "):rep(30)
	local count = #W.frame.lines
	filters.CHAT_MSG_WHISPER(W.frame, "CHAT_MSG_WHISPER", long, "Anna-Blackmoore")
	local added = #W.frame.lines - count
	local widest = 0
	for i = 1, added do
		local l = W.frame.lines[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
		widest = math.max(widest, #l * 6)
	end
	check("long incoming wrapped at 3/4", added >= 2 and widest <= 300, added .. " lines, widest " .. widest)
	count = #W.frame.lines
	filters.CHAT_MSG_WHISPER_INFORM(W.frame, "CHAT_MSG_WHISPER_INFORM", long, "Anna-Blackmoore")
	added = #W.frame.lines - count
	local allRight = true
	for i = 1, added do
		if not W.frame.lines[i]:find("^|TInterface\\Common\\spacer") then allRight = false end
	end
	check("long own wrapped and each line right", added >= 2 and allRight, added)
	check("time on the last own line", W.frame.lines[1]:find("|r$") ~= nil and not W.frame.lines[added]:find("%d%d:%d%d"), W.frame.lines[1])
	Fr.TextWidth = realWidth
	W.frame.colors = nil
	C_BattleNet.GetAccountInfoByID = function() return { battleTag = "Zoe#1234" } end
	filters.CHAT_MSG_BN_WHISPER_INFORM(W.frame, "CHAT_MSG_BN_WHISPER_INFORM", "bn text", "", nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 7)
	check("own battle.net whisper in configured color", W.frame.colors and W.frame.colors[1] == 0 and W.frame.colors[3] == 0.96, W.frame.lines[1])
	check("battle.net line marked in mixed chat", W.frame.lines[1]:find("Battleneticon", 1, true) ~= nil)
	check("own line names the recipient", W.frame.lines[1]:find("[Zoe]|h: ", 1, true) ~= nil, W.frame.lines[1])
	check("battle.net own line without class colors", W.frame.lines[1]:find("Battleneticon:0|t Sven an |H", 1, true) ~= nil and not W.frame.lines[1]:find("|h|c", 1, true), W.frame.lines[1])
	BNGetInfo = function() return 1, "Nezrok#2345" end
	filters.CHAT_MSG_BN_WHISPER_INFORM(W.frame, "CHAT_MSG_BN_WHISPER_INFORM", "bn acc", "", nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 7)
	check("battle.net own line uses account name without number", W.frame.lines[1]:find("Battleneticon:0|t Nezrok an |H", 1, true) ~= nil and not W.frame.lines[1]:find("#2345", 1, true), W.frame.lines[1])
	local oldBn = Hm:FormatOwn({ t = 0, m = "alt", o = true, p = "BN:Zoe#1234", bn = true, me = "Sven" }, "%H:%M")
	check("older battle.net own line shows account name", oldBn:find("Nezrok an |H", 1, true) ~= nil, oldBn)
	check("account name stored for battle.net line", (Hm:OwnCharacter(true)) == "Nezrok" and (Hm:OwnCharacter(false)) == "Sven")
	BNGetInfo = nil
	local charLine = Hm:FormatOwn({ t = 0, m = "x", o = true, p = "Anna-Blackmoore", c = "PRIEST", me = "Sven", mc = "MAGE" }, "%H:%M")
	check("character own line in class colors", charLine:find("WoWicon:0|t |c%x+Sven|r an |Hplayer:Anna|h|c") ~= nil, charLine)
	local favList = ChatPlus_Settings.window.favorites
	favList[#favList + 1] = "BN:Zoe#1234"
	filters.CHAT_MSG_WHISPER(W.frame, "CHAT_MSG_WHISPER", "vom char live", "Zoe-Blackmoore", nil, nil, nil, nil, nil, nil, nil, nil, "Player-1-2")
	table.remove(favList)
	check("character link whispers bare name", W.frame.lines[1]:find("|Hplayer:Zoe|h", 1, true) ~= nil, W.frame.lines[1])
	check("character name in class color", W.frame.lines[1]:find("|h|c%x+%[Zoe") ~= nil, W.frame.lines[1])
	check("character line marked in mixed chat", W.frame.lines[1]:find("WoWicon", 1, true) ~= nil and W.frame.lines[1]:find("Zoe", 1, true) ~= nil and W.frame.colors[1] == 1, W.frame.lines[1])
	favList[#favList + 1] = "BN:Zoe#1234"
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "gespeichert", "Zoe-Blackmoore")
	table.remove(favList)
	local stored = Hm:GetPartner("BN:Zoe#1234")
	check("stored line keeps character", stored[#stored].m == "gespeichert" and stored[#stored].ch == "Zoe-Blackmoore" and stored.mixed, tostring(stored[#stored].ch))
	check("secret own whisper kept by Blizzard", filters.CHAT_MSG_WHISPER_INFORM(W.frame, "CHAT_MSG_WHISPER_INFORM", secret, "Anna-Blackmoore") == false)
	W:ActivateSlot("all")
	local replayed = false
	for _, l in ipairs(W.frame.lines) do
		if l:find("spacer", 1, true) and l:find("antwort", 1, true) then replayed = true end
	end
	check("own lines right-aligned in replay", replayed)
	ChatPlus_Settings.window.ownRight = false
	check("option off keeps Blizzard line", filters.CHAT_MSG_WHISPER_INFORM(W.frame, "CHAT_MSG_WHISPER_INFORM", "x", "Anna-Blackmoore") == false)
	ChatPlus_Settings.window.ownRight = true
end

-- Right-justified own lines on clients with Blizzard's Lua ScrollingMessageFrame (no spacer, no measuring).
do
	local Fr = CP.ChatFrames
	local entries, callbacks, dirty = {}, {}, 0
	local frame = {
		visibleLines = {},
		historyBuffer = { GetEntryAtIndex = function(_, i) return entries[#entries - i + 1] end },
		AddOnDisplayRefreshedCallback = function(_, cb) callbacks[#callbacks + 1] = cb end,
		MarkDisplayDirty = function() dirty = dirty + 1 end,
		AddMessage = function(_, m) entries[#entries + 1] = { message = m } end,
		GetWidth = function() return 400 end,
	}
	Fr:AddMessengerLines(frame, "links", 1, 1, 1, false)
	Fr:AddMessengerLines(frame, "rechts", 1, 1, 1, true)
	Fr:AddMessengerLines(frame, "nochmal", 1, 1, 1, true)
	local function Line(entry)
		local line = { messageInfo = entry }
		line.SetJustifyH = function(self, j) self.justify = j end
		return line
	end
	frame.visibleLines = { Line(entries[3]), Line(entries[2]), Line(entries[1]), Line(nil) }
	for _, cb in ipairs(callbacks) do cb(frame) end
	local v = frame.visibleLines
	check("justify callback registered once", #callbacks == 1 and dirty == 2, #callbacks)
	check("own lines justified right", v[1].justify == "RIGHT" and v[2].justify == "RIGHT", tostring(v[1].justify))
	check("other lines reset left", v[3].justify == "LEFT" and v[4].justify == "LEFT")
	check("justified lines without spacer", not entries[2].message:find("spacer", 1, true), entries[2].message)
end

-- Deleting a chat removes the conversation, its favorite place and its tab.
do
	local favs = ChatPlus_Settings.window.favorites
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "tschüss", "Wegda-Blackmoore")
	W:Pin("Wegda-Blackmoore")
	check("delete setup", Hm:GetPartner("Wegda-Blackmoore") ~= nil and W:IsFavorite("Wegda-Blackmoore"))
	StaticPopupDialogs.CHATPLUS_DELETE_CHAT.OnAccept(nil, "Wegda-Blackmoore")
	check("chat deleted", Hm:GetPartner("Wegda-Blackmoore") == nil and not W:IsFavorite("Wegda-Blackmoore") and W:ActiveKey() == "all")
	check("other chats kept", Hm:GetPartner("Anna-Blackmoore") ~= nil and #favs >= 0)
end

-- Friends: lookup, bold, current class color, Blizzard's friend tooltip
local Fr = CP.Friends
local bernd, zoe = Fr:Find("Bernd-Blackmoore"), Fr:Find("Zoe-Blackmoore")
check("wow friend found", bernd and bernd.kind == "wow" and bernd.classFile == "PALADIN")
check("bnet friend by character", zoe and zoe.kind == "bnet" and zoe.classFile == "PRIEST")
check("bnet friend by tag", (Fr:Find("BN:Zoe#1234") or {}).kind == "bnet")
check("no friend", Fr:Find("Anna-Blackmoore") == nil and (Fr:Find("Bernd-Otherrealm") or {}).kind == "wow")
check("all is no friend", Fr:Find("all") == nil)
local berndTab
for _, f in ipairs(frames) do
	if rawget(f, "slot") and W:KeyForSlot(f.slot) == "Bernd-Blackmoore" then berndTab = f end
end
W:UpdateTabs()
check("tab short name", berndTab.text == "Bernd", berndTab.text)
check("friend tab bold", berndTab and berndTab.label.font == ChatPlusTabFontBold)
check("friend tab current class color", berndTab and berndTab.label.color[1] == 0.96)
check("friend status icon afk", berndTab.status.shown and berndTab.status.texture:find("Away") ~= nil, tostring(berndTab.status.texture))
check("bnet status online", zoe.status == "online")
local tipLines = {}
GameTooltip.AddLine = function(_, text) tipLines[#tipLines + 1] = text end
berndTab.scripts.OnEnter(berndTab)
local tip = table.concat(tipLines, "\n")
check("friend tooltip lines", tip:find("Abwesend", 1, true) and tip:find("Bernd, Stufe 80 Paladin", 1, true) and tip:find("Dornogal", 1, true), tip)
check("wow friend tooltip shows own faction icon", tip:find("PlusManz-Horde:14:14|t Bernd", 1, true) ~= nil, tip)
do
	local bnLines = {}
	CP.Friends:AddTooltipLines({ AddLine = function(_, text) bnLines[#bnLines + 1] = text end }, CP.Friends:Find("BN:Zoe#1234"))
	local bnTip = table.concat(bnLines, "\n")
	check("bnet tooltip shows friend's faction icon", bnTip:find("PlusManz-Horde:14:14|t Zoe", 1, true) ~= nil, bnTip)
end
check("blizzard friend tooltip untouched", not FriendsTooltip.shown and FriendsTooltip.parent == FriendsFrame and rawget(berndTab, "buttonType") == nil)
GameTooltip.AddLine = nil
berndTab.scripts.OnLeave(berndTab)
C_FriendList.GetNumFriends = function() return 0 end
Hm:GetPartner("Bernd-Blackmoore").c = "MAGE"
W:UpdateTabs()
check("non-friend normal font", berndTab.label.font == GameFontNormalSmall)
check("non-friend no status icon", berndTab.status.shown == false)
check("non-friend stored class color", berndTab.label.color[1] == 0.25, tostring(Hm:GetPartner("Bernd-Blackmoore").c) .. " " .. tostring(berndTab.label.color[1]))
C_FriendList.GetFriendInfoByIndex = function() return { name = secret, connected = true, className = secret } end
C_FriendList.GetNumFriends = function() return 1 end
check("secret friend name ignored", Fr:Find("Bernd-Blackmoore") == nil)

-- Sound for favorites, "new messages" line, retention
do
	local played = {}
	function PlaySound(id, channel) played[#played + 1] = id .. channel end
	SOUNDKIT = { UI_BNET_TOAST = 18019 }
	local favs = ChatPlus_Settings.window.favorites
	favs[#favs + 1] = "Kalle-Blackmoore"
	W:ActivateSlot("all")
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "hallo favorit", "Kalle-Blackmoore")
	check("favorite whisper plays sound", played[#played] == "18019Master", tostring(played[#played]))
	local count = #played
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "hallo", "Fremder-Blackmoore")
	check("no sound for others", #played == count)
	ChatPlus_Settings.window.sound = false
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "leise", "Kalle-Blackmoore")
	check("sound can be turned off", #played == count)
	ChatPlus_Settings.window.sound = true
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER_INFORM", "von mir", "Kalle-Blackmoore")
	check("no sound for own whisper", #played == count)

	-- Kalle has 2 unread (one was sent before the own reply marked it read? reply marks all read) -> send two new.
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "neu 1", "Kalle-Blackmoore")
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "neu 2", "Kalle-Blackmoore")
	local newTimers = {}
	C_Timer.NewTimer = function(s, fn)
		local timer = { s = s, fn = fn, Cancel = function(self) self.cancelled = true end }
		newTimers[#newTimers + 1] = timer
		return timer
	end
	local removed
	W.frame.RemoveMessagesByPredicate = function(self, predicate)
		local kept = {}
		for _, l in ipairs(self.lines) do
			if not predicate(l) then kept[#kept + 1] = l end
		end
		removed = #self.lines - #kept
		self.lines = kept
	end
	local slot
	for i = 1, 10 do if W:KeyForSlot("fav" .. i) == "Kalle-Blackmoore" then slot = "fav" .. i end end
	W:ActivateSlot(slot)
	local text = table.concat(W.frame.lines, "\n")
	local marker = text:find("Neue Nachrichten", 1, true)
	check("new messages line before first unread", marker and text:find("neu 2", 1, true) < marker and text:find("neu 1", 1, true) < marker
		and text:find("von mir", 1, true) > marker, text)
	check("new line timer 30 s", #newTimers == 1 and newTimers[1].s == 30)
	newTimers[1].fn()
	check("new line removed after timer", removed == 1 and not table.concat(W.frame.lines, "\n"):find("Neue Nachrichten", 1, true))
	W:ActivateSlot(slot)
	check("no line when all read", #newTimers == 1 and not table.concat(W.frame.lines, "\n"):find("Neue Nachrichten", 1, true))
	C_Timer.NewTimer = nil
	W.frame.RemoveMessagesByPredicate = nil
	W:ActivateSlot("all")

	-- Retention
	local store = Hm:GetStore()
	store["Alt-Blackmoore"] = { { t = os.time() - 86400 * 40, m = "alt" } }
	store["Mix-Blackmoore"] = { u = 2, { t = os.time() - 86400 * 40, m = "alt" }, { t = os.time() - 86400 * 40, m = "alt2" }, { t = os.time(), m = "neu" } }
	ChatPlus_Settings.history.keepDays = 0
	check("keep always drops nothing", Hm:Prune() == 0 and store["Alt-Blackmoore"] ~= nil)
	ChatPlus_Settings.history.keepDays = 30
	favs[#favs + 1] = "Alt-Blackmoore"
	Hm:Prune()
	check("old lines dropped, favorite kept", store["Alt-Blackmoore"] ~= nil and #store["Alt-Blackmoore"] == 0)
	check("partly old conversation shifted", #store["Mix-Blackmoore"] == 1 and store["Mix-Blackmoore"][1].m == "neu" and store["Mix-Blackmoore"].u == 1)
	table.remove(favs)
	store["Alt-Blackmoore"] = { { t = os.time() - 86400 * 40, m = "alt" } }
	Hm:Prune()
	check("empty conversation removed", store["Alt-Blackmoore"] == nil)
	ChatPlus_Settings.history.keepDays = 0
	store["Mix-Blackmoore"] = nil
	for i = #favs, 1, -1 do if favs[i] == "Kalle-Blackmoore" then table.remove(favs, i) end end
	store["Kalle-Blackmoore"] = nil
	PlaySound, SOUNDKIT = nil, nil
end

-- Censored whisper: Blizzard's "show message" link reveals it in the history and the Chat+ window.
do
	C_ChatInfo.censored[4711] = true
	C_ChatInfo.texts[4711] = "echter text"
	local notice = "Die Nachricht ist möglicherweise anstößig. |Hcensoredmessage:4711|h[Nachricht anzeigen]|h"
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", notice, "Rude-Blackmoore", nil, nil, nil, nil, nil, nil, nil, nil, 4711)
	local rude = Hm:GetPartner("Rude-Blackmoore")
	check("censored line keeps line id", rude[#rude].lid == 4711 and rude[#rude].m == notice)
	W:Open("Rude-Blackmoore")
	local redrawn = 0
	local realActivate = W.ActivateSlot
	W.ActivateSlot = function(self, ...) redrawn = redrawn + 1; return realActivate(self, ...) end
	W.frame.IsVisible = function() return true end
	C_ChatInfo.UncensorChatLine(4711)
	W.ActivateSlot = realActivate
	check("uncensor stores real text", rude[#rude].m == "echter text" and rude[#rude].lid == nil)
	check("uncensor redraws open tab", redrawn == 1 and table.concat(W.frame.lines, "\n"):find("echter text", 1, true) ~= nil)
	W.frame.IsVisible = nil
	Hm:GetStore()["Rude-Blackmoore"] = nil
	ChatPlus_Settings.window.pick = nil
	W:ActivateSlot("all")
end

do
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER_INFORM", "von sven", "Merk-Blackmoore")
	local merk = Hm:GetPartner("Merk-Blackmoore")
	check("own line stores own character", merk[#merk].me == "Sven" and merk[#merk].mc == "MAGE")
	Hm:GetStore()["Merk-Blackmoore"] = nil
end

-- Character names with a space (Forever): whisper target set directly, links use Chat+'s own whisper link.
do
	local attrs, opened = {}, 0
	local box = { SetAttribute = function(_, k, v) attrs[k] = v end, GetAttribute = function(_, k) return attrs[k] end }
	ChatFrameUtil.ChooseBoxForSend = function() return box end
	ChatFrameUtil.OpenChat = function(text) opened = opened + 1; attrs.openText = text end
	local before = #tells
	CP.Friends:Whisper("Kaiwan Hasturi", nil, "character")
	check("space name whisper sets target", attrs.chatType == "WHISPER" and attrs.tellTarget == "Kaiwan Hasturi" and opened == 1 and attrs.openText == "" and #tells == before, tostring(attrs.tellTarget))
	ChatFrameUtil.ChooseBoxForSend, ChatFrameUtil.OpenChat = nil, nil
	local line = Hm:FormatEntry({ t = 0, m = "hi", p = "Kaiwan Hasturi" }, "%H:%M")
	check("space name uses own whisper link", line:find("tell:Kaiwan Hasturi|h", 1, true) ~= nil and not line:find("|Hplayer:", 1, true), line)
end

-- Own whisper to someone other than the open person: the window switches to that person (one frame later, after
-- every chat frame handled the event); to the open person it only scrolls to the newest line.
do
	ChatPlus_Settings.window.ownRight = true
	W:Open("Anna-Blackmoore")
	W.frame.IsVisible = function() return true end
	timers = {}
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER_INFORM", "antwort an merk", "Merk-Blackmoore")
	local hidden = filters.CHAT_MSG_WHISPER_INFORM(W.frame, "CHAT_MSG_WHISPER_INFORM", "antwort an merk", "Merk-Blackmoore")
	check("own whisper to other person hidden first", hidden == true and W:ActiveKey() == "Anna-Blackmoore")
	check("switch deferred one frame", #timers == 1 and timers[1].s == 0)
	for _, t in ipairs(timers) do t.fn() end
	local text = table.concat(W.frame.lines, "\n")
	local _, count = text:gsub("antwort an merk", "")
	check("own whisper switches to that person", W:ActiveKey() == "Merk-Blackmoore" and count == 1, text)
	timers = {}
	W.frame.offset = 5
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER_INFORM", "noch was", "Merk-Blackmoore")
	filters.CHAT_MSG_WHISPER_INFORM(W.frame, "CHAT_MSG_WHISPER_INFORM", "noch was", "Merk-Blackmoore")
	for _, t in ipairs(timers) do t.fn() end
	check("own whisper to open person scrolls down", W:ActiveKey() == "Merk-Blackmoore" and W.frame.offset == 0
		and W.frame.lines[1]:find("noch was", 1, true) ~= nil)
	-- Hidden window: nothing scheduled, the tab stays.
	timers = {}
	W.frame.IsVisible = function() return false end
	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER_INFORM", "unsichtbar", "Anna-Blackmoore")
	check("hidden window does not follow", #timers == 0 and W:ActiveKey() == "Merk-Blackmoore")
	W.frame.IsVisible = nil
	Hm:GetStore()["Merk-Blackmoore"] = nil
	ChatPlus_Settings.window.pick = nil
	W:ActivateSlot("all")
end

-- Arrows around the switch slot page through the non-favorites (newest conversation first), wrapping around.
do
	local keys = W:SwitchCandidates()
	local pinned = false
	for _, key in ipairs(keys) do
		if W:IsFavorite(key) then pinned = true end
	end
	check("paging skips favorites", #keys >= 2 and not pinned, #keys)
	W:Open(keys[1])
	W:LayoutTabs()
	check("arrows shown with switch slot", W.prevButton and W.prevButton.shown and W.nextButton.shown)
	W:StepSwitch(1)
	check("next arrow opens older chat", W:ActiveKey() == keys[2] and ChatPlus_Settings.window.slot == "dyn", W:ActiveKey())
	W:StepSwitch(-1)
	check("previous arrow goes back", W:ActiveKey() == keys[1], W:ActiveKey())
	W:StepSwitch(-1)
	check("previous wraps to the oldest", W:ActiveKey() == keys[#keys], W:ActiveKey())
	W:StepSwitch(1)
	check("next wraps to the newest", W:ActiveKey() == keys[1], W:ActiveKey())
	ChatPlus_Settings.window.pick = nil
	W:ActivateSlot("all")
end

-- Limit for chats that are not pinned: the oldest read ones go, favorites and unread chats stay.
do
	check("chat limit default 20", ChatPlus_Settings.history.maxChats == 20)
	local store = Hm:GetStore()
	for index = 1, 5 do
		store["Alt" .. index] = { { t = index, m = "alt" } }
	end
	store.Alt1.u = 1
	ChatPlus_Settings.window.favorites = { "Alt2" }
	W:Open("Alt3")
	local before = #W:SwitchCandidates()
	ChatPlus_Settings.history.maxChats = before - 3
	local dropped = Hm:PruneChats()
	check("oldest chats dropped", store.Alt3 == nil and store.Alt4 == nil and store.Alt5 ~= nil, #dropped)
	check("unread chat kept", store.Alt1 ~= nil)
	check("favorite kept", store.Alt2 ~= nil)
	check("dropped open chat returns to all", W:ActiveKey() == "all" and ChatPlus_Settings.window.pick == nil)
	ChatPlus_Settings.history.maxChats = 20
	ChatPlus_Settings.window.favorites = {}
	for index = 1, 5 do store["Alt" .. index] = nil end
	W:ActivateSlot("all")
end

-- Minimized window: action button icon with badge and pulse, popup for new whispers, reply, auto minimize.
do
	local Mn = CP:GetModule("Minimize")
	local frame = W.frame
	CP.windowFrame = frame
	frame.shown = true
	local timers = {}
	C_Timer.NewTimer = function(s, fn)
		local timer = { s = s, fn = fn, Cancel = function(self) self.cancelled = true end }
		timers[#timers + 1] = timer
		return timer
	end
	Hm:MarkRead("Kalle-Blackmoore")
	for _, key in ipairs(Hm:GetPartners()) do Hm:MarkRead(key) end
	Mn:HookWindow(frame)
	check("no auto minimize by default", #timers == 0)

	FCF_MinimizeFrame(frame, "LEFT")
	local button = Mn.button
	check("icon shown when minimized", button and button.shown and frame.minFrame.shown == false)
	check("no badge without unread", not button.badge.shown and not button.pulse.playing)

	core.scripts.OnEvent(core, "CHAT_MSG_WHISPER", "bist du da?", "Kalle-Blackmoore")
	check("badge shows unread", button.badge.shown and button.badge.text.text == "1", button.badge.text.text)
	check("icon pulses", button.pulse.playing and button.flash.shown)
	local toast = Mn.toast
	check("popup for new whisper", toast and toast.shown and toast.key == "Kalle-Blackmoore" and toast.text.text == "bist du da?")
	local hold = timers[#timers]
	check("popup hold timer", hold and hold.s == 6)
	toast.scripts.OnEnter()
	check("popup stays under the mouse", hold.cancelled and not toast.fadeOut.playing)
	toast.scripts.OnLeave()
	timers[#timers].fn()
	check("popup fades after leaving", toast.fadeOut.playing)

	local whispered
	local origWhisper = CP.Friends.Whisper
	CP.Friends.Whisper = function(_, key) whispered = key end
	button.scripts.OnClick(button, "RightButton")
	check("right-click replies to last whisper", whispered == "Kalle-Blackmoore", whispered)
	whispered = nil
	toast.shown = true
	toast.scripts.OnClick(toast, "RightButton")
	check("popup right-click replies", whispered == "Kalle-Blackmoore" and not toast.shown)
	CP.Friends.Whisper = origWhisper

	button.scripts.OnClick(button, "LeftButton")
	check("left-click restores window", frame.minimized == false and not button.shown)

	ChatPlus_Settings.window.autoMinimize = 30
	local count = #timers
	Mn:Touch()
	check("auto minimize timer", #timers == count + 1 and timers[#timers].s == 30)
	timers[#timers].fn()
	check("auto minimize after timer", frame.minimized == true and frame.minSide == "LEFT")
	check("minimized state saved", ChatPlus_Settings.window.minimized == true)
	FCF_MaximizeFrame(frame)
	check("restored state saved", ChatPlus_Settings.window.minimized == nil)
	ChatPlus_Settings.window.autoMinimize = 0

	-- Window place is kept account-wide whenever Blizzard saves it, and comes back after login with the state.
	frame.GetLeft = function() return 100 end
	frame.GetBottom = function() return 200 end
	frame.GetWidth = function() return 430 end
	frame.GetHeight = function() return 210 end
	FCF_SavePositionAndDimensions(frame)
	check("no place saved before login restore", ChatPlus_Settings.window.framePlace == nil)
	Mn:RestoreState()
	FCF_SavePositionAndDimensions(frame)
	local place = ChatPlus_Settings.window.framePlace
	check("window place saved", place and place[1] == 100 and place[2] == 200 and place[3] == 430 and place[4] == 210)
	local setPoint, setSize
	frame.SetPoint = function(_, ...) setPoint = { ... } end
	frame.SetSize = function(_, w, h) setSize = { w, h } end
	ChatPlus_Settings.window.minimized = true
	frame.shown = false
	Mn:RestoreState()
	check("window place restored", setPoint and setPoint[4] == 100 and setPoint[5] == 200 and setSize[1] == 430)
	check("minimized again after reload", frame.minimized == true and Mn.button.shown)
	FCF_MaximizeFrame(frame)

	-- Combat: minimized at the start when the option is on, opened again afterwards.
	core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
	check("combat minimize off by default", not frame.minimized)
	ChatPlus_Settings.window.combatMinimize = true
	core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
	check("minimized in combat", frame.minimized == true)
	core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
	check("opened again after combat", frame.minimized == false)
	FCF_MinimizeFrame(frame, "LEFT")
	core.scripts.OnEvent(core, "PLAYER_REGEN_DISABLED")
	core.scripts.OnEvent(core, "PLAYER_REGEN_ENABLED")
	check("minimized by hand stays down", frame.minimized == true)
	FCF_MaximizeFrame(frame)
	ChatPlus_Settings.window.combatMinimize = false
	frame.GetLeft, frame.GetBottom, frame.GetWidth, frame.GetHeight, frame.SetPoint, frame.SetSize = nil, nil, nil, nil, nil, nil
	Mn:CancelTimer()
	C_Timer.NewTimer = nil
	W:ActivateSlot("all")
end

-- Name tooltips: guild members and friends get one, others nothing.
do
	local NT = CP:GetModule("NameTooltip")
	local guildian = { "Gerda-Blackmoore", "Offizier", 1, 60, "Krieger", "Orgrimmar", "Tank", "geheim", true, 0, "WARRIOR" }
	local away = { "Otto-Blackmoore", "Mitglied", 3, 42, "Jäger", "", "", "", false, 0, "HUNTER" }
	IsInGuild = function() return true end
	GetGuildInfo = function() return "Die Gilde" end
	GetNumGuildMembers = function() return 2 end
	GetGuildRosterInfo = function(i) return unpack(i == 1 and guildian or away) end
	GetGuildRosterLastOnline = function() return 0, 0, 3, 5 end
	C_GuildInfo = { CanViewOfficerNote = function() return false end }
	local savedNum = C_FriendList.GetNumFriends
	C_FriendList.GetNumFriends = function() return 0 end
	local savedBN = BNGetNumFriends
	BNGetNumFriends = function() return 0 end
	NT:GUILD_ROSTER_UPDATE()

	local lines = {}
	local tip = { AddLine = function(_, text) lines[#lines + 1] = text end }
	local key, character = NT:Resolve("player:Gerda-Blackmoore:12:GUILD")
	check("player link resolved", key == "Gerda-Blackmoore" and character == "Gerda-Blackmoore")
	check("guild member gets tooltip", NT:Fill(tip, key, character))
	local text = table.concat(lines, "\n")
	check("guild tooltip lines", text:find("Rang: Offizier", 1, true) and text:find("Stufe 60 Krieger", 1, true)
		and text:find("Orgrimmar", 1, true) and text:find("Tank", 1, true), text)
	check("officer note hidden without right", not text:find("geheim", 1, true))
	lines = {}
	C_GuildInfo.CanViewOfficerNote = function() return true end
	NT:Fill(tip, "Otto", "Otto")
	text = table.concat(lines, "\n")
	check("last online for offline member", text:find("vor 3 Tag", 1, true), text)
	lines = {}
	check("stranger gets no tooltip", not NT:Fill(tip, "Fremder", "Fremder") and #lines == 0)
	check("secret link ignored", NT:Resolve(secret) == nil)

	ChatPlus_Settings.links.nameTooltip = false
	check("option off by setting", ChatPlus_Settings.links.nameTooltip == false)
	ChatPlus_Settings.links.nameTooltip = true
	C_FriendList.GetNumFriends = savedNum
	BNGetNumFriends = savedBN
	IsInGuild = nil
	NT:GUILD_ROSTER_UPDATE()
end

print(("passed %d, failed %d"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
