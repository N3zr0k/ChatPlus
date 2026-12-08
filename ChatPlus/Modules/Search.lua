local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L
local Text = ChatPlus.Text
local Frames = ChatPlus.ChatFrames

-- Search bar inside the chat frame: finds lines in that frame and scrolls them to the bottom edge.
local Search = ChatPlus:RegisterModule("Search")

local bar
local state = { frame = nil, matches = {}, position = 0 }

----------------------------------------------------------------------
-- Searching
----------------------------------------------------------------------

-- Matches as scroll offsets (0 = newest line at the bottom), newest first.
local function FindMatches(frame, query)
	local matches = {}
	for step, message in Frames:Messages(frame) do
		if message and Text:Contains(Text:Strip(message), query) then
			matches[#matches + 1] = step - 1
		end
	end
	return matches
end

local function ShowPosition()
	local total = #state.matches
	if bar.edit:GetText() == "" then
		bar.count:SetText("")
	elseif total == 0 then
		bar.count:SetText("|cffff6060" .. L.SEARCH_NONE .. "|r")
	else
		bar.count:SetText(L.SEARCH_COUNT:format(state.position, total))
	end
end

local function JumpTo(position)
	local total = #state.matches
	if total == 0 then
		ShowPosition()
		return
	end
	-- Wraps around at both ends, like the search in a browser.
	if position > total then
		position = 1
	elseif position < 1 then
		position = total
	end
	state.position = position
	local frame = state.frame
	if frame.SetScrollOffset then
		frame:SetScrollOffset(state.matches[position])
	end
	ShowPosition()
end

function Search:Run(query)
	state.matches = {}
	state.position = 0
	if query and query ~= "" and state.frame then
		state.matches = FindMatches(state.frame, query)
	end
	JumpTo(1)
	if #state.matches == 0 and state.frame and state.frame.ScrollToBottom then
		state.frame:ScrollToBottom()
	end
end

----------------------------------------------------------------------
-- Bar
----------------------------------------------------------------------

local function ArrowButton(parent, direction)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(20, 20)
	local base = "Interface\\Buttons\\UI-ScrollBar-Scroll" .. direction .. "Button-"
	button:SetNormalTexture(base .. "Up")
	button:SetPushedTexture(base .. "Down")
	button:SetDisabledTexture(base .. "Disabled")
	button:SetHighlightTexture(base .. "Highlight", "ADD")
	return button
end

local function CreateBar()
	bar = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	bar:SetHeight(28)
	bar:SetFrameStrata("DIALOG")
	if bar.SetBackdrop then
		bar:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		bar:SetBackdropColor(0, 0, 0, 0.85)
	end
	bar:Hide()

	local close = CreateFrame("Button", nil, bar, "UIPanelCloseButton")
	close:SetSize(24, 24)
	close:SetPoint("RIGHT", -2, 0)
	close:SetScript("OnClick", function()
		Search:Close()
	end)

	local up = ArrowButton(bar, "Up")
	up:SetPoint("RIGHT", close, "LEFT", -2, 0)
	up:SetScript("OnClick", function()
		JumpTo(state.position + 1)
	end)
	local down = ArrowButton(bar, "Down")
	down:SetPoint("RIGHT", up, "LEFT", -2, 0)
	down:SetScript("OnClick", function()
		JumpTo(state.position - 1)
	end)

	local count = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	count:SetPoint("RIGHT", down, "LEFT", -6, 0)
	count:SetJustifyH("RIGHT")
	bar.count = count

	local edit = CreateFrame("EditBox", nil, bar, "InputBoxTemplate")
	edit:SetHeight(20)
	edit:SetPoint("LEFT", 12, 0)
	edit:SetPoint("RIGHT", count, "LEFT", -8, 0)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(80)
	bar.edit = edit

	local hint = edit:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	hint:SetPoint("LEFT", 2, 0)
	hint:SetText(L.SEARCH_PLACEHOLDER)
	bar.hint = hint

	edit:SetScript("OnTextChanged", function(self)
		local text = self:GetText()
		hint:SetShown(text == "")
		Search:Run(text)
	end)
	-- Enter goes further back in time, Shift+Enter forward again.
	edit:SetScript("OnEnterPressed", function()
		JumpTo(state.position + (IsShiftKeyDown() and -1 or 1))
	end)
	edit:SetScript("OnEscapePressed", function()
		Search:Close()
	end)
end

function Search:Open(frame)
	if not bar then
		CreateBar()
	end
	state.frame = frame
	bar:ClearAllPoints()
	-- Inside the frame's top edge: above it sit the tabs of the Chat+ window.
	bar:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, 4)
	bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 4, 4)
	bar:Show()
	bar.edit:SetFocus()
	Search:Run(bar.edit:GetText())
	bar.edit:HighlightText()
end

function Search:Close()
	if not bar then
		return
	end
	bar.edit:ClearFocus()
	bar:Hide()
	if state.frame and state.frame.ScrollToBottom then
		state.frame:ScrollToBottom()
	end
	state.frame = nil
end

function Search:Toggle(frame)
	if bar and bar:IsShown() and state.frame == frame then
		self:Close()
	else
		self:Open(frame)
	end
end

function Search:OnEnable()
	Frames:WatchNewFrames()
end
