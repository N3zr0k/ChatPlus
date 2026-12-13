local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L
local Frames = ChatPlus.ChatFrames

-- Own undocked Blizzard chat window "Chat+" (approach from BugLab's console window, same author). It receives only
-- whispers and Battle.net whispers. Blizzard cannot dock several tabs to an undocked window by code, so the tabs above
-- it are Chat+'s own: "All", up to ten favorites and a switch slot. Switching clears the window and replays that history;
-- while a person's tab is active a chat filter hides the other partners' live whispers in this window only.
local Window = ChatPlus:RegisterModule("Window")

local WINDOW_NAME = ChatPlus.title
local ALL = "all"
-- Blizzard's chat tab art is 32 high with the text in the lower half; widths follow the label like theirs.
local TAB_HEIGHT, TAB_MIN_WIDTH, TAB_MAX_WIDTH, TAB_PADDING = 32, 50, 140, 20
-- About as tall as a tab (the chat icon texture has a transparent border).
local SWITCH_SIZE = 30
-- Blizzard's round page arrows (spellbook); about as tall as the visible part of a tab.
local ARROW_SIZE = 24
local STATUS_SIZE = 12
-- Favorites on the right edge: built from the same art without rotating it. The upper half is the tab's top edge
-- with its right corner, the lower half the same mirrored; the open side touches the window. Texture rows 10..21 of
-- Blizzard's 32 px files hold the border and the upper gradient (rows 0..9 are empty), so nothing is stretched
-- vertically. All side tabs share the width of the longest name.
local SIDE_ROW_TOP, SIDE_ROW_BOTTOM = 10 / 32, 21 / 32
local SIDE_HALF = 11
local SIDE_HEIGHT, SIDE_PADDING, SIDE_MIN_WIDTH, SIDE_CAP_WIDTH = SIDE_HALF * 2, 22, 50, 16
local ART_PARTS = {
	"Left", "Middle", "Right", "Corner", "ActiveLeft", "ActiveMiddle", "ActiveRight", "ActiveCorner",
	"HighlightLeft", "HighlightMiddle", "HighlightRight", "HighlightCorner", "glow",
}
local ACTIVE_PARTS = { "ActiveLeft", "ActiveMiddle", "ActiveRight", "ActiveCorner" }
-- Blizzard's values (FloatingChatFrame.lua), copied as fallbacks for clients that lack the globals.
local SELECTED_COLOR = DEFAULT_TAB_SELECTED_COLOR_TABLE or { r = 1, g = 0.5, b = 0.25 }
local SELECTED_TEXT = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
local ALPHA_SELECTED, ALPHA_NORMAL, ALPHA_HOVER = 1.0, 0.6, 1.0

local tabs = {} -- slot -> button
local Friends = ChatPlus.Friends

-- WoW fonts have no bold flag; the outlined variant of the tab font is the closest Blizzard look for friends.
local boldFont
local function BoldFont()
	if not boldFont then
		boldFont = CreateFont("ChatPlusTabFontBold")
		boldFont:CopyFontObject(GameFontNormalSmall)
		local file, size = GameFontNormalSmall:GetFont()
		if file then
			boldFont:SetFont(file, size, "OUTLINE")
		end
	end
	return boldFont
end

local function History()
	return ChatPlus:GetModule("History")
end

local function Settings()
	return ChatPlus.db.window
end

----------------------------------------------------------------------
-- Chat frame
----------------------------------------------------------------------

local function FindWindow()
	for index = 1, NUM_CHAT_WINDOWS or 10 do
		local ok, name = pcall(GetChatWindowInfo, index)
		if ok and name == WINDOW_NAME then
			return _G["ChatFrame" .. index]
		end
	end
end

-- Runs once per session when the window is found (after login, once Blizzard restored the chat windows): while the
-- Chat+ window is on, the general chat never shows whispers or Battle.net whispers (they are in Chat+), and the
-- Chat+ window always gets them. Blizzard keeps message groups per character, so a one-time setup (up to 0.1.23)
-- missed every other character. A window created just now gets nothing but whispers.
local function SetupGroups(frame, created)
	if created then
		Frames:Call("RemoveAllMessageGroups", frame)
		Frames:Call("RemoveAllChannels", frame)
	end
	Frames:Call("AddMessageGroup", frame, "WHISPER")
	Frames:Call("AddMessageGroup", frame, "BN_WHISPER")
	local general = DEFAULT_CHAT_FRAME or _G.ChatFrame1
	if general and general ~= frame then
		Frames:Call("RemoveMessageGroup", general, "WHISPER")
		Frames:Call("RemoveMessageGroup", general, "BN_WHISPER")
	end
end


-- Like dragging the tab out of the general dock, then a fixed place to start from.
local function Detach(frame)
	local function try(fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then
			ChatPlus:Debug("window: %s", tostring(err))
		end
	end
	if FCF_UnDockFrame then
		try(FCF_UnDockFrame, frame)
	end
	try(function()
		frame:ClearAllPoints()
		frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 60, 260)
		frame:SetSize(430, 200)
	end)
	if FCF_SetLocked then
		try(FCF_SetLocked, frame, false)
	end
	if FCF_SavePositionAndDimensions then
		try(FCF_SavePositionAndDimensions, frame)
	end
	if FCF_DockUpdate then
		try(FCF_DockUpdate)
	end
end

function Window:GetFrame(create)
	if self.frame then
		return self.frame
	end
	local frame = FindWindow()
	local created = false
	if not frame and create and FCF_OpenNewWindow then
		-- Second argument: no default channels (SAY, GUILD, ...), the window starts empty.
		local ok, newFrame = pcall(FCF_OpenNewWindow, WINDOW_NAME, true)
		frame = ok and newFrame or FindWindow()
		created = frame ~= nil
	end
	if frame then
		SetupGroups(frame, created)
	end
	-- Like BugLab: whenever the window is found docked, it is taken out again. Blizzard docks new windows and may
	-- restore the dock after login, so this is checked again a moment later.
	if frame and frame.isDocked then
		Detach(frame)
	end
	if frame and C_Timer and C_Timer.After then
		C_Timer.After(1, function()
			if frame.isDocked then
				ChatPlus:Debug("window: docked again, detaching")
				Detach(frame)
			end
		end)
	end
	if frame then
		self.frame = frame
		ChatPlus.windowFrame = frame
		self:CreateTabs()
		-- Coming back on screen (tab clicked, window shown again) reads the active tab.
		frame:HookScript("OnShow", function()
			self:MarkActiveRead()
		end)
		-- Right-aligned lines are padded for one width; after resizing, the tab is drawn again once it settles.
		frame:HookScript("OnSizeChanged", function()
			if not Settings().ownRight then
				return
			end
			self.resizeToken = (self.resizeToken or 0) + 1
			local token = self.resizeToken
			C_Timer.After(0.5, function()
				if token == self.resizeToken and self.frame and self.frame:IsVisible() then
					self:ActivateSlot(Settings().slot)
				end
			end)
		end)
	end
	return frame
end

----------------------------------------------------------------------
-- Tabs
----------------------------------------------------------------------

-- The game moves chat windows only by their own tab; ours may drag the window as well.
local function MakeDraggable(handle, frame)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		pcall(function()
			frame:SetMovable(true)
			frame:StartMoving()
		end)
	end)
	handle:SetScript("OnDragStop", function()
		pcall(function() frame:StopMovingOrSizing() end)
		if FCF_SavePositionAndDimensions then
			pcall(FCF_SavePositionAndDimensions, frame)
		end
	end)
