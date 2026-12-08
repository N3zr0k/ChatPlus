local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L
local Text = ChatPlus.Text
local Frames = ChatPlus.ChatFrames

-- Clickable web addresses and Ctrl+C on any link under the mouse.
local Links = ChatPlus:RegisterModule("Links")

-- Chat types in which players write text; system and combat lines are left alone.
local URL_EVENTS = {
	"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE",
	"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
	"CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
	"CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
	"CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL", "CHAT_MSG_BN_INLINE_TOAST_BROADCAST",
}

----------------------------------------------------------------------
-- URLs
----------------------------------------------------------------------

-- Message filters are Blizzard's intended way to change chat text before it is shown.
local function URLFilter(_, _, message, ...)
	if not ChatPlus.db.links.urls then
		return false
	end
	-- Secret text can neither be searched nor rebuilt; it passes unchanged.
	if ChatPlus:IsSecret(message) or type(message) ~= "string" then
		return false
	end
	local linked = Text:Linkify(message)
	if linked == message then
		return false
	end
	return false, linked, ...
end

local function GetPopupEditBox(popup)
	if popup.GetEditBox then
		return popup:GetEditBox()
	end
	return popup.editBox or popup.EditBox
end

-- The game cannot open a browser; the address is shown selected, ready for Ctrl+C.
StaticPopupDialogs["CHATPLUS_URL"] = {
	text = L.URL_POPUP,
	button1 = CLOSE or "Close",
	hasEditBox = true,
	editBoxWidth = 320,
	OnShow = function(self, data)
		local box = GetPopupEditBox(self)
		-- Older clients pass no data argument to OnShow, only the dialog's field.
		data = data or self.data
		if box then
			box:SetText(data or "")
			box:SetFocus()
			box:HighlightText()
		end
	end,
	EditBoxOnEscapePressed = function(self)
		self:GetParent():Hide()
	end,
	EditBoxOnEnterPressed = function(self)
		self:GetParent():Hide()
	end,
	-- The box shows a copy; typing must not turn it into something else.
	EditBoxOnTextChanged = function(self, userInput)
		local data = self:GetParent().data
		if userInput and data and self:GetText() ~= data then
			self:SetText(data)
			self:HighlightText()
		end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

function Links:ShowURL(url)
	StaticPopup_Show("CHATPLUS_URL", nil, nil, url)
end

----------------------------------------------------------------------
-- Ctrl+C on hovered links
----------------------------------------------------------------------

-- Copying needs a focused edit box holding the selected text. The box only takes focus while Ctrl (Cmd on Mac)
-- is held over a link, so walking and key bindings are never blocked by just moving the mouse over the chat.
local copyBox
local hovered -- { frame, text }
-- Own flag instead of a field on GameTooltip: Blizzard frames stay free of addon keys.
local hintShown = false
local modifierFrame = CreateFrame("Frame")

local function GetCopyBox()
	if copyBox then
		return copyBox
	end
	copyBox = CreateFrame("EditBox", nil, UIParent)
	copyBox:SetSize(1, 1)
	copyBox:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", -10, -10)
	copyBox:SetAlpha(0)
	copyBox:SetAutoFocus(false)
	copyBox:SetFontObject(ChatFontNormal)
	copyBox:SetScript("OnEscapePressed", copyBox.ClearFocus)
	copyBox:SetScript("OnEditFocusLost", copyBox.Hide)
	copyBox:SetScript("OnTextChanged", function(self, userInput)
		if userInput and self.copy then
			self:SetText(self.copy)
			self:HighlightText()
		end
	end)
	copyBox:Hide()
	return copyBox
end

local function ReleaseCopy()
	if copyBox and copyBox:HasFocus() then
		copyBox:ClearFocus()
	end
	if copyBox then
		copyBox:Hide()
	end
	if hintShown then
		hintShown = false
		GameTooltip:Hide()
	end
end

local function IsCopyModifier(key)
	return key == "LCTRL" or key == "RCTRL" or key == "LMETA" or key == "RMETA"
end

local function ArmCopy()
	if not hovered then
		return
	end
	-- Someone is typing (chat input, search): their own Ctrl+C belongs to that box.
	local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	local box = GetCopyBox()
	if focus and focus ~= box then
		return
	end
	box.copy = hovered.text
	box:Show()
	box:SetText(hovered.text)
	box:SetFocus()
	box:HighlightText()
	if not GameTooltip:IsShown() then
		GameTooltip:SetOwner(hovered.frame, "ANCHOR_CURSOR")
		GameTooltip:SetText(ChatPlus.title, ChatPlus.colors.primary.r, ChatPlus.colors.primary.g, ChatPlus.colors.primary.b)
		GameTooltip:AddLine(L.HOVER_COPY_HINT:format(hovered.text), 1, 1, 1, true)
		GameTooltip:Show()
		hintShown = true
	end
end

modifierFrame:SetScript("OnEvent", function(_, _, key, down)
	if not IsCopyModifier(key) then
		return
	end
	if down == 1 then
		ArmCopy()
	else
		ReleaseCopy()
	end
end)

-- What a link copies: the address, the full player name, otherwise the text the link shows.
function Links:CopyTextFor(link, fullLink)
	link, fullLink = ChatPlus:SafeString(link), ChatPlus:SafeString(fullLink)
	if not link then
		return nil
	end
	local url = Text:GetURL(link)
	if url then
		return url
	end
	local player = link:match("^player:([^:]+)")
	if player then
		return player
	end
	if link:find("^BNplayer:") or link:find("^addon:") then
		return nil
	end
	return fullLink and Text:LinkDisplay(fullLink)
end

local function OnHyperlinkEnter(frame, link, fullLink)
	if not ChatPlus.db.links.hoverCopy then
		return
	end
	local text = Links:CopyTextFor(link, fullLink)
	if not text or text == "" then
		return
	end
	hovered = { frame = frame, text = text }
	modifierFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
	-- Ctrl already held when the mouse arrives counts as well.
	if IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown()) then
		ArmCopy()
	end
end

local function OnHyperlinkLeave()
	hovered = nil
	modifierFrame:UnregisterEvent("MODIFIER_STATE_CHANGED")
	ReleaseCopy()
end

----------------------------------------------------------------------
-- Clicks on our own links
----------------------------------------------------------------------

-- Blizzard's handler runs first and ignores "addon:" links; the hook only adds what ours do.
local function OnHyperlinkClick(_, link)
	link = ChatPlus:SafeString(link)
	if not link then
		return
	end
	local url = Text:GetURL(link)
	if url then
		Links:ShowURL(url)
		return
	end
	local history = ChatPlus:GetModule("History")
	if history then
		history:HandleLink(link)
	end
end

local function HookFrame(frame)
	frame:HookScript("OnHyperlinkEnter", OnHyperlinkEnter)
	frame:HookScript("OnHyperlinkLeave", OnHyperlinkLeave)
	frame:HookScript("OnHyperlinkClick", OnHyperlinkClick)
end

function Links:OnInitialize()
	for _, event in ipairs(URL_EVENTS) do
		Frames:AddMessageEventFilter(event, URLFilter)
	end
end

function Links:OnEnable()
	Frames:OnFrame(HookFrame)
	Frames:WatchNewFrames()
end
