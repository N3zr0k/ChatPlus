local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L

-- Plain Blizzard widgets instead of AceConfig: the addon must run without library dependencies.
-- Layout: "Chat+" is an overview page, all settings live in the "General" subcategory.
-- Widgets taken from ChatPlus (same author).

local PADDING = 16
local SECTION_GAP = 22

----------------------------------------------------------------------
-- Widgets
----------------------------------------------------------------------

local function CreatePanel(name)
	local panel = CreateFrame("Frame")
	panel.name = name
	panel.refreshers = {}
	panel:Hide()
	panel:SetScript("OnShow", function(self)
		for _, refresh in ipairs(self.refreshers) do
			refresh()
		end
	end)
	return panel
end

-- Pages can be taller than the settings window, so their widgets sit on a scrolling content frame. The content shares
-- the page's refreshers; `last` (set by the page) is the lowest widget and decides the scroll height.
local function CreateScrollContent(page)
	local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -4)
	scroll:SetPoint("BOTTOMRIGHT", -28, 4)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 800)
	content.refreshers = page.refreshers
	scroll:SetScrollChild(content)
	scroll:SetScript("OnSizeChanged", function(_, width)
		if width and width > 1 then
			content:SetWidth(width)
		end
	end)
	-- Text wraps only once it is laid out, so the height is measured a moment after every refresh.
	local function UpdateHeight()
		local top, bottom = content:GetTop(), content.last and content.last:GetBottom()
		if type(top) == "number" and type(bottom) == "number" then
			content:SetHeight(math.max(top - bottom + PADDING + 20, 1))
		end
	end
	local function Schedule()
		if C_Timer and C_Timer.After then
			C_Timer.After(0.05, UpdateHeight)
		end
	end
	table.insert(page.refreshers, Schedule)
	page:HookScript("OnShow", function()
		content:SetWidth(math.max(scroll:GetWidth(), 1))
		Schedule()
	end)
	return content
end

local function Refresh(panel)
	for _, refresh in ipairs(panel.refreshers) do
		refresh()
	end
end

local function CreateHeader(panel, title, subtitle)
	local text = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	text:SetPoint("TOPLEFT", PADDING, -PADDING)
	text:SetText(ChatPlus:Colorize(title, "primary"))

	local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -6)
	sub:SetPoint("RIGHT", -PADDING, 0)
	sub:SetJustifyH("LEFT")
	sub:SetText(subtitle or "")
	return sub
end

-- Section title with a thin rule, so groups read as blocks instead of a loose checkbox list.
local function CreateSection(panel, anchor, title)
	local text = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	text:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -SECTION_GAP)
	text:SetText(ChatPlus:Colorize(title, "accent"))

	local line = ChatPlus:CreateDivider(panel)
	line:SetPoint("LEFT", text, "RIGHT", 8, 0)
	line:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
	return text
end

-- Returns the checkbox and the lowest region below it, so the next widget can anchor there.
local function CreateCheckbox(panel, anchor, label, description, getter, setter, indent)
	local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	check:SetSize(26, 26)
	check:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", indent or 0, -8)

	-- Own label because the template's text field is named differently across clients.
	local text = check:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("LEFT", check, "RIGHT", 4, 1)
	text:SetText(label)
	check.label = text

	local bottom = check
	local desc
	if description then
		desc = check:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		desc:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -2)
		desc:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
		desc:SetJustifyH("LEFT")
		desc:SetText(description)
		bottom = desc
	end

	check:SetScript("OnClick", function(self)
		setter(self:GetChecked() and true or false)
		ChatPlus:Fire("SettingsChanged")
		Refresh(panel)
	end)
	table.insert(panel.refreshers, function()
		check:SetChecked(getter())
	end)
	-- Anchor following widgets to the left edge of the checkbox, not to the indented description.
	local anchorFrame = CreateFrame("Frame", nil, panel)
	anchorFrame:SetSize(1, 1)
	anchorFrame:SetPoint("TOPLEFT", check, "LEFT", -(indent or 0), 0)
	anchorFrame:SetPoint("BOTTOM", bottom, "BOTTOM")

	if desc then
		-- Without the grey texts the explanation shows as a tooltip on the option; the label is clickable too.
		local width = text:GetStringWidth()
		if type(width) == "number" then
			check:SetHitRectInsets(0, -(width + 8), 0, 0)
		end
		check:SetScript("OnEnter", function(self)
			if ChatPlus.db.showDescriptions == false then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(label, 1, 1, 1)
				GameTooltip:AddLine(description, 0.8, 0.8, 0.8, true)
				GameTooltip:Show()
			end
		end)
		check:SetScript("OnLeave", function()
			GameTooltip:Hide()
		end)
		table.insert(panel.refreshers, function()
			local show = ChatPlus.db.showDescriptions ~= false
			desc:SetShown(show)
			anchorFrame:SetPoint("BOTTOM", show and desc or check, "BOTTOM")
		end)
	end
	return check, anchorFrame
