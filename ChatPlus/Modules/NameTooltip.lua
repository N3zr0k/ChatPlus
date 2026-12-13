local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L
local Frames = ChatPlus.ChatFrames

-- Mouse over a player name in any chat frame: a tooltip for friends (same lines as the Chat+ tabs) and guild
-- members (rank, level, class, zone, last online, notes). Other players get nothing, so the chat stays calm.
-- Own lines in GameTooltip only; Blizzard's friend and guild frames are never touched (taint).
local NameTooltip = ChatPlus:RegisterModule("NameTooltip")

local GREY, WHITE, NOTE = 0.6, 1, { r = 1, g = 0.82, b = 0 }
local OFFICER_NOTE = { r = 1, g = 0.5, b = 0.25 }

local shownFor -- chat frame that owns our tooltip

local function Settings()
	return ChatPlus.db.links
end

-- Forever has no real realms: names are compared without the realm part, like Friends does.
local function BareName(name)
	return (name:match("^([^%-]+)%-") or name):lower()
end

----------------------------------------------------------------------
-- Guild roster cache: built on demand, marked stale on GUILD_ROSTER_UPDATE.
----------------------------------------------------------------------

local roster, rosterStale = {}, true

local function Plain(value)
	value = ChatPlus:SafeString(value)
	return value ~= "" and value or nil
end

local function BuildRoster()
	rosterStale = false
	roster = {}
	if not (IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then
		return
	end
	local ok, err = pcall(function()
		for index = 1, (GetNumGuildMembers()) or 0 do
			local name = Plain((GetGuildRosterInfo(index)))
			if name then
				roster[BareName(name)] = index
			end
		end
	end)
	if not ok then
		ChatPlus:Debug("guild roster: %s", tostring(err))
	end
end

local function GuildIndex(name)
	if rosterStale then
		BuildRoster()
	end
	return roster[BareName(name)]
end

local function LastOnlineText(index)
	if not GetGuildRosterLastOnline then
		return nil
	end
	local ok, years, months, days, hours = pcall(GetGuildRosterLastOnline, index)
	if not ok or type(years) ~= "number" then
		return nil
	end
	if years > 0 then
		return L.LAST_ONLINE_YEARS:format(years)
	elseif months > 0 then
		return L.LAST_ONLINE_MONTHS:format(months)
	elseif days > 0 then
		return L.LAST_ONLINE_DAYS:format(days)
	end
	return L.LAST_ONLINE_HOURS:format(math.max(hours or 0, 1))
end

local function CanViewOfficerNote()
	local api = C_GuildInfo and C_GuildInfo.CanViewOfficerNote or CanViewOfficerNote
	if not api then
		return false
	end
	local ok, result = pcall(api)
	return ok and result == true
end

local function AddGuildLines(tooltip, index)
	local ok, name, rank, _, level, className, zone, note, officerNote, online, _, classFile = pcall(GetGuildRosterInfo, index)
	if not ok or not Plain(name) then
		return false
	end
	local guild = IsInGuild() and GetGuildInfo and Plain((GetGuildInfo("player")))
	local header = guild and L.GUILD_MEMBER_OF:format(guild) or L.GUILD_MEMBER
	tooltip:AddLine(header, ChatPlus.colors.accent.r, ChatPlus.colors.accent.g, ChatPlus.colors.accent.b)
	rank = Plain(rank)
	if rank then
		tooltip:AddLine(L.GUILD_RANK:format(rank), WHITE, WHITE, WHITE)
	end
	className = Plain(className)
	if type(level) == "number" and className then
		local color = ChatPlus.Friends:ClassColor(Plain(classFile))
		local line = L.GUILD_LEVEL_CLASS:format(level, className)
		if color then
			tooltip:AddLine(line, color.r, color.g, color.b)
		else
			tooltip:AddLine(line, WHITE, WHITE, WHITE)
		end
	end
	if online then
		local area = Plain(zone)
		tooltip:AddLine(area and (L.FRIEND_ONLINE .. " - " .. area) or L.FRIEND_ONLINE, GREY, GREY, GREY)
	else
		local last = LastOnlineText(index)
		tooltip:AddLine(last or L.FRIEND_OFFLINE, GREY, GREY, GREY)
	end
	note = Plain(note)
	if note then
		tooltip:AddLine(note, NOTE.r, NOTE.g, NOTE.b, true)
	end
	officerNote = Plain(officerNote)
	if officerNote and CanViewOfficerNote() then
		tooltip:AddLine(L.GUILD_OFFICER_NOTE:format(officerNote), OFFICER_NOTE.r, OFFICER_NOTE.g, OFFICER_NOTE.b, true)
	end
	return true
end

----------------------------------------------------------------------
-- Links
----------------------------------------------------------------------

-- Returns the Chat+ partner key and the character name for a player or Battle.net player link.
function NameTooltip:Resolve(link)
	link = ChatPlus:SafeString(link)
	if not link then
		return nil
	end
	local player = link:match("^player:([^:]+)")
	if player then
		return player, player
	end
	-- BNplayer:accountName:bnetIDAccount:...
	local accountID = tonumber(link:match("^BNplayer:[^:]*:(%d+)"))
	if accountID then
		local history = ChatPlus:GetModule("History")
		local key = history and history:BattleNetKey(accountID)
		return key, nil
	end
end

-- Fills the tooltip; false when the person is neither friend nor guild member.
function NameTooltip:Fill(tooltip, key, character)
	local friend = key and ChatPlus.Friends:Find(key)
	local guildIndex = character and GuildIndex(character)
	if not friend and not guildIndex then
		return false
	end
	local history = ChatPlus:GetModule("History")
	local title = history and history:DisplayName(key) or key
	tooltip:AddLine(title, WHITE, WHITE, WHITE)
	if friend then
		ChatPlus.Friends:AddTooltipLines(tooltip, friend)
	end
	if guildIndex then
		if friend then
			tooltip:AddLine(" ")
		end
		AddGuildLines(tooltip, guildIndex)
	end
	return true
end

local function OnHyperlinkEnter(frame, link)
	if not Settings().nameTooltip then
		return
	end
	local key, character = NameTooltip:Resolve(link)
	if not key then
		return
	end
	GameTooltip:SetOwner(frame, "ANCHOR_CURSOR")
	if NameTooltip:Fill(GameTooltip, key, character) then
		GameTooltip:Show()
		shownFor = frame
	else
		GameTooltip:Hide()
	end
end

local function OnHyperlinkLeave(frame)
	if shownFor == frame then
		shownFor = nil
		GameTooltip:Hide()
	end
end

local function HookFrame(frame)
	frame:HookScript("OnHyperlinkEnter", OnHyperlinkEnter)
	frame:HookScript("OnHyperlinkLeave", OnHyperlinkLeave)
end

function NameTooltip:GUILD_ROSTER_UPDATE()
	rosterStale = true
end

NameTooltip.PLAYER_GUILD_UPDATE = NameTooltip.GUILD_ROSTER_UPDATE

function NameTooltip:OnInitialize()
	ChatPlus:RegisterModuleEvent(self, "GUILD_ROSTER_UPDATE")
	ChatPlus:RegisterModuleEvent(self, "PLAYER_GUILD_UPDATE")
end

function NameTooltip:OnEnable()
	Frames:OnFrame(HookFrame)
	Frames:WatchNewFrames()
	-- The roster comes from the server; ask once so it is there before the first hover.
	local request = C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster
	if request and IsInGuild and IsInGuild() then
		pcall(request)
	end
end