end

----------------------------------------------------------------------
-- Slots
--
-- Tabs: "All", up to ten favorites and one switch slot. The switch slot shows the person with the most
-- unread whispers, or a chat chosen with the switch icon. It never changes while it is the active tab.
----------------------------------------------------------------------

local MAX_FAVORITES = 10
-- Up to this many favorites may sit in the row above the window; more always go to the right edge.
local TOP_FAVORITES = 3
local SLOTS, FAV_SLOTS = { "all" }, {}
for index = 1, MAX_FAVORITES do
	FAV_SLOTS[index] = "fav" .. index
	SLOTS[#SLOTS + 1] = FAV_SLOTS[index]
end
SLOTS[#SLOTS + 1] = "dyn"

local function FavoriteIndex(slot)
	return tonumber(slot:match("^fav(%d+)$"))
end

local function FavoritesOnSide()
	local settings = Settings()
	return settings.favoritesSide ~= "top" or #settings.favorites > TOP_FAVORITES
end

function Window:IsFavorite(key)
	for _, favorite in ipairs(Settings().favorites) do
		if favorite == key then
			return true
		end
	end
	return false
end

-- Most unread first, then the newest conversation; favorites have their own tabs and are skipped.
function Window:RankedPartners(includeFavorites)
	local history = History()
	local store = history:GetStore()
	local keys = {}
	for _, key in ipairs(history:GetPartners()) do
		if includeFavorites or not self:IsFavorite(key) then
			keys[#keys + 1] = key
		end
	end
	local order = {}
	for index, key in ipairs(keys) do
		order[key] = index
	end
	table.sort(keys, function(a, b)
		local ua, ub = (store[a].u or 0), (store[b].u or 0)
		if ua ~= ub then
			return ua > ub
		end
		return order[a] < order[b]
	end)
	return keys
end

function Window:UpdateSwitchSlot()
	local settings = Settings()
	-- Frozen while shown, so a new whisper never pulls the open conversation away.
	if settings.slot == "dyn" and self.dynKey then
		return
	end
	if settings.pick and not self:IsFavorite(settings.pick) then
		self.dynKey = settings.pick
		return
	end
	settings.pick = nil
	self.dynKey = self:RankedPartners(false)[1]
end

function Window:KeyForSlot(slot)
	if slot == "all" then
		return ALL
	elseif FavoriteIndex(slot) then
		return Settings().favorites[FavoriteIndex(slot)]
	elseif slot == "dyn" then
		return self.dynKey
	end
end

-- Partner key of the active tab, or ALL.
function Window:ActiveKey()
	return self:KeyForSlot(Settings().slot) or ALL
end

----------------------------------------------------------------------
-- Tabs
----------------------------------------------------------------------

local function TabLabel(key)
	if key == ALL then
		return L.WINDOW_TAB_ALL
	end
	return History():DisplayName(key)
end

-- Short form on the tab itself: first name only ("Fili-Blackmoore" -> "Fili", "BN:Fili#1234" -> "Fili").
-- Tooltips and menus keep the full name.
local function ShortLabel(key)
	if key == ALL then
		return TabLabel(key)
	end
	local bare = key:sub(1, 3) == "BN:" and key:sub(4) or key
	return bare:match("^([^%-#]+)") or bare
end

local function UnreadFor(key)
	if key == ALL then
		return History():UnreadTotal()
	end
	return History():Unread(key)
end

local function AddHint(text, click)
	local action, key = ChatPlus.colors.primary, ChatPlus.colors.neutralLight
	GameTooltip:AddDoubleLine(text, click, action.r, action.g, action.b, key.r, key.g, key.b)
end

-- Same art as the game's chat tabs: inherit ChatTabArtTemplate (art only, no Blizzard scripts or chat frame IDs).
-- Clients without the template get the same textures built by hand.
local ART = "Interface\\ChatFrame\\ChatFrameTab-"

-- Same pulse as Blizzard's chat tab flash (template FlashAnim), for art built here: the glow fades in and out
-- until the tab is read. Animation, no OnUpdate.
local function AddFlash(texture)
	if texture.FlashAnim then
		return
	end
	local group = texture:CreateAnimationGroup()
	if not group then
		return
	end
	group:SetLooping("BOUNCE")
	local alpha = group:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0.15)
	alpha:SetToAlpha(1)
	alpha:SetDuration(0.8)
	texture.FlashAnim = group
end

local function BuildArt(tab)
	local function piece(key, layer, file, width, mode)
		local texture = tab:CreateTexture(nil, layer)
		texture:SetTexture(ART .. file)
		texture:SetSize(width or 16, 32)
		if mode then
			texture:SetBlendMode(mode)
		end
		tab[key] = texture
		return texture
	end
	piece("Left", "BACKGROUND", "BGLeft"):SetPoint("BOTTOMLEFT", -2, 0)
	piece("Right", "BACKGROUND", "BGRight"):SetPoint("BOTTOMRIGHT", 2, 0)
	local middle = piece("Middle", "BACKGROUND", "BGMid")
	middle:SetPoint("LEFT", tab.Left, "RIGHT")
	middle:SetPoint("RIGHT", tab.Right, "LEFT")
	for _, kind in ipairs({ { "Active", "BORDER", "Selected", "ADD" }, { "Highlight", "HIGHLIGHT", "Highlight", "ADD" } }) do
		piece(kind[1] .. "Left", kind[2], kind[3] .. "Left", nil, kind[4]):SetPoint("TOPLEFT", tab.Left)
		piece(kind[1] .. "Right", kind[2], kind[3] .. "Right", nil, kind[4]):SetPoint("TOPRIGHT", tab.Right)
		local mid = piece(kind[1] .. "Middle", kind[2], kind[3] .. "Mid", nil, kind[4])
		mid:SetPoint("LEFT", tab.Middle, "LEFT")
		mid:SetPoint("RIGHT", tab.Middle, "RIGHT")
	end
	local glow = piece("glow", "BORDER", "NewMessage", nil, "ADD")
	glow:ClearAllPoints()
	glow:SetPoint("BOTTOMLEFT", 8, 0)
	glow:SetPoint("BOTTOMRIGHT", -8, 0)
	glow:Hide()
	AddFlash(glow)
end

-- Side copy of the tab art, same key names as the normal art so the update code can pick either set:
-- Left = upper edge, Middle = lower edge (mirrored), Right = upper right corner, Corner = lower right corner.
local function BuildSideArt(tab)
	local art = {}
	local function piece(key, layer, file, mode, mirrored)
		local texture = tab:CreateTexture(nil, layer)
		texture:SetTexture(ART .. file)
		if mirrored then
			texture:SetTexCoord(0, 1, SIDE_ROW_BOTTOM, SIDE_ROW_TOP)
		else
			texture:SetTexCoord(0, 1, SIDE_ROW_TOP, SIDE_ROW_BOTTOM)
		end
		if mode then
			texture:SetBlendMode(mode)
		end
		texture:Hide()
		art[key] = texture
		return texture
	end
	for _, kind in ipairs({ { "", "BACKGROUND", "BG" }, { "Active", "BORDER", "Selected", "ADD" }, { "Highlight", "HIGHLIGHT", "Highlight", "ADD" } }) do
		local prefix, layer, file, mode = kind[1], kind[2], kind[3], kind[4]
		local topCorner = piece(prefix .. "Right", layer, file .. "Right", mode)
		topCorner:SetSize(SIDE_CAP_WIDTH, SIDE_HALF)
		topCorner:SetPoint("TOPRIGHT")
		local bottomCorner = piece(prefix .. "Corner", layer, file .. "Right", mode, true)
		bottomCorner:SetSize(SIDE_CAP_WIDTH, SIDE_HALF)
		bottomCorner:SetPoint("BOTTOMRIGHT")
		local top = piece(prefix .. "Left", layer, file .. "Mid", mode)
		top:SetPoint("TOPLEFT")
		top:SetPoint("BOTTOMRIGHT", topCorner, "BOTTOMLEFT")
		local bottom = piece(prefix .. "Middle", layer, file .. "Mid", mode, true)
		bottom:SetPoint("BOTTOMLEFT")
		bottom:SetPoint("TOPRIGHT", bottomCorner, "TOPLEFT")
	end
	local glow = piece("glow", "BORDER", "NewMessage", "ADD")
	glow:SetTexCoord(0, 1, 0, 1)
	glow:SetPoint("TOPLEFT", 0, -2)
	glow:SetPoint("BOTTOMRIGHT", -2, 2)
	AddFlash(glow)
	for key, texture in pairs(art) do
		if key:find("^Active") or key:find("^Highlight") or key == "glow" then
			texture:SetVertexColor(SELECTED_COLOR.r, SELECTED_COLOR.g, SELECTED_COLOR.b)
		end
	end
	tab.sideArt = art
end

-- Unread alert: the whole tab glows red. A red copy of the tab's highlight pieces (full tab shape, additive) in the
-- BORDER layer under the name, one copy per art set, pulsing like the chat tab flash; the background pieces are
-- tinted red as well, so the tab stays red between pulses.
local ALERT_COLOR = { r = 1, g = 0.1, b = 0.1 }
local BASE_PARTS = { "Left", "Middle", "Right", "Corner" }

local function AlertPieces(tab)
	local key = tab.side and "alertSide" or "alertNormal"
	if tab[key] then
		return tab[key]
	end
	local set = tab.side and tab.sideArt or tab
	local pieces = {}
	for _, part in ipairs(BASE_PARTS) do
		local source = rawget(set, "Highlight" .. part)
		if source and source.GetTexture and source:GetTexture() then
			local texture = tab:CreateTexture(nil, "BORDER")
			texture:SetTexture(source:GetTexture())
			texture:SetTexCoord(source:GetTexCoord())
			texture:SetBlendMode("ADD")
			texture:SetAllPoints(source)
			texture:SetVertexColor(ALERT_COLOR.r, ALERT_COLOR.g, ALERT_COLOR.b)
			texture:Hide()
			AddFlash(texture)
			pieces[#pieces + 1] = texture
		end
	end
	tab[key] = pieces
	return pieces
end

local function SetAlertPieces(pieces, shown)
	for _, texture in ipairs(pieces or {}) do
		texture:SetShown(shown)
		if texture.FlashAnim then
			-- Not restarted on every refresh so the pulse stays even.
			if shown and not texture.FlashAnim:IsPlaying() then
				texture.FlashAnim:Play()
			elseif not shown then
				texture.FlashAnim:Stop()
			end
		end
	end
end

local function TintBase(set, color)
	for _, part in ipairs(BASE_PARTS) do
		local texture = set and rawget(set, part)
		if texture and texture.SetVertexColor then
			texture:SetVertexColor(color.r, color.g, color.b)
		end
	end
end

local WHITE = { r = 1, g = 1, b = 1 }

local function ShowAlert(tab, alerting)
	-- Both art sets are reset first: the tab may just have moved to or from the side.
	SetAlertPieces(tab.alertNormal, false)
	SetAlertPieces(tab.alertSide, false)
	TintBase(tab, WHITE)
	TintBase(tab.sideArt, WHITE)
	if alerting then
		SetAlertPieces(AlertPieces(tab), true)
		TintBase(tab.side and tab.sideArt or tab, ALERT_COLOR)
	end
end

-- Piece of the art set the tab uses now.
local function Part(tab, key)
	if tab.side then
		return tab.sideArt[key]
	end
	return rawget(tab, key)
end

-- Switches between the normal art (row above the window) and the rotated one (right edge).
local function SetSide(tab, side)
	if side and not tab.sideArt then
		BuildSideArt(tab)
	end
	tab.side = side and true or false
	for _, key in ipairs(ART_PARTS) do
		local base = not key:find("^Active") and key ~= "glow"
		local normal = rawget(tab, key)
		if normal then
			normal:SetShown(not side and base)
		end
		if tab.sideArt and tab.sideArt[key] then
			tab.sideArt[key]:SetShown(side and base)
		end
	end
	if side and tab.glow and tab.glow.FlashAnim then
		tab.glow.FlashAnim:Stop()
	end
	tab:SetHeight(side and SIDE_HEIGHT or TAB_HEIGHT)
	tab.label:ClearAllPoints()
	tab.status:ClearAllPoints()
	if side then
		tab.label:SetPoint("CENTER", -2, 0)
		tab.status:SetPoint("CENTER", tab, "TOPLEFT", 6, -6)
	else
		tab.label:SetPoint("CENTER", 0, -5)
		tab.status:SetPoint("CENTER", tab, "TOPLEFT", 6, -TAB_HEIGHT / 2 + 1)
	end
end

local function NewTabButton(parent)
	local ok, tab = pcall(CreateFrame, "Button", nil, parent, "ChatTabArtTemplate")
	if ok and tab and tab.Left then
		return tab
	end
	tab = CreateFrame("Button", nil, parent)
	BuildArt(tab)
	return tab
end

local function CreateTab(slot)
	local frame = Window.frame
	local tab = NewTabButton(frame)
	tab:SetSize(TAB_MIN_WIDTH, TAB_HEIGHT)
	tab:SetFrameLevel(frame:GetFrameLevel() + 10)
	tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	tab:SetNormalFontObject(GameFontNormalSmall)
	tab:SetText(" ")
	tab.label = tab:GetFontString()
	-- No pushed offset: a click re-anchors the label (layout refresh) while the button is still pushed, and the engine
	-- then takes the offset back from the new position, so the text ended one pixel higher after every click.
	tab:SetPushedTextOffset(0, 0)
	tab.label:SetWordWrap(false)
	for _, key in ipairs({ "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight", "glow" }) do
		tab[key]:SetVertexColor(SELECTED_COLOR.r, SELECTED_COLOR.g, SELECTED_COLOR.b)
	end
	-- Friend status (Blizzard's friend list icon) on the upper left corner of the visible tab art.
	tab.status = tab:CreateTexture(nil, "OVERLAY")
	tab.status:SetSize(STATUS_SIZE, STATUS_SIZE)
	tab.status:Hide()
	SetSide(tab, false)
	tab.slot = slot
	tab:SetScript("OnClick", function(self, button)
		local key = Window:KeyForSlot(slot)
		if button == "RightButton" then
			if key and key ~= ALL then
				Window:OpenTabMenu(self, slot, key)
			elseif slot == "dyn" then
				Window:OpenSwitchMenu(self)
			end
		else
			Window:ActivateSlot(slot)
			-- No whisper is opened on a tab switch; the next Enter whispers the person of the tab ("All" gives
			-- the chat back its previous type). A click on a name in the chat still opens the whisper right away.
			if key and key ~= ALL then
				Friends:PrimeWhisper(key)
			else
				Friends:ResetPrimedWhisper()
			end
		end
	end)
	tab:SetScript("OnEnter", function(self)
		self:SetAlpha(ALPHA_HOVER)
		local key = Window:KeyForSlot(slot)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(key and TabLabel(key) or "", 1, 1, 1)
		-- Friends: the friend list's information (status, character, zone, note) above the click hints.
		local friend = key and key ~= ALL and Friends:Find(key)
		if friend then
			Friends:AddTooltipLines(GameTooltip, friend)
			GameTooltip:AddLine(" ")
		end
		if slot == "dyn" then
			GameTooltip:AddLine(Settings().pick and L.WINDOW_SWITCH_PICKED or L.WINDOW_SWITCH_AUTO, 0.8, 0.8, 0.8, true)
		elseif slot ~= "all" then
			GameTooltip:AddLine(L.WINDOW_FAVORITE, 0.8, 0.8, 0.8, true)
		end
		AddHint(slot == "all" and L.WINDOW_TAB_SHOW or L.WINDOW_TAB_REPLY, L.CLICK_LEFT)
		if key and key ~= ALL then
			AddHint(L.WINDOW_TAB_MENU, L.CLICK_RIGHT)
		elseif slot == "dyn" then
			AddHint(L.WINDOW_SWITCH_CHOOSE, L.CLICK_RIGHT)
		end
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function(self)
		self:SetAlpha(self.restAlpha or ALPHA_NORMAL)
		GameTooltip:Hide()
	end)
	MakeDraggable(tab, frame)
	tabs[slot] = tab
	return tab
end

-- Small icon next to the switch slot: choose which chat it shows, pin favorites.
local function CreateSwitchButton()
	local frame = Window.frame
	local button = CreateFrame("Button", nil, frame)
	button:SetSize(SWITCH_SIZE, SWITCH_SIZE)
	button:SetFrameLevel(frame:GetFrameLevel() + 10)
	-- Blizzard's chat channel icon; no own artwork.
	button:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
	button:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Down")
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	-- Left: switch menu (its last entry opens the options too). Right: options directly.
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnClick", function(self, mouseButton)
		if mouseButton == "RightButton" then
			ChatPlus:OpenOptions()
		else
			Window:OpenSwitchMenu(self)
		end
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L.WINDOW_SWITCH_TITLE, 1, 1, 1)
		GameTooltip:AddLine(L.WINDOW_SWITCH_DESC, 0.8, 0.8, 0.8, true)
		AddHint(L.WINDOW_SWITCH_CHOOSE, L.CLICK_LEFT)
		AddHint(L.HINT_OPTIONS, L.CLICK_RIGHT)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	MakeDraggable(button, frame)
	Window.switchButton = button
	return button
end

-- Paging through the switch slot: non-favorites in the order of the people list (newest conversation first).
-- Not the unread ranking: that changes as soon as a chat is opened and read, so paging would jump around.
function Window:SwitchCandidates()
	local keys = {}
	for _, key in ipairs(History():GetPartners()) do
		if not self:IsFavorite(key) then
			keys[#keys + 1] = key
		end
	end
	return keys
end

-- step 1: next (older) conversation, -1: previous (newer); wraps around at both ends.
function Window:StepSwitch(step)
	local keys = self:SwitchCandidates()
	if #keys == 0 then
		return
	end
	local position = 0
	for index, key in ipairs(keys) do
		if key == self.dynKey then
			position = index
			break
		end
	end
	if position == 0 and step < 0 then
		position = 1
	end
	local key = keys[(position - 1 + step) % #keys + 1]
	self:Open(key)
	Friends:PrimeWhisper(key)
end

local function CreateArrowButton(step)
	local frame = Window.frame
	local button = CreateFrame("Button", nil, frame)
	button:SetSize(ARROW_SIZE, ARROW_SIZE)
	button:SetFrameLevel(frame:GetFrameLevel() + 10)
	local art = step < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
	button:SetNormalTexture(art .. "Up")
	button:SetPushedTexture(art .. "Down")
	button:SetDisabledTexture(art .. "Disabled")
	button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	button:SetScript("OnClick", function()
		Window:StepSwitch(step)
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(step < 0 and L.WINDOW_SWITCH_PREV or L.WINDOW_SWITCH_NEXT, 1, 1, 1)
		GameTooltip:AddLine(L.WINDOW_SWITCH_STEP_DESC, 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	MakeDraggable(button, frame)
	return button
end

-- "top": All, favorites and switch slot in one row above the window.
-- "right": All and switch slot above, the favorites as tabs down the right edge.
function Window:LayoutTabs()
	local frame = self.frame
	if not frame then
		return
	end
	for _, slot in ipairs(SLOTS) do
		if not tabs[slot] then
			CreateTab(slot)
		end
	end
	local switch = self.switchButton or CreateSwitchButton()
	self.prevButton = self.prevButton or CreateArrowButton(-1)
	self.nextButton = self.nextButton or CreateArrowButton(1)
	local prev, nextButton = self.prevButton, self.nextButton
	self:UpdateSwitchSlot()

	local onSide = FavoritesOnSide()
	for _, slot in ipairs(SLOTS) do
		tabs[slot]:SetShown(self:KeyForSlot(slot) ~= nil)
		tabs[slot]:ClearAllPoints()
		SetSide(tabs[slot], onSide and FavoriteIndex(slot) ~= nil)
	end
	-- Tabs stand on the window's background like Blizzard's (FCF_SetTabPosition).
	local base = (frame.GetName and frame:GetName() and _G[frame:GetName() .. "Background"]) or frame
	switch:ClearAllPoints()
	switch:SetPoint("BOTTOMRIGHT", base, "TOPRIGHT", -2, -5)

	-- Top row, right to left.
	local row = { "dyn" }
	if not onSide then
		for index = TOP_FAVORITES, 1, -1 do
			row[#row + 1] = FAV_SLOTS[index]
		end
	end
	row[#row + 1] = "all"
	-- Arrows around the switch slot ("All  < Chat >"), only while it shows someone.
	local paging = tabs.dyn:IsShown()
	prev:SetShown(paging)
	nextButton:SetShown(paging)
	prev:ClearAllPoints()
	nextButton:ClearAllPoints()
	local canStep = paging and #self:SwitchCandidates() > 1
	prev:SetEnabled(canStep)
	nextButton:SetEnabled(canStep)

	local previous = switch
	for _, slot in ipairs(row) do
		local tab = tabs[slot]
		if tab:IsShown() then
			if slot == "dyn" then
				nextButton:SetPoint("BOTTOMRIGHT", base, "TOPRIGHT", -(SWITCH_SIZE + 4), 0)
				tab:SetPoint("BOTTOMRIGHT", nextButton, "BOTTOMLEFT", 0, 0)
				prev:SetPoint("BOTTOMRIGHT", tab, "BOTTOMLEFT", 0, 0)
				previous = prev
			elseif previous == switch then
				tab:SetPoint("BOTTOMRIGHT", base, "TOPRIGHT", -(SWITCH_SIZE + 6), 0)
			else
				tab:SetPoint("BOTTOMRIGHT", previous, "BOTTOMLEFT", 0, 0)
			end
			if slot ~= "dyn" then
				previous = tab
			end
		end
	end

	if onSide then
		local above
		for _, slot in ipairs(FAV_SLOTS) do
			local tab = tabs[slot]
			if tab:IsShown() then
				-- Rotated tabs sit flush on the window's right edge, one below the other.
				if above then
					tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
				else
					tab:SetPoint("TOPLEFT", base, "TOPRIGHT", 0, -4)
				end
				above = tab
			end
		end
	end
	self:UpdateTabs()
end

-- Blizzard's look: selected tab with the active art and gold text, others dimmed, new messages glow and flash.
function Window:UpdateTabs()
	local active = Settings().slot
	for slot, tab in pairs(tabs) do
		local key = self:KeyForSlot(slot)
		if key then
			local isActive = slot == active
			local label = ShortLabel(key)
			if FavoriteIndex(slot) then
				label = "|TInterface\\Common\\FavoritesIcon:0|t" .. label
			end
			local count = UnreadFor(key)
			if count > 0 then
				label = label .. " (" .. count .. ")"
			end
			-- Friends in bold; persons in the color of the class they play now (friends) or were last seen with.
			local friend = key ~= ALL and Friends:Find(key) or nil
			tab.label:SetFontObject(friend and BoldFont() or GameFontNormalSmall)
			local statusIcon = Friends:StatusIcon(friend)
			if statusIcon then
				tab.status:SetTexture(statusIcon)
			end
			tab.status:SetShown(statusIcon ~= nil)
			tab:SetText(label)
			local width = tab.label:GetStringWidth()
			width = type(width) == "number" and width or TAB_MIN_WIDTH
			if tab.side then
				-- Final width is set below: every side tab gets the widest one's.
				tab.sideWidth = math.min(math.max(width + SIDE_PADDING, SIDE_MIN_WIDTH), TAB_MAX_WIDTH)
				tab:SetWidth(tab.sideWidth)
			else
				tab:SetWidth(math.min(math.max(width + TAB_PADDING, TAB_MIN_WIDTH), TAB_MAX_WIDTH))
			end
			tab.label:SetWidth(tab:GetWidth() - 8)

			for _, part in ipairs(ACTIVE_PARTS) do
				local texture = Part(tab, part)
				if texture then
					texture:SetShown(isActive)
				end
			end
			local partner = key ~= ALL and History():GetPartner(key) or nil
			local classColor = Friends:ClassColor((friend and friend.classFile) or (partner and partner.c))
			if classColor then
				tab.label:SetTextColor(classColor.r, classColor.g, classColor.b)
			elseif isActive then
				tab.label:SetTextColor(SELECTED_TEXT.r, SELECTED_TEXT.g, SELECTED_TEXT.b)
			else
				tab.label:SetTextColor(0.8, 0.8, 0.8)
			end
			local alerting = count > 0 and not isActive
			-- Favorites glow red all over; "All" and the switch slot keep Blizzard's glow.
			local favorite = FavoriteIndex(slot) ~= nil
			local glowing = alerting and not favorite
			local glow = Part(tab, "glow")
			glow:SetShown(glowing)
			if glow.FlashAnim then
				-- Blinks until read; not restarted on every refresh so the pulse stays even.
				if glowing then
					if not glow.FlashAnim:IsPlaying() then
						glow.FlashAnim:Play()
					end
				else
					glow.FlashAnim:Stop()
				end
			end
			ShowAlert(tab, alerting and favorite)
			tab.restAlpha = (isActive or alerting) and ALPHA_SELECTED or ALPHA_NORMAL
			if not tab:IsMouseOver() then
				tab:SetAlpha(tab.restAlpha)
			end
		end
	end
	-- Side tabs all as wide as the longest name.
	local widest = 0
	for slot, tab in pairs(tabs) do
		if tab.side and self:KeyForSlot(slot) then
			widest = math.max(widest, tab.sideWidth or 0)
		end
	end
	for _, tab in pairs(tabs) do
		if tab.side and widest > 0 then
			tab:SetWidth(widest)
			tab.label:SetWidth(widest - 8)
		end
	end
end

-- A person's tab counts as read while it is active and the window on screen. "All" reads nobody: the counts behind
-- the names stay until that person's tab is opened, you reply, or their history is shown.
function Window:MarkActiveRead()
	local frame = self.frame
	if not (frame and frame:IsVisible()) then
		return
	end
	local key = self:ActiveKey()
	if key ~= ALL then
		History():MarkRead(key)
	end
end

function Window:CreateTabs()
	self:LayoutTabs()
end

----------------------------------------------------------------------
-- Switch menu
----------------------------------------------------------------------

local MENU_LIMIT = 20

local function PartnerLabel(key)
	local label = TabLabel(key)
	local count = History():Unread(key)
	if count > 0 then
		label = label .. " (" .. count .. ")"
	end
	if Window:IsFavorite(key) then
		label = "|TInterface\\Common\\FavoritesIcon:0|t" .. label
	end
	return label
end

local function FillSwitchMenu(_, root)
	root:CreateTitle(L.WINDOW_SWITCH_TITLE)
	local auto = root:CreateButton((Settings().pick and "" or "> ") .. L.WINDOW_SWITCH_AUTO_ENTRY, function()
		Window:Open(nil)
	end)
	auto:SetTooltip(function(tooltip)
		tooltip:AddLine(L.WINDOW_SWITCH_AUTO, 1, 1, 1, true)
	end)
	root:CreateDivider()
	local favorites = Settings().favorites
	for index, key in ipairs(Window:RankedPartners(true)) do
		if index > MENU_LIMIT then
			break
		end
		local entry = root:CreateButton(PartnerLabel(key))
		entry:CreateButton(L.WINDOW_MENU_SHOW, function()
			Window:Open(key)
		end)
		if Window:IsFavorite(key) then
			entry:CreateButton(L.WINDOW_UNPIN, function()
				Window:Unpin(key)
			end)
		elseif #favorites >= MAX_FAVORITES then
			entry:CreateButton(L.WINDOW_PIN_REPLACE:format(TabLabel(favorites[1])), function()
				Window:Pin(key)
			end)
		else
			entry:CreateButton(L.WINDOW_PIN, function()
				Window:Pin(key)
			end)
		end
		entry:CreateButton(L.MENU_HISTORY, function()
			History():ShowPerson(key)
		end)
	end
	root:CreateDivider()
	root:CreateButton(L.WINDOW_MENU_ALL_PEOPLE, function()
		History():ShowPartners()
	end)
	root:CreateButton(L.HINT_OPTIONS, function()
		ChatPlus:OpenOptions()
	end)
end

-- Removes a person's conversation: stored lines, unread count, favorite place and switch slot choice.
function Window:DeleteChat(key)
	if not key or key == ALL then
		return
	end
	local settings = Settings()
	local wasActive = self:ActiveKey() == key
	for index = #settings.favorites, 1, -1 do
		if settings.favorites[index] == key then
			table.remove(settings.favorites, index)
		end
	end
	if settings.pick == key then
		settings.pick = nil
	end
	if self.dynKey == key then
		self.dynKey = nil
	end
	History():Clear(key)
	if wasActive or not self.frame then
		self:ActivateSlot("all")
	else
		self:LayoutTabs()
	end
end

StaticPopupDialogs["CHATPLUS_DELETE_CHAT"] = {
	text = L.WINDOW_DELETE_CONFIRM,
	button1 = YES or "Yes",
	button2 = NO or "No",
	OnAccept = function(_, key)
		Window:DeleteChat(key)
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

-- Right-click on a person's tab: whisper via Battle.net or to the character being played, then the tab's own action.
function Window:OpenTabMenu(owner, slot, key)
	local function fill(_, root)
		root:CreateTitle(TabLabel(key))
		local targets = Friends:WhisperTargets(key)
		if targets.bn then
			root:CreateButton(L.WINDOW_WHISPER_BN, function()
				Window:ActivateSlot(slot)
				Friends:Whisper(key, Window.frame, "bn")
			end)
		end
		if targets.character then
			root:CreateButton(L.WINDOW_WHISPER_CHARACTER:format(Ambiguate and Ambiguate(targets.character, "none") or targets.character), function()
				Window:ActivateSlot(slot)
				Friends:Whisper(key, Window.frame, "character")
			end)
		end
		root:CreateDivider()
		if slot == "dyn" then
			-- The person on the switch slot can be pinned right here (at ten favorites the oldest one goes).
			local favorites = Settings().favorites
			local label = #favorites >= MAX_FAVORITES and L.WINDOW_PIN_REPLACE:format(TabLabel(favorites[1])) or L.WINDOW_PIN
			root:CreateButton(label, function()
				Window:Pin(key)
			end)
			root:CreateButton(L.WINDOW_SWITCH_CHOOSE, function()
				Window:OpenSwitchMenu(owner)
			end)
		else
			root:CreateButton(L.WINDOW_UNPIN, function()
				Window:Unpin(key)
			end)
		end
		-- Deleting asks first; the conversation cannot be brought back.
		root:CreateButton(L.WINDOW_DELETE_CHAT, function()
			StaticPopup_Show("CHATPLUS_DELETE_CHAT", TabLabel(key), nil, key)
		end)
	end
	if MenuUtil and MenuUtil.CreateContextMenu then
		local ok, err = pcall(MenuUtil.CreateContextMenu, owner, fill)
		if ok then
			return
		end
		ChatPlus:Debug("window: menu failed: %s", tostring(err))
	end
	-- Without the menu API: the tab's own action as before.
	if slot == "dyn" then
		self:OpenSwitchMenu(owner)
	else
		self:Unpin(key)
	end
end

function Window:OpenSwitchMenu(owner)
	if MenuUtil and MenuUtil.CreateContextMenu then
		local ok, err = pcall(MenuUtil.CreateContextMenu, owner, FillSwitchMenu)
		if ok then
			return
		end
		ChatPlus:Debug("window: menu failed: %s", tostring(err))
	end
	-- Without the menu API the clickable people list in the chat does the same job.
	History():ShowPartners()
end

----------------------------------------------------------------------
-- Content
----------------------------------------------------------------------

function Window:ActivateSlot(slot)
	local frame = self:GetFrame(true)
	if not frame then
		return
	end
	local settings = Settings()
	-- Leaving the switch slot lets it follow the unread count again.
	if settings.slot == "dyn" and slot ~= "dyn" then
		settings.slot = slot
		self.dynKey = nil
		self:UpdateSwitchSlot()
	end
	if not self:KeyForSlot(slot) then
		slot = "all"
	end
	settings.slot = slot
	local key = self:ActiveKey()
	if frame.Clear then
		frame:Clear()
	end
	local unread = key ~= ALL and History():Unread(key) or 0
	local marked = History():Show(settings.replayCount, { frame }, key ~= ALL and key or nil, unread)
	self:ScheduleNewLineRemoval(frame, marked)
	if not frame:IsShown() then
		frame:Show()
	end
	self:LayoutTabs()
	self:MarkActiveRead()
	self:UpdateTabs()
end

-- The "new messages" line stays for NEW_LINE_SECONDS, then it is taken out of the window (one timer, no OnUpdate).
-- Switching tabs clears the window anyway, so a pending timer is cancelled.
local NEW_LINE_SECONDS = 30

function Window:ScheduleNewLineRemoval(frame, marked)
	if self.newLineTimer then
		self.newLineTimer:Cancel()
		self.newLineTimer = nil
	end
	if not (marked and C_Timer and C_Timer.NewTimer) then
		return
	end
	local line = History():NewMessagesLine()
	self.newLineTimer = C_Timer.NewTimer(NEW_LINE_SECONDS, function()
		self.newLineTimer = nil
		if frame.RemoveMessagesByPredicate then
			frame:RemoveMessagesByPredicate(function(message)
				return message == line
			end)
		else
			-- Clients without the predicate removal draw the tab again; it is read by now, so no line.
			self:ActivateSlot(Settings().slot)
		end
	end)
end

-- Shows a person: on their favorite tab if pinned, otherwise on the switch slot. nil returns the slot to automatic.
function Window:Open(key)
	if not self:GetFrame(true) then
		ChatPlus:Print(L.WINDOW_FAILED)
		return
	end
	local settings = Settings()
	if key == nil then
		settings.pick = nil
		if settings.slot == "dyn" then
			self.dynKey = nil
		end
		self:LayoutTabs()
		return
	end
	for index, favorite in ipairs(settings.favorites) do
		if favorite == key then
			self:ActivateSlot(FAV_SLOTS[index])
			return
		end
	end
	settings.pick = key
	self.dynKey = key
	self:ActivateSlot("dyn")
end

-- Pins a person as favorite tab. With all places taken the oldest favorite gives way.
function Window:Pin(key)
	if not key or not self:GetFrame(true) then
		return
	end
	local favorites = Settings().favorites
	if self:IsFavorite(key) then
		self:Open(key)
		return
	end
	if #favorites >= MAX_FAVORITES then
		table.remove(favorites, 1)
	end
	favorites[#favorites + 1] = key
	if Settings().pick == key then
		Settings().pick = nil
	end
	if self.dynKey == key then
		self.dynKey = nil
	end
	self:MergeChats()
	self:Open(key)
end

function Window:Unpin(key)
	local settings = Settings()
	local wasActive = self:ActiveKey() == key
	for index = #settings.favorites, 1, -1 do
		if settings.favorites[index] == key then
			table.remove(settings.favorites, index)
		end
	end
	if wasActive then
		self:ActivateSlot("all")
	else
		self:LayoutTabs()
	end
end

----------------------------------------------------------------------
-- Live whispers
----------------------------------------------------------------------

local WHISPER_EVENTS = { "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM" }

local function PartnerKey(event, sender, bnSenderID)
	if event:find("_BN_") then
		return ChatPlus:GetModule("History"):BattleNetKey(bnSenderID)
	end
	local key = ChatPlus:SafeString(sender)
	return key and Friends:MergeKey(key)
end

-- Filters get the frame as first argument, so hiding works for this window alone. Unknown senders (secret values)
-- stay visible: hiding a whisper nobody can read later would lose it.
-- Whisper events and whether they are own ("o") and Battle.net ("bn").
local MESSENGER_EVENTS = {
	CHAT_MSG_WHISPER = {},
	CHAT_MSG_WHISPER_INFORM = { o = true },
	CHAT_MSG_BN_WHISPER = { bn = true },
	CHAT_MSG_BN_WHISPER_INFORM = { o = true, bn = true },
}

-- Messenger look in this window: Blizzard's line is hidden here and the same whisper added by Chat+, own ones right
-- in the class color, the others left, both wrapped at three quarters of the width. Secret text or an unknown
-- partner keeps Blizzard's line.
local function ShowMessenger(frame, event, message, key, sender, guid)
	local info = MESSENGER_EVENTS[event]
	if not (info and Settings().ownRight and key) then
		return false
	end
	message = ChatPlus:SafeString(message)
	if not message then
		return false
	end
	local history = History()
	local partner = history:GetPartner(key)
	local entry = { t = time(), m = message, o = info.o, p = key, bn = (info.bn or key:sub(1, 3) == "BN:") or nil, c = partner and partner.c }
	-- A character whisper shown in a Battle.net friend's conversation keeps the character it went through.
	if not info.bn and entry.bn then
		local raw = ChatPlus:SafeString(sender)
		entry.ch = raw and (Ambiguate and Ambiguate(raw, "none") or raw)
		entry.cc = history:ClassOf(guid)
	end
	entry.mx = (partner and partner.mixed) or entry.ch ~= nil
	if info.o then
		entry.me, entry.mc = history:OwnCharacter(info.bn)
	end
	local line, r, g, b
	if info.o then
		line, r, g, b = history:FormatOwn(entry, history:TimestampFormat())
	else
		line, r, g, b = history:FormatEntry(entry, history:TimestampFormat())
	end
	Frames:AddMessengerLines(frame, line, r, g, b, info.o)
	return true
end

local function PersonFilter(frame, event, message, sender, _, _, _, _, _, _, _, _, _, guid, bnSenderID)
	if frame ~= Window.frame then
		return false
	end
	local key = PartnerKey(event, sender, bnSenderID)
	local active = Window:ActiveKey()
	if active ~= ALL and (key == nil or key ~= active) then
		return key ~= nil
	end
	return ShowMessenger(frame, event, message, key, sender, guid)
end

-- A whisper that lands in the visible active tab is read right away. A new whisper from a favorite plays the
-- own sound, unless that tab is open on screen.
function Window:WhisperStored(_, key, record)
	local active = self:ActiveKey()
	local onScreen = active == key and self.frame and self.frame:IsVisible()
	if active == key then
		self:MarkActiveRead()
	end
	local settings = Settings()
	if record and not record.o and settings.sound and not onScreen and self:IsFavorite(key) then
		ChatPlus:PlaySound(settings.soundName)
	end
	if record and record.o then
		self:FollowOwnWhisper(key)
	end
end

-- Own whisper: the window shows it right away. Written to someone other than the open person (reply key, /w, name
-- link), the person filter hid the line, so the window switches to that person and draws it from the history.
-- A window scrolled up jumps to the newest line. Deferred by one frame: the history and every chat frame must have
-- handled the event first, otherwise the line would be missing from the redraw or shown twice.
function Window:FollowOwnWhisper(key)
	if not (key and not key:find("?", 1, true) and self.frame and self.frame:IsVisible() and C_Timer) then
		return
	end
	C_Timer.After(0, function()
		local frame = self.frame
		if not (frame and frame:IsVisible()) then
			return
		end
		local active = self:ActiveKey()
		if active ~= ALL and active ~= key then
			self:Open(key)
		elseif frame.ScrollToBottom then
			frame:ScrollToBottom()
		end
	end)
end

-- A revealed censored whisper: the open tab is drawn again from the history, which now holds the real text.
function Window:HistoryLineChanged(_, key)
	local active = self:ActiveKey()
	if self.frame and self.frame:IsVisible() and (active == ALL or active == key) then
		self:ActivateSlot(Settings().slot)
	end
end

-- New unread whispers may move another person onto the switch slot.
function Window:UnreadChanged()
	if self.frame then
		self:LayoutTabs()
	end
end

-- Dropped chats leave the switch slot; an open one hands the window back to "All".
function Window:ChatsPruned(_, dropped)
	local settings = Settings()
	local activeKey = self:ActiveKey()
	local activeGone = false
	for _, key in ipairs(dropped) do
		if settings.pick == key then
			settings.pick = nil
		end
		if self.dynKey == key then
			self.dynKey = nil
		end
		activeGone = activeGone or key == activeKey
	end
	if not self.frame then
		return
	end
	if activeGone then
		self:ActivateSlot("all")
	else
		self:LayoutTabs()
	end
end

function Window:SettingsChanged()
	if self.frame then
		self:LayoutTabs()
	end
end

-- Version with free tabs: they become favorites.
local function MigrateSettings()
	local settings = Settings()
	if type(settings.tabs) == "table" then
		for _, key in ipairs(settings.tabs) do
			if #settings.favorites < MAX_FAVORITES then
				settings.favorites[#settings.favorites + 1] = key
			end
		end
		settings.tabs = nil
	end
	if settings.active ~= nil then
		settings.active = nil
		settings.slot = "all"
	end
end

----------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------

-- Friend status and the played class change without a whisper; these refresh bold and colors.
local FRIEND_EVENTS = {
	"FRIENDLIST_UPDATE",
	"BN_FRIEND_INFO_CHANGED",
	"BN_FRIEND_ACCOUNT_ONLINE",
	"BN_FRIEND_ACCOUNT_OFFLINE",
	"BN_FRIEND_LIST_SIZE_CHANGED",
}

-- They fire in bursts at login; one refresh on the next frame is enough.
function Window:RefreshFriends()
	if self.refreshQueued or not self.frame then
		return
	end
	self.refreshQueued = true
	C_Timer.After(0, function()
		self.refreshQueued = false
		self:MergeChats()
		self:UpdateTabs()
	end)
end

-- Folds a favorite Battle.net friend's character chats into the friend's tab; the character tab goes away.
function Window:MergeChats()
	local moved = History():MergeConversations()
	if not next(moved) then
		return
	end
	local settings = Settings()
	local activeKey = self:ActiveKey()
	for from in pairs(moved) do
		for index = #settings.favorites, 1, -1 do
			if settings.favorites[index] == from then
				table.remove(settings.favorites, index)
			end
		end
		if settings.pick == from then
			settings.pick = nil
		end
		if self.dynKey == from then
			self.dynKey = nil
		end
	end
	if moved[activeKey] then
		self:Open(moved[activeKey])
	elseif self.frame then
		self:LayoutTabs()
	end
end

function Window:OnInitialize()
	for _, event in ipairs(WHISPER_EVENTS) do
		Frames:AddMessageEventFilter(event, PersonFilter)
	end
	ChatPlus:On("WhisperStored", self)
	ChatPlus:On("HistoryLineChanged", self)
	ChatPlus:On("UnreadChanged", self)
	ChatPlus:On("SettingsChanged", self)
	ChatPlus:On("ChatsPruned", self)
	ChatPlus:RegisterModuleEvent(self, "PLAYER_ENTERING_WORLD")
	for _, event in ipairs(FRIEND_EVENTS) do
		ChatPlus:RegisterModuleEvent(self, event, "RefreshFriends")
	end
	MigrateSettings()
end

function Window:PLAYER_ENTERING_WORLD(_, isInitialLogin, isReloadingUi)
	if self.started or not (isInitialLogin or isReloadingUi) then
		return
	end
	self.started = true
	if not ChatPlus.db.window.enabled then
		return
	end
	-- Same delay as the history replay: chat windows are restored from the server after login.
	C_Timer.After(2, function()
		self:MergeChats()
		self:ActivateSlot(Settings().slot)
	end)
end
