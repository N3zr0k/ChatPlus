local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L
local Text = ChatPlus.Text
local Frames = ChatPlus.ChatFrames

-- Stores whispers per character and per conversation partner, and shows them again in the normal chat frames.
local History = ChatPlus:RegisterModule("History")

-- Our chat links. Everything after PERSON_PREFIX is the partner key (it may contain ":" itself).
local LINK_BASE = "addon:" .. ChatPlus.name .. ":"
History.SHOW_ALL_LINK = LINK_BASE .. "history"
History.PARTNERS_LINK = LINK_BASE .. "partners"
History.PERSON_PREFIX = LINK_BASE .. "person:"
-- Battle.net names in the replayed history: a click opens a whisper like Blizzard's BNplayer links.
History.TELL_PREFIX = LINK_BASE .. "tell:"

local EVENTS = {
	CHAT_MSG_WHISPER = { outgoing = false, chatType = "WHISPER" },
	CHAT_MSG_WHISPER_INFORM = { outgoing = true, chatType = "WHISPER_INFORM" },
	CHAT_MSG_BN_WHISPER = { outgoing = false, chatType = "BN_WHISPER", bn = true },
	CHAT_MSG_BN_WHISPER_INFORM = { outgoing = true, chatType = "BN_WHISPER_INFORM", bn = true },
}

-- Battle.net partners carry this prefix so a BattleTag can never collide with a character name.
local BN_PREFIX = "BN:"

----------------------------------------------------------------------
-- Storage
--
-- ChatPlus_History[character][partnerKey] = { c = classFile, bn = true|nil, u = unread, { t, m, o }, ... }
-- u counts incoming messages not read yet; WoW itself has no read state for chat lines. A counter instead of a
-- read time: two whispers within the same second would otherwise be indistinguishable.
-- One list per partner keeps "everything with Anna" cheap; the combined view merges the lists by time.
----------------------------------------------------------------------

local function CharacterKey()
	local name, realm
	if UnitFullName then
		name, realm = UnitFullName("player")
	end
	name = ChatPlus:SafeString(name) or ChatPlus:SafeString(UnitName and UnitName("player")) or "?"
	realm = ChatPlus:SafeString(realm) or ChatPlus:SafeString(GetRealmName and GetRealmName()) or "?"
	return name .. "-" .. (realm:gsub("%s", ""))
end

local function Trim(list)
	local max = ChatPlus.db.history.maxPerPartner
	local excess = #list - max
	if excess > 0 then
		-- One shift per overflow instead of table.remove(t, 1) per entry.
		for index = 1, #list - excess do
			list[index] = list[index + excess]
		end
		for index = #list, #list - excess + 1, -1 do
			list[index] = nil
		end
	end
end

