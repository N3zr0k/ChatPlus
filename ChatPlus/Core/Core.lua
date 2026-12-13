local ADDON_NAME, ns = ...

-- Global so external addons can register modules (see documentation/API.md).
local ChatPlus = CreateFrame("Frame", "ChatPlusCoreFrame")
_G.ChatPlus = ChatPlus
ns.ChatPlus = ChatPlus

local GetMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata

ChatPlus.name = ADDON_NAME
-- The TOC title carries color for the addon list; strip it so the name can be styled freely here.
local function PlainText(text)
	text = text:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local rawTitle = GetMetadata(ADDON_NAME, "Title")
ChatPlus.title = rawTitle and PlainText(rawTitle) ~= "" and PlainText(rawTitle) or ADDON_NAME
ChatPlus.version = GetMetadata(ADDON_NAME, "Version") or "?"
ChatPlus.author = GetMetadata(ADDON_NAME, "Author") or "?"
ChatPlus.icon = GetMetadata(ADDON_NAME, "IconTexture") or "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up"
-- Large logo for the options header and the broker tooltip; the 32 px icon blurs when scaled up.
ChatPlus.logo = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Logo"

-- Retail and the Forever client share one TOC, so features are detected, not version-checked.
ChatPlus.isRetail = WOW_PROJECT_ID ~= nil and WOW_PROJECT_MAINLINE ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE

----------------------------------------------------------------------
-- Locale
----------------------------------------------------------------------

do
	local locales = ns.Locales or {}
	local fallback = locales.enUS or {}
	local current = locales[GetLocale()] or {}
	-- Missing keys fall back to enUS, then to the key itself, so a gap never errors.
	ns.L = setmetatable({}, {
		__index = function(_, key)
			return current[key] or fallback[key] or key
		end,
	})
end

----------------------------------------------------------------------
-- Colors (palette, see documentation/assets/Farbschema.md)
----------------------------------------------------------------------

local function HexToRGB(hex)
	hex = hex:gsub("#", "")
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

local palette = {
	primary = "8EC5E8",
	accent = "B8DDF2",
	neutralLight = "EEF4F8",
	neutralDark = "9AA7B0",
	slate = "4F6272",
	-- Clickable URLs; must read as a link next to every chat type color.
	link = "4FC3F7",
	-- Unread badge on the minimized window's icon.
	alert = "FF1A1A",
}

ChatPlus.colors = {}
for key, hex in pairs(palette) do
	local r, g, b = HexToRGB(hex)
	ChatPlus.colors[key] = { r = r, g = g, b = b, hex = hex }
end

function ChatPlus:Colorize(text, colorKey)
	local color = self.colors[colorKey]
	if not color then
		return text
	end
	return "|cff" .. color.hex .. text .. "|r"
end

-- Thin divider line as used in the options sections. A 1-unit line on a sub-pixel position renders
-- two pixels thick, so it is sized in physical pixels and snapped to the grid.
function ChatPlus:CreateDivider(parent, layer)
	local line = parent:CreateTexture(nil, layer or "ARTWORK")
	local color = self.colors.neutralDark
	line:SetColorTexture(color.r, color.g, color.b, 0.35)
	if PixelUtil and PixelUtil.SetHeight then
		PixelUtil.SetHeight(line, 1)
	else
		line:SetHeight(1)
	end
	if line.SetSnapToPixelGrid then
		line:SetSnapToPixelGrid(true)
		line:SetTexelSnappingBias(0)
	end
	return line
end

----------------------------------------------------------------------
-- Output
----------------------------------------------------------------------

function ChatPlus:Print(...)
	print(self:Colorize(self.title, "primary") .. ":", ...)
end

-- BugLab applies the style to every source of the addon, so it is set once on the root logger.
local function LoggerStyle()
	local c = ChatPlus.colors
	return {
		name = ChatPlus.title,
		nameColor = c.primary.hex,
		colors = { c.primary.hex, c.accent.hex, c.neutralLight.hex, c.neutralDark.hex },
	}
end

function ChatPlus:GetLogger(module)
	if not (BugLab and BugLab.GetLogger) then
		return nil
	end
	if not self.loggerStyled then
		BugLab:GetLogger(ADDON_NAME, LoggerStyle())
		self.loggerStyled = true
	end
	return BugLab:GetLogger(module and (ADDON_NAME .. ":" .. module) or ADDON_NAME)
end

local DEBUG_WINDOW = ADDON_NAME .. "_Debug"

-- The debug tab is a normal chat window; it is looked up by name first so a reload never creates a second one.
local function FindDebugFrame()
	local count = NUM_CHAT_WINDOWS or 10
	for index = 1, count do
		local ok, name = pcall(GetChatWindowInfo, index)
		if ok and name == DEBUG_WINDOW then
			return _G["ChatFrame" .. index]
		end
	end
end