end

local function SetCheckboxEnabled(check, enabled)
	if enabled then
		check:Enable()
		check.label:SetFontObject("GameFontHighlight")
	else
		check:Disable()
		check.label:SetFontObject("GameFontDisable")
	end
end

local function CreateButton(panel, label, anchor, x)
	local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	button:SetSize(190, 24)
	button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x or 0, -10)
	button:SetText(label)
	return button
end

local function CreateNote(panel, anchor)
	local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	text:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
	text:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
	text:SetJustifyH("LEFT")
	return text
end

-- Label with a row of checkboxes that behave like radio buttons (as the time choices), up to `perRow` per row.
-- choices: { { label, value } }. Returns a frame below the last row and the checkboxes.
local function CreateChoiceRow(panel, anchor, title, choices, getter, setter, spacing, perRow)
	local label = CreateNote(panel, anchor)
	label:SetText(title)
	local checks, rowStart = {}, nil
	for index, choice in ipairs(choices) do
		local check = CreateCheckbox(panel, label, choice[1], nil,
			function() return getter() == choice[2] end,
			function() setter(choice[2]) end, 30)
		local column = (index - 1) % (perRow or #choices)
		if column == 0 then
			if rowStart then
				check:ClearAllPoints()
				check:SetPoint("TOPLEFT", rowStart, "BOTTOMLEFT", 0, -2)
			end
			rowStart = check
		else
			check:ClearAllPoints()
			check:SetPoint("LEFT", checks[index - 1], "RIGHT", spacing, 0)
		end
		checks[index] = check
	end
	local bottom = CreateFrame("Frame", nil, panel)
	bottom:SetSize(1, 1)
	bottom:SetPoint("LEFT", label, "LEFT")
	bottom:SetPoint("BOTTOM", rowStart, "BOTTOM")
	return bottom, checks
end

StaticPopupDialogs["CHATPLUS_CLEAR_HISTORY"] = {
	text = L.HISTORY_CLEAR_CONFIRM,
	button1 = YES or "Yes",
	button2 = NO or "No",
	OnAccept = function()
		local history = ChatPlus:GetModule("History")
		if history then
			history:Clear()
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

----------------------------------------------------------------------
-- Main page: overview
----------------------------------------------------------------------

-- Icon in the name: the settings list shows nothing else of the addon, Blizzard adds no TOC icon there.
local mainPanel = CreatePanel(("|T%s:16:16|t %s"):format(ChatPlus.icon, ChatPlus:Colorize(ChatPlus.title, "primary")))

do
	local logo = mainPanel:CreateTexture(nil, "ARTWORK")
	logo:SetSize(64, 64)
	logo:SetPoint("TOPLEFT", PADDING, -PADDING)
	logo:SetTexture(ChatPlus.logo)

	local info = mainPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	info:SetPoint("LEFT", logo, "RIGHT", PADDING, 0)
	info:SetJustifyH("LEFT")
	local muted = ChatPlus.colors.neutralDark.hex
	info:SetText(("%s\n|cff%s%s:|r %s\n|cff%s%s:|r %s"):format(ChatPlus:Colorize(ChatPlus.title, "primary"),
		muted, L.VERSION, ChatPlus.version, muted, L.AUTHOR, ChatPlus.author))

	local intro = mainPanel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	intro:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -PADDING)
	intro:SetPoint("RIGHT", -PADDING, 0)
	intro:SetJustifyH("LEFT")
	intro:SetSpacing(3)
	intro:SetText(L.OVERVIEW_TEXT)

	local hint = mainPanel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	hint:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -12)
	hint:SetText(L.OVERVIEW_HINT)
end

----------------------------------------------------------------------
-- Subcategory: General
----------------------------------------------------------------------