-- Drops lines older than the kept days in every character's store. Conversations left empty go too, except favorites
-- (their tab stays). Returns the number of dropped lines.
function History:Prune()
	local days = tonumber(ChatPlus.db.history.keepDays) or 0
	if days <= 0 then
		return 0
	end
	local limit = time() - days * 86400
	local favorites = {}
	for _, key in ipairs(ChatPlus.db.window.favorites or {}) do
		favorites[key] = true
	end
	local dropped = 0
	for _, store in pairs(ChatPlus.historyDB) do
		if type(store) == "table" then
			for key, partner in pairs(store) do
				if type(partner) == "table" then
					-- Lines are sorted by time: count the old ones at the front and shift the rest down once.
					local old = 0
					while partner[old + 1] and (partner[old + 1].t or 0) < limit do
						old = old + 1
					end
					if old > 0 then
						local count = #partner
						for index = 1, count - old do
							partner[index] = partner[index + old]
						end
						for index = count, count - old + 1, -1 do
							partner[index] = nil
						end
						dropped = dropped + old
						partner.u = math.min(partner.u or 0, #partner)
					end
					if #partner == 0 and old > 0 and not favorites[key] then
						store[key] = nil
					end
				end
			end
		end
	end
	if dropped > 0 then
		ChatPlus:Fire("HistoryChanged")
		ChatPlus:Fire("UnreadChanged")
	end
	return dropped
end

-- Drops the oldest conversations that are not pinned above history.maxChats. Unread chats stay until read, so no
-- whisper is lost unseen. Returns the dropped keys; Window lets go of them via "ChatsPruned".
function History:PruneChats()
	local max = tonumber(ChatPlus.db.history.maxChats) or 0
	local dropped = {}
	if max <= 0 then
		return dropped
	end
	local favorites = {}
	for _, key in ipairs(ChatPlus.db.window.favorites or {}) do
		favorites[key] = true
	end
	local store = self:GetStore()
	local kept = 0
	for _, key in ipairs(self:GetPartners()) do
		if not favorites[key] then
			kept = kept + 1
			if kept > max and (store[key].u or 0) == 0 then
				store[key] = nil
				dropped[#dropped + 1] = key
			end
		end
	end
	if #dropped > 0 then
		ChatPlus:Debug("history: %d old chats dropped (limit %d)", #dropped, max)
		ChatPlus:Fire("HistoryChanged")
		ChatPlus:Fire("ChatsPruned", dropped)
	end
	return dropped
end

local function IsCensored(lineID)
	if type(lineID) ~= "number" or ChatPlus:IsSecret(lineID) or not (C_ChatInfo and C_ChatInfo.IsChatLineCensored) then
		return false
	end
	local ok, censored = pcall(C_ChatInfo.IsChatLineCensored, lineID)
	return ok and censored == true
end

-- Called after Blizzard's "show message" link uncensored a line (post-hook on C_ChatInfo.UncensorChatLine). Blizzard
-- only rewrites lines it added itself (it finds them by their event arguments); lines drawn by Chat+ and the stored
-- copy get the real text here. Returns true when a stored line was changed.
function History:Uncensor(lineID)
	if type(lineID) == "number" and C_ChatInfo and C_ChatInfo.GetChatLineText then
		local ok, text = pcall(C_ChatInfo.GetChatLineText, lineID)
		text = ok and ChatPlus:SafeString(text)
		if not text then
			return false
		end
		for key, partner in pairs(self:GetStore()) do
			if type(partner) == "table" then
				for index = #partner, 1, -1 do
					local entry = partner[index]
					if entry.lid == lineID then
						entry.m, entry.lid = text, nil
						ChatPlus:Fire("HistoryLineChanged", key)
						return true
					end
				end
			end
		end
	end
	return false
end

-- 0.1.0-alpha.1 kept one flat list per character with the partner in each entry.
local function Migrate(store)
	if #store == 0 then
		return
	end
	local flat = {}
	for index = 1, #store do
		flat[index] = store[index]
		store[index] = nil
	end
	for _, old in ipairs(flat) do
		local key = old.b and (BN_PREFIX .. old.b) or old.n or "?"
		local partner = store[key] or { bn = old.b and true or nil }
		partner.c = partner.c or old.c
		partner[#partner + 1] = { t = old.t, m = old.m, o = old.o }
		store[key] = partner
	end
end

-- The history is account-wide: one store for all characters under this key. Up to 0.1.18 every character had its
-- own store (key "Name-Realm"); those are folded into this one at login.
local ACCOUNT = "account"

-- Adds the lines of `source` to `dest`, sorted by time (equal times keep their order, dest first), and carries over
-- unread count, class and flags.
local function MergeInto(dest, source)
	local entries = {}
	for index = 1, #dest do
		entries[#entries + 1] = { e = dest[index], k = index }
	end
	for index = 1, #source do
		entries[#entries + 1] = { e = source[index], k = #dest + index }
	end
	table.sort(entries, function(a, b)
		if (a.e.t or 0) ~= (b.e.t or 0) then
			return (a.e.t or 0) < (b.e.t or 0)
		end
		return a.k < b.k
	end)
	for index, item in ipairs(entries) do
		dest[index] = item.e
	end
	Trim(dest)
	dest.u = (dest.u or 0) + (source.u or 0)
	dest.c = source.c or dest.c
	dest.bn = dest.bn or source.bn
	dest.mixed = dest.mixed or source.mixed
end

-- Folds the per-character stores of older versions into the account store. Returns the number of folded stores.
local function FoldCharacterStores(db)
	local account = db[ACCOUNT] or {}
	db[ACCOUNT] = account
	local folded = 0
	for key, store in pairs(db) do
		if key ~= ACCOUNT and type(store) == "table" then
			Migrate(store)
			-- The store key is the character that wrote the own lines in it ("Name-Realm").
			local writer = key:match("^([^%-]+)")
			for partnerKey, partner in pairs(store) do
				if type(partner) == "table" then
					for _, entry in ipairs(partner) do
						if entry.o and not entry.me then
							entry.me = writer
						end
					end
					if account[partnerKey] then
						MergeInto(account[partnerKey], partner)
					else
						account[partnerKey] = partner
					end
				end
			end
			db[key] = nil
			folded = folded + 1
		end
	end
	return folded
end

function History:GetStore(key)
	key = key or ACCOUNT
	local db = ChatPlus.historyDB
	db[key] = db[key] or {}
	return db[key]
end

function History:GetPartner(partnerKey)
	return self:GetStore()[partnerKey]
end

-- Partner keys sorted by their latest message, newest first.
function History:GetPartners()
	local keys = {}
	for key, partner in pairs(self:GetStore()) do
		if type(partner) == "table" and #partner > 0 then
			keys[#keys + 1] = key
		end
	end
	local store = self:GetStore()
	table.sort(keys, function(a, b)
		return store[a][#store[a]].t > store[b][#store[b]].t
	end)
	return keys
end

function History:DisplayName(partnerKey)
	if partnerKey:sub(1, #BN_PREFIX) == BN_PREFIX then
		local tag = partnerKey:sub(#BN_PREFIX + 1)
		return tag:match("^([^#]+)") or tag
	end
	return Ambiguate and Ambiguate(partnerKey, "short") or partnerKey
end

-- A name matches the full key ("Anna-Blackmoore", "Freund#1234") or its short form ("Anna", "Freund").
function History:Matches(partnerKey, query)
	query = query:lower()
	local key = partnerKey:lower()
	if key == query or key == (BN_PREFIX .. query):lower() then
		return true
	end
	local bare = key:sub(1, #BN_PREFIX) == BN_PREFIX:lower() and key:sub(#BN_PREFIX + 1) or key
	return bare == query or (bare:match("^([^%-#]+)") or bare) == query
end

-- Messages as one list, oldest first. `filter` is a name (see Matches), a partner key, or nil for everyone.
-- Each record is a new table: { t, m, o, p = partnerKey, c = classFile, bn = bool }.
function History:GetEntries(filter)
	local records = {}
	for key, partner in pairs(self:GetStore()) do
		if type(partner) == "table" and (not filter or key == filter or self:Matches(key, filter)) then
			for index = 1, #partner do
				local entry = partner[index]
				records[#records + 1] = { t = entry.t, m = entry.m, o = entry.o, p = key, c = partner.c, bn = partner.bn, i = index,
					ch = entry.ch, cc = entry.cc, mx = partner.mixed }
			end
		end
	end
	-- Same second: keep the order within a conversation.
	table.sort(records, function(a, b)
		if a.t ~= b.t then
			return a.t < b.t
		end
		if a.p ~= b.p then
			return a.p < b.p
		end
		return a.i < b.i
	end)
	return records
end

function History:Count()
	local count, partners = 0, 0
	for _, partner in pairs(self:GetStore()) do
		if type(partner) == "table" and #partner > 0 then
			count = count + #partner
			partners = partners + 1
		end
	end
	return count, partners
end

----------------------------------------------------------------------
-- Unread
----------------------------------------------------------------------

function History:Unread(partnerKey)
	local partner = self:GetStore()[partnerKey]
	return type(partner) == "table" and partner.u or 0
end

function History:UnreadTotal()
	local total = 0
	for key, partner in pairs(self:GetStore()) do
		if type(partner) == "table" then
			total = total + self:Unread(key)
		end
	end
	return total
end

-- Without a key every conversation counts as read.
function History:MarkRead(partnerKey)
	local changed = false
	for key, partner in pairs(self:GetStore()) do
		if type(partner) == "table" and (not partnerKey or key == partnerKey) and (partner.u or 0) > 0 then
			partner.u = 0
			changed = true
		end
	end
	if changed then
		ChatPlus:Fire("UnreadChanged")
	end
end

-- Without a key the whole history (all characters) is deleted.
function History:Clear(partnerKey)
	if partnerKey then
		self:GetStore()[partnerKey] = nil
	else
		ChatPlus.historyDB[ACCOUNT] = {}
	end
	ChatPlus:Fire("HistoryChanged")
	ChatPlus:Fire("UnreadChanged")
end

local function ClassOf(guid)
	guid = ChatPlus:SafeString(guid)
	if not (guid and GetPlayerInfoByGUID) then
		return nil
	end
	local ok, _, classFile = pcall(GetPlayerInfoByGUID, guid)
	return ok and ChatPlus:SafeString(classFile) or nil
end

-- Battle.net names reach addons only as protected strings; the BattleTag is plain text and survives a session.
local function BattleTagOf(bnSenderID)
	if ChatPlus:IsSecret(bnSenderID) or type(bnSenderID) ~= "number" then
		return nil
	end
	if C_BattleNet and C_BattleNet.GetAccountInfoByID then
		local ok, info = pcall(C_BattleNet.GetAccountInfoByID, bnSenderID)
		if ok and type(info) == "table" then
			return ChatPlus:SafeString(info.battleTag)
		end
	end
	if BNGetFriendInfoByID then
		local ok, _, _, battleTag = pcall(BNGetFriendInfoByID, bnSenderID)
		return ok and ChatPlus:SafeString(battleTag) or nil
	end
end
History.BattleTagOf = BattleTagOf

function History:OnWhisper(event, text, sender, _, _, _, _, _, _, _, _, lineID, guid, bnSenderID)
	local settings = ChatPlus.db.history
	local info = EVENTS[event]
	if not (settings.enabled and info and self.key) then
		return
	end
	if info.bn and not settings.battleNet then
		return
	end
	-- Whispers in restricted situations arrive as secret values; they cannot be stored and are skipped.
	text = ChatPlus:SafeString(text)
	if not text then
		ChatPlus:Debug("history: skipped secret whisper (%s)", event)
		return
	end
	local key, character
	if info.bn then
		key = BN_PREFIX .. (BattleTagOf(bnSenderID) or "?")
	else
		key = ChatPlus:SafeString(sender) or "?"
		-- A favorite Battle.net friend's character joins that friend's conversation; the entry keeps the character.
		local merged = ChatPlus.Friends:MergeKey(key)
		if merged ~= key then
			character = Ambiguate and Ambiguate(key, "none") or key
			key = merged
		end
	end
	local store = self:GetStore()
	local partner = store[key] or { bn = (info.bn or key:sub(1, #BN_PREFIX) == BN_PREFIX) or nil }
	store[key] = partner
	if not info.bn then
		-- The class of the character just seen, also for a merged Battle.net conversation.
		partner.c = ClassOf(guid) or partner.c
	end
	-- Lines through a character keep that character's class for its name color.
	local entry = { t = time(), m = text, o = info.outgoing or nil, ch = character, cc = character and ClassOf(guid) or nil }
	-- Censored whisper: the text is Blizzard's notice with the "show message" link. The line ID lets Uncensor put the
	-- real text in once the link is clicked (only valid in this session).
	if IsCensored(lineID) then
		entry.lid = lineID
	end
	if character then
		partner.mixed = true
	end
	if info.outgoing then
		entry.me, entry.mc = self:OwnCharacter(info.bn)
	end
	partner[#partner + 1] = entry
	Trim(partner)
	if not info.outgoing then
		partner.u = (partner.u or 0) + 1
	end
	ChatPlus:Fire("WhisperStored", key, { t = entry.t, m = entry.m, o = entry.o, p = key, c = partner.c, bn = partner.bn })
	-- Whoever answers has read what came before.
	if info.outgoing then
		self:MarkRead(key)
	else
		ChatPlus:Fire("UnreadChanged")
	end
end

-- Character conversations of a favorite Battle.net friend's current character move into the friend's conversation
-- (Friends:MergeKey decides). Runs at login, when friend data changes and when a favorite is pinned, so the
-- character's own tab disappears. Returns the moved keys as { [from] = to }.
function History:MergeConversations()
	local store, moved = self:GetStore(), {}
	for key, source in pairs(store) do
		if type(source) == "table" and key:sub(1, #BN_PREFIX) ~= BN_PREFIX then
			local target = ChatPlus.Friends:MergeKey(key)
			if target and target ~= key then
				moved[key] = target
			end
		end
	end
	for from, to in pairs(moved) do
		local source = store[from]
		local dest = store[to] or { bn = true }
		store[to] = dest
		-- Moved lines remember the character they went through.
		local character = Ambiguate and Ambiguate(from, "none") or from
		for index = 1, #source do
			source[index].ch = source[index].ch or character
		end
		MergeInto(dest, source)
		dest.mixed = true
		store[from] = nil
	end
	if next(moved) then
		ChatPlus:Fire("HistoryChanged")
		ChatPlus:Fire("UnreadChanged")
	end
	return moved
end

function History:ClassOf(guid)
	return ClassOf(guid)
end

-- Partner key for a name from a menu or command: an existing conversation if one matches, else "Name-Realm".
function History:ResolvePartner(name, realm)
	name = ChatPlus:SafeString(name)
	if not name or name == "" then
		return nil
	end
	realm = ChatPlus:SafeString(realm)
	local full = name
	if not name:find("-", 1, true) and realm and realm ~= "" then
		full = name .. "-" .. realm:gsub("%s", "")
	end
	if self:GetStore()[full] then
		return full
	end
	for _, key in ipairs(self:GetPartners()) do
		if self:Matches(key, full) then
			return key
		end
	end
	for _, key in ipairs(self:GetPartners()) do
		if self:Matches(key, name) then
			return key
		end
	end
	if not full:find("-", 1, true) then
		local own = GetNormalizedRealmName and ChatPlus:SafeString(GetNormalizedRealmName())
		full = own and (full .. "-" .. own) or full
	end
	return full
end

function History:BattleNetKey(bnetAccountID)
	local tag = BattleTagOf(bnetAccountID)
	return tag and (BN_PREFIX .. tag) or nil
end

----------------------------------------------------------------------
-- Rendering
----------------------------------------------------------------------

local function ChatColor(chatType)
	local info = ChatTypeInfo and ChatTypeInfo[chatType]
	if info and type(info.r) == "number" then
		return info.r, info.g, info.b
	end
	return 1, 0.5, 1
end

local function TimestampFormat()
	local format = ChatPlus:GetTimeFormat()
	if format ~= "none" then
		return format
	end
	return ChatPlus.db.display.replayTime .. " "
end

function History:TimestampFormat()
	return TimestampFormat()
end

-- Text in a class color (classFile like "MAGE"); unchanged without a known class.
local function ClassColored(text, classFile)
	local color = classFile and C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(classFile)
	if color and color.GenerateHexColor then
		return "|c" .. color:GenerateHexColor() .. text .. "|r"
	elseif classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] then
		local raid = RAID_CLASS_COLORS[classFile]
		local hex = raid.colorStr or ("ff%02x%02x%02x"):format(raid.r * 255, raid.g * 255, raid.b * 255)
		return "|c" .. hex .. text .. "|r"
	end
	return text
end

local function PlayerLink(entry)
	local name = entry.p or "?"
	local short = Ambiguate and Ambiguate(name, "short") or name
	-- The link target is what a click whispers: the bare name (Forever has no real realms). Right-click keeps
	-- Blizzard's player menu.
	name = ChatPlus.Friends:WhisperName(name)
	-- Names with a space (Forever) break Blizzard's player link whisper ("/w Name" is parsed up to the space); they
	-- get Chat+'s own whisper link instead, without Blizzard's right-click menu.
	if name:find(" ", 1, true) then
		return "|H" .. History.TELL_PREFIX .. name .. "|h" .. ClassColored("[" .. short .. "]", entry.c) .. "|h"
	end
	return "|Hplayer:" .. name .. "|h" .. ClassColored("[" .. short .. "]", entry.c) .. "|h"
end

-- `classFile` colors the name (own lines: the class the friend plays); otherwise it takes the line color.
local function BattleNetName(entry, classFile)
	-- Name part of the BattleTag; the number would only clutter the chat line.
	return "|H" .. History.TELL_PREFIX .. entry.p .. "|h" .. ClassColored("[" .. History:DisplayName(entry.p) .. "]", classFile) .. "|h"
end

-- Own Battle.net account name: on Battle.net the player writes as the account, not as the character. Only the name
-- part of the BattleTag, like the partner side. nil when Battle.net is unreachable (offline, API missing).
local function OwnBattleNetName()
	if not BNGetInfo then
		return nil
	end
	local ok, _, battleTag = pcall(BNGetInfo)
	local tag = ok and ChatPlus:SafeString(battleTag)
	if not tag or tag == "" then
		return nil
	end
	return tag:match("^([^#]+)") or tag
end
History.OwnBattleNetName = OwnBattleNetName

-- Own writer for own lines, stored with the line since the history is account-wide: the character with its class,
-- or for lines sent over Battle.net (`battleNet`) the account name without class.
local function OwnCharacter(battleNet)
	if battleNet then
		local account = OwnBattleNetName()
		if account then
			return account, nil
		end
	end
	local name = ChatPlus:SafeString(UnitName and UnitName("player")) or "?"
	local _, classFile = nil, nil
	if UnitClass then
		_, classFile = UnitClass("player")
	end
	return name, ChatPlus:SafeString(classFile)
end

local function Link(target, label)
	return ChatPlus:Colorize("|H" .. target .. "|h[" .. label .. "]|h", "link")
end

-- Same wording as Blizzard's own whisper lines, from the game's global strings.
-- In a conversation that mixes Battle.net and character whispers, each line says which way it went: the WoW icon
-- with the character name, or the Battle.net icon. Character lines also keep the character whisper color.
local CHARACTER_ICON = "|TInterface\\FriendsFrame\\Battlenet-WoWicon:0|t "
local BATTLENET_ICON = "|TInterface\\FriendsFrame\\Battlenet-Battleneticon:0|t "

-- Who a line is with: the character (with the WoW icon) for lines that went through a character in a merged chat,
-- the Battle.net name otherwise (with the Battle.net icon in a merged chat), or the player.
local function Recipient(entry)
	if entry.ch then
		return PlayerLink({ p = entry.ch, c = entry.cc or entry.c }), (entry.o and (CHAT_WHISPER_INFORM_GET or "To %s: ") or (CHAT_WHISPER_GET or "%s whispers: ")), CHARACTER_ICON
	elseif entry.bn then
		return BattleNetName(entry), (entry.o and (CHAT_BN_WHISPER_INFORM_GET or "To %s: ") or (CHAT_BN_WHISPER_GET or "%s whispers: ")), entry.mx and BATTLENET_ICON or ""
	end
	return PlayerLink(entry), (entry.o and (CHAT_WHISPER_INFORM_GET or "To %s: ") or (CHAT_WHISPER_GET or "%s whispers: ")), ""
end

local function OwnChatType(entry)
	return (entry.bn and not entry.ch) and "BN_WHISPER_INFORM" or "WHISPER_INFORM"
end

function History:FormatEntry(entry, timeFormat)
	local chatType
	if entry.bn and not entry.ch then
		chatType = entry.o and "BN_WHISPER_INFORM" or "BN_WHISPER"
	else
		chatType = entry.o and "WHISPER_INFORM" or "WHISPER"
	end
	local who, pattern, icon = Recipient(entry)
	local message = entry.m
	if ChatPlus.db.links.urls then
		message = Text:Linkify(message)
	end
	local stamp = ChatPlus:Colorize(date(timeFormat, entry.t), "neutralDark")
	return stamp .. icon .. pattern:format(who) .. message, ChatColor(chatType)
end

-- Own whisper in the Chat+ window (right-aligned): "<source icon> Me to Target: message  time". The icon tells the
-- way (WoW character or Battle.net), both names stand in their class colors, the text in the configured whisper
-- color of that way. The own character is the one stored with the line.
function History:FormatOwn(entry, timeFormat)
	local message = entry.m
	if ChatPlus.db.links.urls then
		message = Text:Linkify(message)
	end
	-- Lines folded in 0.1.19 before the writer was recorded have no own character: "To Target:" without a name
	-- rather than the character logged in now.
	local target, icon
	if entry.ch then
		target, icon = PlayerLink({ p = entry.ch, c = entry.cc or entry.c }), CHARACTER_ICON
	elseif entry.bn then
		-- Battle.net lines go to an account, not a character: no class colors, everything in the Battle.net color.
		target, icon = BattleNetName(entry), BATTLENET_ICON
	else
		target, icon = PlayerLink(entry), CHARACTER_ICON
	end
	local stamp = ChatPlus:Colorize(strtrim and strtrim(date(timeFormat, entry.t)) or date(timeFormat, entry.t), "neutralDark")
	local head
	local battleNet = entry.bn and not entry.ch
	-- Battle.net lines show the account name, also for older lines stored with the character that sent them.
	local writer = battleNet and OwnBattleNetName() or entry.me
	if writer then
		head = L.OWN_LINE:format(battleNet and writer or ClassColored(writer, entry.mc), target)
	else
		head = (CHAT_WHISPER_INFORM_GET or "To %s: "):format(target)
	end
	return icon .. head .. message .. "  " .. stamp, ChatColor(OwnChatType(entry))
end

-- Own writer fields for a new own line (also used for live lines in the Chat+ window); `battleNet` for lines sent
-- over Battle.net.
function History:OwnCharacter(battleNet)
	return OwnCharacter(battleNet)
end

-- Frames that show whispers; without any, the default chat frame gets the history.
-- Frames that show whispers. `strict` (automatic replay after login): no fallback, so with whispers moved to the
-- Chat+ window the general chat stays free of the history. Requested histories fall back to the default frame.
local function TargetFrames(strict)
	local targets = {}
	Frames:Each(function(frame)
		-- The Chat+ window shows its own history per tab.
		if frame ~= ChatPlus.windowFrame and (Frames:ContainsGroup(frame, "WHISPER") or Frames:ContainsGroup(frame, "BN_WHISPER")) then
			targets[#targets + 1] = frame
		end
	end)
	if #targets == 0 and DEFAULT_CHAT_FRAME and not strict then
		targets[1] = DEFAULT_CHAT_FRAME
	end
	return targets
end

-- Writes the last `count` entries (all if nil) into the given frames, with a date line whenever the day changes.
-- `filter` limits the output to one partner (name or key, see GetEntries).
-- Line before the first unread whisper of a person's tab; Window removes it again after a while.
function History:NewMessagesLine()
	return "|cffff4040———— " .. L.NEW_MESSAGES .. " ————|r"
end

-- `unread`: number of unread incoming lines of the shown person; a "new messages" line goes before the first of them.
function History:Show(count, frames, filter, unread)
	local entries = self:GetEntries(filter)
	frames = frames or TargetFrames()
	local first = count and math.max(#entries - count + 1, 1) or 1
	local shown = #entries - first + 1
	local timeFormat = TimestampFormat()
	local showDates = ChatPlus.db.display.dateLine
	local primary = ChatPlus.colors.primary

	local title = ChatPlus:Colorize(ChatPlus.title, "primary") .. " "
	local header
	if shown <= 0 then
		header = title .. (filter and L.HISTORY_EMPTY_PERSON:format(filter) or L.HISTORY_EMPTY)
	else
		if filter then
			header = title .. L.HISTORY_HEADER_PERSON:format(self:DisplayName(entries[1].p), shown, #entries)
		else
			header = title .. L.HISTORY_HEADER:format(shown, #entries)
		end
		if shown < #entries then
			local target = filter and (self.PERSON_PREFIX .. entries[1].p) or self.SHOW_ALL_LINK
			header = header .. "  " .. Link(target, L.HISTORY_SHOW_ALL)
		end
		header = header .. "  " .. Link(self.PARTNERS_LINK, L.HISTORY_PARTNERS)
	end
	-- First unread line: walk back over the newest incoming lines.
	local newIndex
	if unread and unread > 0 then
		local left = unread
		for index = #entries, first, -1 do
			if not entries[index].o then
				left = left - 1
				if left == 0 then
					newIndex = index
					break
				end
			end
		end
		newIndex = newIndex or first
	end
	for _, frame in ipairs(frames) do
		frame:AddMessage(header, primary.r, primary.g, primary.b)
		local lastDay
		for index = first, #entries do
			local entry = entries[index]
			local day = Text:DayKey(entry.t)
			if showDates and day ~= lastDay then
				frame:AddMessage(Text:DateLine(entry.t))
			end
			lastDay = day
			if index == newIndex then
				frame:AddMessage(self:NewMessagesLine())
			end
			-- Chat+ window in messenger look: own whispers right in the class color with the time last, the others
			-- left; both wrapped at three quarters of the width.
			if frame == ChatPlus.windowFrame and ChatPlus.db.window.ownRight then
				if entry.o then
					local line, r, g, b = self:FormatOwn(entry, timeFormat)
					ChatPlus.ChatFrames:AddMessengerLines(frame, line, r, g, b, true)
				else
					local line, r, g, b = self:FormatEntry(entry, timeFormat)
					ChatPlus.ChatFrames:AddMessengerLines(frame, line, r, g, b, false)
				end
			else
				frame:AddMessage(self:FormatEntry(entry, timeFormat))
			end
		end
		if shown > 0 then
			frame:AddMessage(ChatPlus:Colorize(L.HISTORY_FOOTER, "neutralDark"))
		end
		ChatPlus:Fire("HistoryShown", frame, lastDay)
	end
	return newIndex ~= nil
end

-- Opening a history on request counts as reading it; the automatic replay after login does not.
function History:ShowAll()
	self:Show(nil)
	self:MarkRead()
end

function History:ShowPerson(name)
	self:Show(nil, nil, name)
	for _, key in ipairs(self:GetPartners()) do
		if key == name or self:Matches(key, name) then
			self:MarkRead(key)
		end
	end
end

-- Clickable list of everyone with stored whispers, newest conversation first.
function History:ShowPartners(frames)
	frames = frames or TargetFrames()
	local keys = self:GetPartners()
	local store = self:GetStore()
	local primary = ChatPlus.colors.primary
	for _, frame in ipairs(frames) do
		frame:AddMessage(ChatPlus:Colorize(ChatPlus.title, "primary") .. " " .. L.HISTORY_PARTNERS_HEADER:format(#keys), primary.r, primary.g, primary.b)
		for _, key in ipairs(keys) do
			local partner = store[key]
			local line = Link(self.PERSON_PREFIX .. key, self:DisplayName(key)) .. "  "
				.. ChatPlus:Colorize(L.HISTORY_PARTNER_LINE:format(#partner, Text:FormatDay(partner[#partner].t)), "neutralDark")
			frame:AddMessage(line)
		end
	end
end

-- Clicks on the links in header and partner list. Returns true when the link was ours.
function History:HandleLink(link)
	if link == self.SHOW_ALL_LINK then
		self:ShowAll()
	elseif link == self.PARTNERS_LINK then
		self:ShowPartners()
	elseif link:sub(1, #self.TELL_PREFIX) == self.TELL_PREFIX then
		ChatPlus.Friends:Whisper(link:sub(#self.TELL_PREFIX + 1))
	elseif link:sub(1, #self.PERSON_PREFIX) == self.PERSON_PREFIX then
		local key = link:sub(#self.PERSON_PREFIX + 1)
		-- With the Chat+ window the person opens there (favorite tab or switch slot), otherwise in the chat.
		local window = ChatPlus:GetModule("Window")
		if window and ChatPlus.db.window.enabled then
			window:Open(key)
		else
			self:ShowPerson(key)
		end
	else
		return false
	end
	return true
end

----------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------

function History:OnInitialize()
	for event in pairs(EVENTS) do
		ChatPlus:RegisterModuleEvent(self, event, "OnWhisper")
	end
	ChatPlus:RegisterModuleEvent(self, "PLAYER_ENTERING_WORLD")
	if C_ChatInfo and type(C_ChatInfo.UncensorChatLine) == "function" then
		hooksecurefunc(C_ChatInfo, "UncensorChatLine", function(lineID)
			self:Uncensor(lineID)
		end)
	end
end

function History:OnEnable()
	-- The character key only tells that the history is ready (Broker, Options); lines are stored account-wide.
	self.key = CharacterKey()
	local folded = FoldCharacterStores(ChatPlus.historyDB)
	if folded > 0 then
		ChatPlus:Debug("history: %d character stores folded into the account history", folded)
	end
	local store = self:GetStore()
	for _, partner in pairs(store) do
		if type(partner) == "table" then
			Trim(partner)
		end
	end
	self:Prune()
	self:PruneChats()
end

function History:PLAYER_ENTERING_WORLD(_, isInitialLogin, isReloadingUi)
	if self.replayed or not (isInitialLogin or isReloadingUi) then
		return
	end
	self.replayed = true
	if not (ChatPlus.db.history.enabled and ChatPlus.db.history.replay) then
		return
	end
	-- Chat windows get their message groups from the server after login; a short delay lets that settle,
	-- otherwise the history would land in the default frame only.
	C_Timer.After(2, function()
		local frames = TargetFrames(true)
		if #frames > 0 then
			self:Show(ChatPlus.db.history.replayCount, frames)
		end
	end)
end