function ChatPlus:GetDebugFrame()
	if self.debugFrame then
		return self.debugFrame
	end
	local frame = FindDebugFrame()
	if not frame and FCF_OpenNewWindow then
		local ok, created = pcall(FCF_OpenNewWindow, DEBUG_WINDOW)
		frame = ok and created or FindDebugFrame()
	end
	self.debugFrame = frame
	return frame
end

-- Format-style like string.format, matching BugLab's logger signature. Debug never goes to the normal chat.
function ChatPlus:Debug(fmt, ...)
	if not (self.db and self.db.debug) then
		return
	end
	local log = self:GetLogger()
	if log then
		log:Debug(fmt, ...)
		return
	end
	local line = self:Colorize(self.title, "slate") .. " [debug]: " .. fmt:format(...)
	local frame = self:GetDebugFrame()
	if frame then
		frame:AddMessage(line)
	else
		-- Neither BugLab nor a chat window: a visible Lua error is the only place left that is not the normal chat.
		error(line, 2)
	end
end

----------------------------------------------------------------------
-- Settings
----------------------------------------------------------------------

ChatPlus.defaults = {
	-- Grey explanation texts under the options; off, they show as a tooltip on the option instead.
	showDescriptions = true,
	history = {
		enabled = true,
		-- Shown again in the chat frames that display whispers, after login and reload.
		replay = true,
		replayCount = 30,
		-- Oldest entries of a conversation are dropped above this number (per character and partner).
		maxPerPartner = 500,
		-- Days a line is kept; older ones are dropped at login and when the setting changes. 0 keeps everything.
		keepDays = 0,
		-- Conversations that are not pinned; the oldest above this number are dropped at login and when the
		-- setting changes. Favorites and chats with unread messages always stay.
		maxChats = 20,
		battleNet = true,
	},
	display = {
		-- Line with weekday and date when the day changes (at midnight and inside the replayed history).
		dateLine = true,
		-- Time format for replayed lines when Blizzard's own chat timestamps are off.
		replayTime = "%H:%M",
	},
	-- Own undocked Blizzard chat window "Chat+": tabs "All", up to ten favorites and one switch slot.
	window = {
		enabled = true,
		-- Pinned partner keys, at most ten; more than three always sit on the right edge.
		favorites = {},
		-- Active tab: "all", "fav1".."fav10" or "dyn" (switch slot).
		slot = "all",
		-- Favorites as tabs down the right edge ("right") or in the row above ("top").
		favoritesSide = "right",
		-- pick (unset by default): partner chosen for the switch slot; without it the slot shows the most unread.
		-- Lines shown again when a tab is opened.
		replayCount = 200,
		-- Own whispers right-aligned in the Chat+ window.
		ownRight = true,
		-- Own sound for new whispers from a favorite (SOUNDKIT name, see ChatPlus.SOUNDS).
		sound = true,
		soundName = "UI_BNET_TOAST",
		-- Seconds without use before the window minimizes itself; 0 = never.
		autoMinimize = 0,
		-- Popup for new whispers while the window is minimized.
		toast = true,
		-- Minimize when combat starts; open again afterwards if Chat+ minimized it.
		combatMinimize = false,
		combatRestore = true,
		-- Unset by default: miniPoint (place of the minimized icon), framePlace (window place and size, account-wide),
		-- minimized (window was minimized at logout or reload).
	},
	links = {
		urls = true,
		hoverCopy = true,
		-- Tooltip on player names in the chat for friends and guild members.
		nameTooltip = true,
	},
	buttons = {
		copy = true,
		search = true,
	},
	minimap = { hide = false },
	debug = false,
}

-- Sounds for new whispers from a favorite, Blizzard sound kits only. The name is kept in the settings; the ids are
-- fallbacks for clients without the SOUNDKIT global.
ChatPlus.SOUNDS = {
	{ name = "UI_BNET_TOAST", id = 18019 },
	{ name = "TELL_MESSAGE", id = 3081 },
	{ name = "READY_CHECK", id = 8960 },
	{ name = "RAID_WARNING", id = 8959 },
	{ name = "UI_RAID_BOSS_WHISPER_WARNING", id = 37666 },
	{ name = "IG_PLAYER_INVITE", id = 880 },
	{ name = "MAP_PING", id = 3175 },
	{ name = "IG_QUEST_LIST_COMPLETE", id = 878 },
	{ name = "ALARM_CLOCK_WARNING_3", id = 12889 },
	{ name = "UI_GARRISON_TOAST_MISSION_COMPLETE", id = 44294 },
}

function ChatPlus:PlaySound(name)
	for _, sound in ipairs(self.SOUNDS) do
		if sound.name == name then
			if PlaySound then
				PlaySound((SOUNDKIT and SOUNDKIT[name]) or sound.id, "Master")
			end
			return true
		end
	end
	return false
