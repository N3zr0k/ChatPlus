local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L
local Text = ChatPlus.Text
local Frames = ChatPlus.ChatFrames

-- Copy view: the chat frame's lines as plain text, laid over that same frame. Chat lines themselves cannot be
-- selected in WoW and addons have no clipboard access, so selection and Ctrl+C happen in an edit box.
local Copy = ChatPlus:RegisterModule("Copy")

local view

-- Oldest line first, like the chat reads. Secret lines are left out; they cannot be read.
function Copy:GetFrameText(frame)
	local lines = {}
	for _, message in Frames:Messages(frame) do
		if message then
			table.insert(lines, 1, Text:Strip(message))
		end
	end
	return table.concat(lines, "\n")
end

local function CreateView()
	view = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	view:SetFrameStrata("DIALOG")
	view:EnableMouse(true)
	if view.SetBackdrop then
		view:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		view:SetBackdropColor(0, 0, 0, 0.92)
	end
	view:Hide()

	local close = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
	close:SetSize(90, 22)
	close:SetPoint("BOTTOMRIGHT", -8, 6)
	close:SetText(CLOSE or "Close")
	close:SetScript("OnClick", function()
		Copy:Close()
	end)

	local selectAll = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
	selectAll:SetSize(120, 22)
	selectAll:SetPoint("RIGHT", close, "LEFT", -6, 0)
	selectAll:SetText(L.COPY_SELECT_ALL)
	selectAll:SetScript("OnClick", function()
		view.edit:SetFocus()
		view.edit:HighlightText()
	end)

	local hint = view:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	hint:SetPoint("BOTTOMLEFT", 10, 11)
	hint:SetPoint("RIGHT", selectAll, "LEFT", -6, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText(L.COPY_HINT)

	local scroll = CreateFrame("ScrollFrame", nil, view, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -8)
	scroll:SetPoint("BOTTOMRIGHT", -28, 34)

	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetMaxLetters(0)
	edit:SetAutoFocus(false)
	edit:SetFontObject(ChatFontNormal)
	edit:SetWidth(300)
	edit:SetScript("OnEscapePressed", function()
		Copy:Close()
	end)
	-- Read-only: whatever is typed, the box returns to the chat text.
	edit:SetScript("OnTextChanged", function(self, userInput)
		if userInput and self.shown then
			self:SetText(self.shown)
		end
	end)
	scroll:SetScrollChild(edit)
	scroll:SetScript("OnSizeChanged", function(_, width)
		if width and width > 1 then
			edit:SetWidth(width)
		end
	end)
	view.scroll = scroll
	view.edit = edit
end

function Copy:Open(frame)
	if not view then
		CreateView()
	end
	view:ClearAllPoints()
	view:SetPoint("TOPLEFT", frame, "TOPLEFT", -4, 4)
	view:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 4, -4)
	local text = self:GetFrameText(frame)
	view.edit.shown = text
	view.edit:SetText(text)
	view:Show()
	view.edit:SetFocus()
	view.edit:HighlightText()
	-- Newest lines are at the end; start there like the chat does.
	C_Timer.After(0, function()
		view.scroll:SetVerticalScroll(view.scroll:GetVerticalScrollRange())
	end)
end

function Copy:Close()
	if view then
		view.edit:ClearFocus()
		view:Hide()
	end
end

function Copy:Toggle(frame)
	if view and view:IsShown() then
		self:Close()
	else
		self:Open(frame)
	end
end
