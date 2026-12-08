local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L

-- Friend lookup for conversation partners: WoW friend list and Battle.net friends (also through the character a
-- Battle.net friend is playing). Read live from the game; nothing is cached across events.
local Friends = {}
ChatPlus.Friends = Friends

local BN_PREFIX = "BN:"

----------------------------------------------------------------------
-- Class colors
----------------------------------------------------------------------

-- Friend APIs give the localized class name; colors need the class file ("MAGE").
local classFiles

local function ClassFileOf(localized)
	localized = ChatPlus:SafeString(localized)
	if not localized then
		return nil
	end
	if not classFiles then
		classFiles = {}
		for _, list in ipairs({ LOCALIZED_CLASS_NAMES_MALE, LOCALIZED_CLASS_NAMES_FEMALE }) do
			if type(list) == "table" then
				for file, name in pairs(list) do
					classFiles[name] = file
				end
			end
		end
		if C_CreatureInfo and C_CreatureInfo.GetClassInfo and GetNumClasses then
			for id = 1, GetNumClasses() do
				local info = C_CreatureInfo.GetClassInfo(id)
				if info and info.className and info.classFile then
					classFiles[info.className] = info.classFile
				end
			end
		end
	end
	return classFiles[localized]
end

function Friends:ClassColor(classFile)
	if not classFile then
		return nil
	end
	local color = C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(classFile)
	if color then
		return color
	end
	return RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
end

----------------------------------------------------------------------
-- Lookup
----------------------------------------------------------------------

-- Chat+ runs in WoW Forever only, which has no real realms: characters are told apart by name, the realm part of
-- a sender ("Name-Realm") is ignored.
local function BareName(name)
	return name:match("^([^%-]+)%-") or name
end

local function SameCharacter(key, name)
	name = ChatPlus:SafeString(name)
	if not name or name == "" then
		return false
	end
	return BareName(key):lower() == BareName(name):lower()
end

local function FindWoWFriend(key)
	if not (C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex) then
		return nil
	end
	for index = 1, C_FriendList.GetNumFriends() or 0 do
		local info = C_FriendList.GetFriendInfoByIndex(index)
		if info and SameCharacter(key, info.name) then
			return {
				kind = "wow",
				index = index,
				online = info.connected and true or false,
				status = not info.connected and "offline" or (info.afk and "afk") or (info.dnd and "dnd") or "online",
				info = info,
				classFile = info.connected and ClassFileOf(info.className) or nil,
			}
		end
	end
end