end

local function ApplyDefaults(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then
				target[key] = {}
			end
			ApplyDefaults(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
	return target
end

-- Settings are account-wide. The whisper history is game data and lives apart in ChatPlus_History.
function ChatPlus:LoadSettings()
	ChatPlus_Settings = ApplyDefaults(ChatPlus_Settings or {}, self.defaults)
	self.db = ChatPlus_Settings
	ChatPlus_History = ChatPlus_History or {}
	self.historyDB = ChatPlus_History
end

----------------------------------------------------------------------
-- Shared helpers
----------------------------------------------------------------------

-- Retail and Forever hand out "secret" values in restricted situations; those are treated as missing.
function ChatPlus:IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value) == true
end

-- Plain, usable string or nil.
function ChatPlus:SafeString(value)
	if value == nil or self:IsSecret(value) or type(value) ~= "string" then
		return nil
	end
	return value
end

-- The time in front of chat lines is Blizzard's own timestamp (CVar showTimestamps). It is added before any addon
-- sees the line, so no chat frame's AddMessage has to be replaced (that would taint chat and break on secret text).
local getCVar = (C_CVar and C_CVar.GetCVar) or GetCVar
local setCVar = (C_CVar and C_CVar.SetCVar) or SetCVar

ChatPlus.TIME_FORMATS = { "none", "%H:%M ", "%H:%M:%S " }

function ChatPlus:GetTimeFormat()
	local value = getCVar and getCVar("showTimestamps")
	return type(value) == "string" and value ~= "" and value or "none"
end

function ChatPlus:SetTimeFormat(value)
	if setCVar then
		pcall(setCVar, "showTimestamps", value)
	end
end

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------

local eventHandlers = {}

-- Several modules may listen to the same event; one frame keeps registration cheap.
function ChatPlus:RegisterModuleEvent(module, event, method)
	eventHandlers[event] = eventHandlers[event] or {}
	table.insert(eventHandlers[event], { module = module, method = method or event })
	-- Some events do not exist in every client; registering them must not break loading.
	pcall(self.RegisterEvent, self, event)
end

ChatPlus:SetScript("OnEvent", function(self, event, ...)
	if event == "ADDON_LOADED" then
		if ... == ADDON_NAME then
			self:UnregisterEvent("ADDON_LOADED")
			self:OnInitialize()
		end
		return
	end
	if event == "PLAYER_LOGIN" then
		self:OnEnable()
	end
	local handlers = eventHandlers[event]
	if handlers then
		for _, entry in ipairs(handlers) do
			local handler = entry.module[entry.method]
			if handler then
				handler(entry.module, event, ...)
			end
		end
	end
end)
ChatPlus:RegisterEvent("ADDON_LOADED")
ChatPlus:RegisterEvent("PLAYER_LOGIN")

----------------------------------------------------------------------
-- Internal messages (module to module)
----------------------------------------------------------------------

local messageHandlers = {}

function ChatPlus:On(message, module, method)
	messageHandlers[message] = messageHandlers[message] or {}
	table.insert(messageHandlers[message], { module = module, method = method or message })
end

function ChatPlus:Fire(message, ...)
	local handlers = messageHandlers[message]
	if not handlers then
		return
	end
	for _, entry in ipairs(handlers) do
		local handler = entry.module[entry.method]
		if handler then
			handler(entry.module, message, ...)
		end
	end
end

----------------------------------------------------------------------
-- Modules
----------------------------------------------------------------------

ChatPlus.modules = {}
local moduleOrder = {}
local initialized, enabled = false, false

-- Internal and external modules use the same entry point (pattern as in Scrap/DBM).
function ChatPlus:RegisterModule(name, module)
	assert(type(name) == "string", "RegisterModule: name must be a string")
	assert(not self.modules[name], "RegisterModule: module '" .. name .. "' already exists")
	module = module or {}
	module.name = name
	module.core = self
	self.modules[name] = module
	table.insert(moduleOrder, name)

	-- External addons may load after ChatPlus; catch them up to the current lifecycle state.
	if initialized and module.OnInitialize then
		module:OnInitialize()
	end
	if enabled and module.OnEnable then
		module:OnEnable()
	end
	return module
end

function ChatPlus:GetModule(name)
	return self.modules[name]
end

function ChatPlus:OnInitialize()
	self:LoadSettings()
	initialized = true
	for _, name in ipairs(moduleOrder) do
		local module = self.modules[name]
		if module.OnInitialize then
			module:OnInitialize()
		end
	end
end

function ChatPlus:OnEnable()
	enabled = true
	for _, name in ipairs(moduleOrder) do
		local module = self.modules[name]
		if module.OnEnable then
			module:OnEnable()
		end
	end
	local log = self:GetLogger()
	if log and log.Announce then
		log:Announce({ version = self.version, debug = self.db.debug })
	end
end
