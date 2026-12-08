local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L

-- Right-click on a player (chat name, unit frame, friend list): attach as Chat+ tab, show the whisper history.
-- Menu.ModifyMenu is Blizzard's taint-free way to add entries; clients without it simply get no entries.
local Menu = ChatPlus:RegisterModule("ChatMenu")

local TAGS = {
	"MENU_UNIT_FRIEND",       -- names in the chat
	"MENU_UNIT_PLAYER",
	"MENU_UNIT_PARTY",
	"MENU_UNIT_RAID_PLAYER",
	"MENU_UNIT_BN_FRIEND",
	"MENU_UNIT_COMMUNITIES_GUILD_MEMBER",
	"MENU_UNIT_GUILD",
}

local function PartnerFrom(contextData)
	if type(contextData) ~= "table" then
		return nil
	end
	local history = ChatPlus:GetModule("History")
	if contextData.bnetIDAccount then
		return history:BattleNetKey(contextData.bnetIDAccount)
	end
	local name, server = contextData.name, contextData.server
	if not ChatPlus:SafeString(name) and contextData.unit and UnitFullName then
		local ok, unitName, unitRealm = pcall(UnitFullName, contextData.unit)
		if ok then
			name, server = unitName, unitRealm
		end
	end
	return history:ResolvePartner(name, server)
end

local function AddEntries(_, root, contextData)
	local key = PartnerFrom(contextData)
	if not key then
		return
	end
	root:CreateDivider()
	root:CreateTitle(ChatPlus.title)
	local window = ChatPlus:GetModule("Window")
	root:CreateButton(L.MENU_ATTACH, function()
		window:Open(key)
	end)
	if window:IsFavorite(key) then
		root:CreateButton(L.WINDOW_UNPIN, function()
			window:Unpin(key)
		end)
	else
		root:CreateButton(L.MENU_PIN, function()
			window:Pin(key)
		end)
	end
	local history = ChatPlus:GetModule("History")
	if history:GetPartner(key) then
		root:CreateButton(L.MENU_HISTORY, function()
			history:ShowPerson(key)
		end)
	end
end

function Menu:OnEnable()
	local api = _G.Menu
	if not (api and api.ModifyMenu) then
		ChatPlus:Debug("menu: Menu.ModifyMenu missing, no right-click entries")
		return
	end
	for _, tag in ipairs(TAGS) do
		local ok, err = pcall(api.ModifyMenu, tag, function(owner, root, contextData)
			-- Our entries must never break Blizzard's menu.
			local fine, problem = pcall(AddEntries, owner, root, contextData)
			if not fine then
				ChatPlus:Debug("menu: %s", tostring(problem))
			end
		end)
		if not ok then
			ChatPlus:Debug("menu: %s: %s", tag, tostring(err))
		end
	end
end