local function FindBattleNetFriend(key)
	if not (C_BattleNet and C_BattleNet.GetFriendAccountInfo and BNGetNumFriends) then
		return nil
	end
	local tag = key:sub(1, #BN_PREFIX) == BN_PREFIX and key:sub(#BN_PREFIX + 1) or nil
	for index = 1, (BNGetNumFriends()) or 0 do
		local account = C_BattleNet.GetFriendAccountInfo(index)
		if account then
			local game = account.gameAccountInfo or {}
			local byTag = tag and ChatPlus:SafeString(account.battleTag) == tag
			-- A character whisper from someone who is a Battle.net friend counts as that friend too.
			local byCharacter = not tag and game.clientProgram == "WoW" and SameCharacter(key, game.characterName)
			if byTag or byCharacter then
				local playingWoW = game.isOnline and game.clientProgram == "WoW"
				-- Same rule as the friend list: away or busy on the account or in the game.
				local online = account.gameAccountInfo and game.isOnline
				local status = not online and "offline"
					or ((account.isAFK or game.isGameAFK) and "afk")
					or ((account.isDND or game.isGameBusy) and "dnd")
					or "online"
				return {
					kind = "bnet",
					index = index,
					online = online and true or false,
					status = status,
					account = account,
					classFile = playingWoW and ClassFileOf(game.className) or nil,
				}
			end
		end
	end
end

-- nil when the partner is no friend; otherwise { kind = "wow"|"bnet", index, online, status, classFile (currently played) }.
-- status: "online", "afk", "dnd" or "offline".
function Friends:Find(key)
	if not key or key == "all" then
		return nil
	end
	local ok, result = pcall(function()
		return FindBattleNetFriend(key) or (key:sub(1, #BN_PREFIX) ~= BN_PREFIX and FindWoWFriend(key)) or nil
	end)
	if not ok then
		ChatPlus:Debug("friends: %s", tostring(result))
		return nil
	end
	return result
end

-- Blizzard's status icons from the friend list; paths copied as fallback for clients without the globals.
local STATUS_ICONS = {
	online = FRIENDS_TEXTURE_ONLINE or "Interface\\FriendsFrame\\StatusIcon-Online",
	afk = FRIENDS_TEXTURE_AFK or "Interface\\FriendsFrame\\StatusIcon-Away",
	dnd = FRIENDS_TEXTURE_DND or "Interface\\FriendsFrame\\StatusIcon-DnD",
	offline = FRIENDS_TEXTURE_OFFLINE or "Interface\\FriendsFrame\\StatusIcon-Offline",
}

function Friends:StatusIcon(friend)
	return friend and STATUS_ICONS[friend.status] or nil
end

----------------------------------------------------------------------
-- Tooltip
----------------------------------------------------------------------

-- Own lines in GameTooltip with the same content as Blizzard's friend tooltip. Blizzard's FriendsTooltip is not
-- touched: calling FriendsListButtonMixin:OnEnter or reparenting the tooltip from addon code taints the friend list,
-- which then fails to call the protected C_BattleNet.SearchFriends (ADDON_ACTION_FORBIDDEN).
local GREY, WHITE, NOTE = 0.6, 1, { r = 1, g = 0.82, b = 0 }

local function Plain(value)
	value = ChatPlus:SafeString(value)
	return value ~= "" and value or nil
end

local function StatusText(friend)
	return ({ online = L.FRIEND_ONLINE, afk = L.FRIEND_AWAY, dnd = L.FRIEND_BUSY, offline = L.FRIEND_OFFLINE })[friend.status]
end

-- Blizzard's faction icons from the friend list (exist in every client since Classic).
local FACTION_ICONS = {
	Alliance = "Interface\\FriendsFrame\\PlusManz-Alliance",
	Horde = "Interface\\FriendsFrame\\PlusManz-Horde",
}

local function AddCharacter(tooltip, name, level, className, classFile, faction)
	if not name then
		return
	end
	local color = Friends:ClassColor(classFile)
	local line = name
	if level and className then
		line = L.FRIEND_CHARACTER:format(name, tostring(level), className)
	end
	local icon = faction and FACTION_ICONS[faction]
	if icon then
		line = "|T" .. icon .. ":14:14|t " .. line
	end
	if color then
		tooltip:AddLine(line, color.r, color.g, color.b)
	else
		tooltip:AddLine(line, WHITE, WHITE, WHITE)
	end
end

function Friends:AddTooltipLines(tooltip, friend)
	if not friend then
		return
	end
	local icon = self:StatusIcon(friend)
	local status = StatusText(friend)
	if status then
		tooltip:AddLine((icon and ("|T" .. icon .. ":0|t ") or "") .. status, GREY, GREY, GREY)
	end
	local note
	if friend.kind == "wow" and friend.info then
		local info = friend.info
		if friend.online then
			-- Friend list entries are always on the own faction.
			local own = UnitFactionGroup and Plain((UnitFactionGroup("player")))
			AddCharacter(tooltip, Plain(info.name), info.level, Plain(info.className), friend.classFile, own)
			local area = Plain(info.area)
			if area then
				tooltip:AddLine(area, GREY, GREY, GREY)
			end
		end
		note = Plain(info.notes)
	elseif friend.kind == "bnet" and friend.account then
		local account = friend.account
		local game = account.gameAccountInfo or {}
		-- accountName is a protected |K string: shown as is, never cut or compared.
		local accountName = Plain(account.accountName)
		local tag = Plain(account.battleTag)
		if accountName or tag then
			tooltip:AddLine(accountName and tag and (accountName .. " |cff999999(" .. tag .. ")|r") or accountName or tag, WHITE, WHITE, WHITE)
		end
		if friend.online then
			if game.clientProgram == "WoW" then
				AddCharacter(tooltip, Plain(game.characterName), game.characterLevel, Plain(game.className), friend.classFile,
					Plain(game.factionName))
				local area, realm = Plain(game.areaName), Plain(game.realmDisplayName) or Plain(game.realmName)
				if area or realm then
					tooltip:AddLine(area and realm and (area .. " - " .. realm) or area or realm, GREY, GREY, GREY)
				end
			else
				local presence = Plain(game.richPresence)
				if presence then
					tooltip:AddLine(presence, GREY, GREY, GREY)
				end
			end
		end
		local broadcast = Plain(account.customMessage)
		if broadcast then
			tooltip:AddLine(broadcast, 0.35, 0.75, 1, true)
		end
		note = Plain(account.note)
	end
	if note then
		tooltip:AddLine(note, NOTE.r, NOTE.g, NOTE.b, true)
	end
end

----------------------------------------------------------------------
-- Whisper
----------------------------------------------------------------------

-- A character whisper only reaches someone online in WoW in the same game version and region, on the own faction
-- (confirmed in Forever: the other faction does not get it). Other versions such as Retail or Classic answer "no
-- player named ... online". Forever has no real realms, so neither realm nor realmID is checked.
-- Second result "faction" when only the faction stands in the way.
local function CanWhisperCharacter(game)
	if not (game.isOnline and game.clientProgram == "WoW") then
		return false
	end
	if WOW_PROJECT_ID and game.wowProjectID and game.wowProjectID ~= WOW_PROJECT_ID then
		return false
	end
	if game.isInCurrentRegion == false then
		return false
	end
	local theirs = ChatPlus:SafeString(game.factionName)
	local own = UnitFactionGroup and ChatPlus:SafeString((UnitFactionGroup("player")))
	if theirs and own and theirs ~= own then
		return false, "faction"
	end
	return true
end

-- Name to whisper a character by: always the bare name (Forever has no real realms; "Name-Realm" answers
-- "no player named ... online").
function Friends:WhisperName(key)
	return BareName(key)
end

-- Where a whisper to the partner can go: { bn = account name (protected |K string) or nil,
-- character = bare character name or nil }. A Battle.net friend playing WoW has both.
function Friends:WhisperTargets(key)
	local targets = {}
	if not key or key == "all" then
		return targets
	end
	local isBattleNet = key:sub(1, #BN_PREFIX) == BN_PREFIX
	if not isBattleNet then
		targets.character = self:WhisperName(key)
	end
	local friend = self:Find(key)
	local account = friend and friend.account
	if account then
		local name = account.accountName
		if name and not ChatPlus:IsSecret(name) then
			targets.bn = name
		end
		local game = account.gameAccountInfo or {}
		local ok, reason = CanWhisperCharacter(game)
		local character = Plain(game.characterName)
		if ok and character and not targets.character then
			targets.character = BareName(character)
		elseif reason == "faction" and character then
			-- The friend's current character is on the other faction: no character whisper, not even by its key.
			targets.otherFaction = BareName(character)
			if targets.character and BareName(targets.character):lower() == BareName(character):lower() then
				targets.character = nil
			end
		end
	end
	return targets
end

-- Whispers from or to a character that a Battle.net friend is playing go into that friend's conversation when the
-- friend is a Chat+ favorite, so one person keeps one tab. Otherwise the character key stays.
function Friends:MergeKey(key)
	if not key or key:sub(1, #BN_PREFIX) == BN_PREFIX then
		return key
	end
	local ok, friend = pcall(FindBattleNetFriend, key)
	local tag = ok and friend and friend.account and Plain(friend.account.battleTag)
	if not tag then
		return key
	end
	local merged = BN_PREFIX .. tag
	for _, favorite in ipairs(ChatPlus.db.window.favorites or {}) do
		if favorite == merged then
			return merged
		end
	end
	return key
end

-- Edit box that Enter opens (same choice as Blizzard's OpenChat without a frame).
local function EnterBox()
	local choose = ChatFrameUtil and ChatFrameUtil.ChooseBoxForSend
	local ok, box = pcall(choose or function() return DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox end)
	if ok and box and box.SetAttribute and box.GetAttribute then
		return box
	end
end

-- Prepares the whisper without opening the input: the next Enter starts a whisper to the partner (Battle.net for
-- Battle.net partners, the character otherwise). Chat type and sticky type are set like Blizzard's SendTell does,
-- so a deactivation in between does not reset it. The box's previous types are kept for ResetPrimedWhisper.
-- Returns true when a target was set.
function Friends:PrimeWhisper(key)
	local box = EnterBox()
	if not box or not key or key == "all" then
		return false
	end
	local targets = self:WhisperTargets(key)
	local isBattleNet = key:sub(1, #BN_PREFIX) == BN_PREFIX
	local chatType, target
	if isBattleNet and targets.bn then
		chatType, target = "BN_WHISPER", targets.bn
	elseif targets.character then
		chatType, target = "WHISPER", targets.character
	else
		return false
	end
	if not self.primed then
		self.primed = { box = box, chatType = box:GetAttribute("chatType"), stickyType = box:GetAttribute("stickyType"),
			tellTarget = box:GetAttribute("tellTarget") }
	end
	box:SetAttribute("chatType", chatType)
	box:SetAttribute("stickyType", chatType)
	box:SetAttribute("tellTarget", target)
	return true
end

-- Gives the edit box back the chat type it had before the first PrimeWhisper (tab "All"). Left alone when the user
-- changed it since (no longer the primed whisper).
function Friends:ResetPrimedWhisper()
	local primed = self.primed
	if not primed then
		return
	end
	self.primed = nil
	local box = primed.box
	local current = box:GetAttribute("chatType")
	if current == "WHISPER" or current == "BN_WHISPER" then
		box:SetAttribute("chatType", primed.chatType)
		box:SetAttribute("stickyType", primed.stickyType)
		box:SetAttribute("tellTarget", primed.tellTarget)
	end
end

-- Opens the chat input with a whisper, the same calls Blizzard's player links use. `via` is "bn" or "character";
-- without it Battle.net partners get a Battle.net whisper and characters a character whisper.
function Friends:Whisper(key, chatFrame, via)
	local targets = self:WhisperTargets(key)
	via = via or ((key and key:sub(1, #BN_PREFIX) == BN_PREFIX) and "bn" or "character")
	if via == "bn" then
		local tell = (ChatFrameUtil and ChatFrameUtil.SendBNetTell) or ChatFrame_SendBNetTell
		if not (targets.bn and tell) then
			ChatPlus:Debug("whisper: no Battle.net name for %s", tostring(key))
			return false
		end
		tell(targets.bn)
		return true
	end
	if not targets.character then
		if targets.otherFaction then
			ChatPlus:Print(L.WHISPER_OTHER_FACTION:format(targets.otherFaction))
		end
		ChatPlus:Debug("whisper: no character for %s", tostring(key))
		return false
	end
	-- Blizzard's SendTell writes "/w Name " into the input and parses it, which cuts a name with a space (Forever
	-- names like "Kaiwan Hasturi") after the first word. The whisper target is set directly instead, the same way
	-- SendBNetTell does it.
	local util = ChatFrameUtil
	local box = util and util.ChooseBoxForSend and util.ChooseBoxForSend(chatFrame)
	if box and box.SetAttribute and util.OpenChat then
		box:SetAttribute("chatType", "WHISPER")
		box:SetAttribute("tellTarget", targets.character)
		if util.GetActiveWindow and box == util.GetActiveWindow() then
			if box.UpdateHeader then
				box:UpdateHeader()
			end
		else
			util.OpenChat("", chatFrame)
		end
		return true
	end
	local tell = (util and util.SendTell) or ChatFrame_SendTell
	if not tell then
		return false
	end
	tell(targets.character, chatFrame)
	return true
end