local generalPanel = CreatePanel(L.CATEGORY_GENERAL)
-- Legacy interface options nest a panel under its parent by name.
generalPanel.parent = mainPanel.name

do
	local panel = CreateScrollContent(generalPanel)
	local header = CreateHeader(panel, L.CATEGORY_GENERAL, L.GENERAL_SUBTITLE)
	local db = function() return ChatPlus.db end

	-- Display
	local displaySection = CreateSection(panel, header, L.SECTION_DISPLAY)
	local _, afterDescriptions = CreateCheckbox(panel, displaySection, L.OPT_DESCRIPTIONS, L.OPT_DESCRIPTIONS_DESC,
		function() return db().showDescriptions ~= false end,
		function(value) db().showDescriptions = value end)

	-- The time is Blizzard's own chat timestamp; the three choices behave like radio buttons.
	local timeLabel = CreateNote(panel, afterDescriptions)
	timeLabel:SetText(L.OPT_TIME)
	local timeChecks, previous = {}, nil
	for index, value in ipairs(ChatPlus.TIME_FORMATS) do
		local check = CreateCheckbox(panel, timeLabel, L["OPT_TIME_" .. index], nil,
			function() return ChatPlus:GetTimeFormat() == value end,
			function() ChatPlus:SetTimeFormat(value) end, 30)
		if previous then
			check:ClearAllPoints()
			check:SetPoint("LEFT", previous, "RIGHT", 110, 0)
		end
		timeChecks[index] = check
		previous = check
	end
	local timeDesc = CreateNote(panel, timeChecks[1])
	timeDesc:SetFontObject("GameFontDisableSmall")
	timeDesc:SetText(L.OPT_TIME_DESC)
	timeDesc:ClearAllPoints()
	timeDesc:SetPoint("TOPLEFT", timeChecks[1], "BOTTOMLEFT", 0, -2)
	timeDesc:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
	local timeAnchor = CreateFrame("Frame", nil, panel)
	timeAnchor:SetSize(1, 1)
	timeAnchor:SetPoint("LEFT", timeLabel, "LEFT")
	timeAnchor:SetPoint("BOTTOM", timeDesc, "BOTTOM")
	table.insert(panel.refreshers, function()
		local show = db().showDescriptions ~= false
		timeDesc:SetShown(show)
		timeAnchor:SetPoint("BOTTOM", show and timeDesc or timeChecks[1], "BOTTOM")
	end)

	local _, afterDateLine = CreateCheckbox(panel, timeAnchor, L.OPT_DATELINE, L.OPT_DATELINE_DESC,
		function() return db().display.dateLine end,
		function(value) db().display.dateLine = value end)

	-- Whisper history
	local historySection = CreateSection(panel, afterDateLine, L.SECTION_HISTORY)
	local _, afterStore = CreateCheckbox(panel, historySection, L.OPT_HISTORY, L.OPT_HISTORY_DESC,
		function() return db().history.enabled end,
		function(value) db().history.enabled = value end)
	local bnCheck, afterBN = CreateCheckbox(panel, afterStore, L.OPT_HISTORY_BN, L.OPT_HISTORY_BN_DESC,
		function() return db().history.battleNet end,
		function(value) db().history.battleNet = value end, 30)
	local replayCheck, afterReplay = CreateCheckbox(panel, afterBN, L.OPT_HISTORY_REPLAY, L.OPT_HISTORY_REPLAY_DESC:format(ChatPlus.defaults.history.replayCount),
		function() return db().history.replay end,
		function(value) db().history.replay = value end, 30)
	table.insert(panel.refreshers, function()
		SetCheckboxEnabled(bnCheck, db().history.enabled)
		SetCheckboxEnabled(replayCheck, db().history.enabled)
	end)

	-- Retention: 0 keeps everything; shorter times drop old lines right away.
	local keepChoices = {}
	for _, days in ipairs({ 0, 30, 90, 180, 365 }) do
		keepChoices[#keepChoices + 1] = { L["OPT_KEEP_" .. days], days }
	end
	local afterKeep = CreateChoiceRow(panel, afterReplay, L.OPT_KEEP, keepChoices,
		function() return db().history.keepDays or 0 end,
		function(value)
			db().history.keepDays = value
			ChatPlus:GetModule("History"):Prune()
		end, 70)
	local keepDesc = CreateNote(panel, afterKeep)
	keepDesc:SetFontObject("GameFontDisableSmall")
	keepDesc:SetText(L.OPT_KEEP_DESC)
	table.insert(panel.refreshers, function()
		keepDesc:SetShown(db().showDescriptions ~= false)
	end)

	-- Chats that are not pinned: more of them cost memory (SavedVariables) and loading time.
	local chatChoices = {}
	for _, count in ipairs({ 10, 20, 30, 50, 100 }) do
		chatChoices[#chatChoices + 1] = { tostring(count), count }
	end
	local afterChats = CreateChoiceRow(panel, keepDesc, L.OPT_MAX_CHATS, chatChoices,
		function() return db().history.maxChats or ChatPlus.defaults.history.maxChats end,
		function(value)
			db().history.maxChats = value
			ChatPlus:GetModule("History"):PruneChats()
		end, 40)
	local chatsDesc = CreateNote(panel, afterChats)
	chatsDesc:SetFontObject("GameFontDisableSmall")
	chatsDesc:SetText(L.OPT_MAX_CHATS_DESC)
	-- The memory warning stays visible even with descriptions off: it is the reason to keep the number low.
	local chatsWarn = CreateNote(panel, chatsDesc)
	chatsWarn:SetText(L.OPT_MAX_CHATS_WARN)
	chatsWarn:SetFontObject("GameFontNormalSmall")
	table.insert(panel.refreshers, function()
		chatsDesc:SetShown(db().showDescriptions ~= false)
	end)

	local status = CreateNote(panel, chatsWarn)
	table.insert(panel.refreshers, function()
		local history = ChatPlus:GetModule("History")
		local entries = history and history.key and history:GetEntries() or {}
		if #entries == 0 then
			status:SetText(L.HISTORY_STATUS_EMPTY)
		else
			local _, partners = history:Count()
			status:SetText(L.HISTORY_STATUS:format(#entries, partners, ChatPlus.Text:FormatDay(entries[1].t), db().history.maxPerPartner))
		end
	end)
	local showButton = CreateButton(panel, L.HISTORY_SHOW_BUTTON, status)
	showButton:SetScript("OnClick", function()
		ChatPlus:GetModule("History"):ShowAll()
	end)
	local clearButton = CreateButton(panel, L.HISTORY_CLEAR_BUTTON, status)
	clearButton:ClearAllPoints()
	clearButton:SetPoint("LEFT", showButton, "RIGHT", 8, 0)
	clearButton:SetScript("OnClick", function()
		StaticPopup_Show("CHATPLUS_CLEAR_HISTORY")
	end)
	ChatPlus:On("HistoryChanged", { HistoryChanged = function() Refresh(panel) end })

	local peopleButton = CreateButton(panel, L.HISTORY_PEOPLE_BUTTON, status)
	peopleButton:ClearAllPoints()
	peopleButton:SetPoint("LEFT", clearButton, "RIGHT", 8, 0)
	peopleButton:SetScript("OnClick", function()
		ChatPlus:GetModule("History"):ShowPartners()
	end)

	-- Chat+ window
	local windowSection = CreateSection(panel, showButton, L.SECTION_WINDOW)
	local _, afterWindow = CreateCheckbox(panel, windowSection, L.OPT_WINDOW, L.OPT_WINDOW_DESC,
		function() return db().window.enabled end,
		function(value)
			db().window.enabled = value
			if value then
				ChatPlus:GetModule("Window"):ActivateSlot(db().window.slot)
			end
		end)
	local sideLabel = CreateNote(panel, afterWindow)
	sideLabel:SetText(L.OPT_FAVORITES_SIDE)
	local sideRight = CreateCheckbox(panel, sideLabel, L.OPT_FAVORITES_RIGHT, nil,
		function() return db().window.favoritesSide ~= "top" end,
		function() db().window.favoritesSide = "right" end, 30)
	local sideTop = CreateCheckbox(panel, sideLabel, L.OPT_FAVORITES_TOP, nil,
		function() return db().window.favoritesSide == "top" end,
		function() db().window.favoritesSide = "top" end, 30)
	sideTop:ClearAllPoints()
	sideTop:SetPoint("LEFT", sideRight, "RIGHT", 160, 0)
	local _, afterOwn = CreateCheckbox(panel, sideRight, L.OPT_OWN_RIGHT, L.OPT_OWN_RIGHT_DESC,
		function() return db().window.ownRight end,
		function(value)
			db().window.ownRight = value
			if db().window.enabled then
				ChatPlus:GetModule("Window"):ActivateSlot(db().window.slot)
			end
		end)
	local _, afterSound = CreateCheckbox(panel, afterOwn, L.OPT_SOUND, L.OPT_SOUND_DESC,
		function() return db().window.sound end,
		function(value) db().window.sound = value end)
	-- Sound choice as Blizzard's dropdown (WowStyle1DropdownTemplate + menu API) with a test button next to it.
	-- Clients without the template get a button that steps through the sounds.
	local soundLabel = CreateNote(panel, afterSound)
	soundLabel:SetText(L.OPT_SOUND_PICK)
	local function SoundText(name)
		return L["SOUND_" .. tostring(name)] or tostring(name)
	end
	local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
	local soundControl
	if ok and dropdown and dropdown.SetupMenu then
		dropdown:SetWidth(220)
		dropdown:SetupMenu(function(_, root)
			for _, sound in ipairs(ChatPlus.SOUNDS) do
				root:CreateRadio(SoundText(sound.name),
					-- The menu may be built before the settings are loaded (panel is created at file load).
					function() return ChatPlus.db ~= nil and db().window.soundName == sound.name end,
					function()
						db().window.soundName = sound.name
						ChatPlus:PlaySound(sound.name)
					end)
			end
		end)
		soundControl = dropdown
		-- Selected text follows the settings when the page opens.
		table.insert(panel.refreshers, function()
			if dropdown.GenerateMenu then
				dropdown:GenerateMenu()
			end
		end)
	else
		soundControl = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		soundControl:SetSize(220, 24)
		soundControl:SetScript("OnClick", function(self)
			local sounds, next = ChatPlus.SOUNDS, 1
			for index, sound in ipairs(sounds) do
				if sound.name == db().window.soundName then
					next = index % #sounds + 1
				end
			end
			db().window.soundName = sounds[next].name
			ChatPlus:PlaySound(sounds[next].name)
			self:SetText(SoundText(sounds[next].name))
		end)
		table.insert(panel.refreshers, function()
			soundControl:SetText(SoundText(db().window.soundName))
		end)
	end
	soundControl:SetPoint("TOPLEFT", soundLabel, "BOTTOMLEFT", 30, -6)
	local testButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	testButton:SetSize(100, 24)
	testButton:SetPoint("LEFT", soundControl, "RIGHT", 8, 0)
	testButton:SetText(L.OPT_SOUND_TEST)
	testButton:SetScript("OnClick", function()
		ChatPlus:PlaySound(db().window.soundName)
	end)
	table.insert(panel.refreshers, function()
		local enabled = db().window.sound and true or false
		soundControl:SetEnabled(enabled)
		testButton:SetEnabled(enabled)
	end)
	local afterSoundChoice = CreateFrame("Frame", nil, panel)
	afterSoundChoice:SetSize(1, 1)
	afterSoundChoice:SetPoint("LEFT", soundLabel, "LEFT")
	afterSoundChoice:SetPoint("BOTTOM", soundControl, "BOTTOM")

	-- Minimized window: auto minimize after a time without use, popup for new whispers.
	local autoChoices = { { L.OPT_AUTO_OFF, 0 } }
	for _, seconds in ipairs({ 30, 60, 120, 300, 600 }) do
		local label = seconds < 60 and L.OPT_SECONDS:format(seconds) or L.OPT_MINUTES:format(seconds / 60)
		autoChoices[#autoChoices + 1] = { label, seconds }
	end
	local afterAuto = CreateChoiceRow(panel, afterSoundChoice, L.OPT_AUTO_MINIMIZE, autoChoices,
		function() return db().window.autoMinimize or 0 end,
		function(value)
			db().window.autoMinimize = value
			ChatPlus:GetModule("Minimize"):Touch()
		end, 60)
	local autoDesc = CreateNote(panel, afterAuto)
	autoDesc:SetFontObject("GameFontDisableSmall")
	autoDesc:SetText(L.OPT_AUTO_MINIMIZE_DESC)
	table.insert(panel.refreshers, function()
		autoDesc:SetShown(db().showDescriptions ~= false)
	end)
	local _, afterToast = CreateCheckbox(panel, autoDesc, L.OPT_TOAST, L.OPT_TOAST_DESC,
		function() return db().window.toast ~= false end,
		function(value) db().window.toast = value end)
	local _, afterCombat = CreateCheckbox(panel, afterToast, L.OPT_COMBAT_MINIMIZE, L.OPT_COMBAT_MINIMIZE_DESC,
		function() return db().window.combatMinimize end,
		function(value) db().window.combatMinimize = value end)
	local combatRestore, afterRestore = CreateCheckbox(panel, afterCombat, L.OPT_COMBAT_RESTORE, nil,
		function() return db().window.combatRestore ~= false end,
		function(value) db().window.combatRestore = value end, 30)
	table.insert(panel.refreshers, function()
		SetCheckboxEnabled(combatRestore, db().window.combatMinimize and true or false)
	end)
	afterWindow = afterRestore

	-- Links
	local linkSection = CreateSection(panel, afterWindow, L.SECTION_LINKS)
	local _, afterURL = CreateCheckbox(panel, linkSection, L.OPT_URLS, L.OPT_URLS_DESC,
		function() return db().links.urls end,
		function(value) db().links.urls = value end)
	local _, afterHover = CreateCheckbox(panel, afterURL, L.OPT_HOVER_COPY, L.OPT_HOVER_COPY_DESC,
		function() return db().links.hoverCopy end,
		function(value) db().links.hoverCopy = value end)
	_, afterHover = CreateCheckbox(panel, afterHover, L.OPT_NAME_TOOLTIP, L.OPT_NAME_TOOLTIP_DESC,
		function() return db().links.nameTooltip end,
		function(value) db().links.nameTooltip = value end)

	-- Chat frame buttons
	local buttonSection = CreateSection(panel, afterHover, L.SECTION_BUTTONS)
	local _, afterSearch = CreateCheckbox(panel, buttonSection, L.OPT_BUTTON_SEARCH, L.OPT_BUTTON_SEARCH_DESC,
		function() return db().buttons.search end,
		function(value) db().buttons.search = value end)
	local _, afterCopy = CreateCheckbox(panel, afterSearch, L.OPT_BUTTON_COPY, L.OPT_BUTTON_COPY_DESC,
		function() return db().buttons.copy end,
		function(value) db().buttons.copy = value end)

	-- Minimap
	local minimapSection = CreateSection(panel, afterCopy, L.SECTION_MINIMAP)
	local _, afterMinimap = CreateCheckbox(panel, minimapSection, L.OPT_MINIMAP, L.OPT_MINIMAP_DESC,
		function() return not db().minimap.hide end,
		function(value)
			local broker = ChatPlus:GetModule("Broker")
			if broker then
				broker:SetMinimapButtonShown(value)
			end
		end)

	-- Developer
	local developerSection = CreateSection(panel, afterMinimap, L.SECTION_DEVELOPER)
	local _, afterDebug = CreateCheckbox(panel, developerSection, L.OPT_DEBUG, L.OPT_DEBUG_DESC,
		function() return db().debug end,
		function(value) db().debug = value end)
	panel.last = afterDebug
end

----------------------------------------------------------------------
-- Registration
----------------------------------------------------------------------

function ChatPlus:OpenOptions()
	if InCombatLockdown() then
		-- Opening the settings frame in combat can taint protected panels.
		self:Print(L.COMBAT_LOCKED)
		return
	end
	if self.settingsCategory and Settings and Settings.OpenToCategory then
		local target = self.settingsSubcategory or self.settingsCategory
		Settings.OpenToCategory(target:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory then
		-- Called twice: the legacy frame ignores the first call when it was never opened.
		InterfaceOptionsFrame_OpenToCategory(generalPanel)
		InterfaceOptionsFrame_OpenToCategory(generalPanel)
	end
end

local Options = ChatPlus:RegisterModule("Options")

function Options:OnInitialize()
	if Settings and Settings.RegisterCanvasLayoutCategory then
		local category = Settings.RegisterCanvasLayoutCategory(mainPanel, mainPanel.name)
		ChatPlus.settingsCategory = category
		if Settings.RegisterCanvasLayoutSubcategory then
			ChatPlus.settingsSubcategory = Settings.RegisterCanvasLayoutSubcategory(category, generalPanel, generalPanel.name)
		end
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(mainPanel)
		InterfaceOptions_AddCategory(generalPanel)
	end
end
