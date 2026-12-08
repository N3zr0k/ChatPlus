local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L

-- Minimized Chat+ window: instead of Blizzard's small minimized tab bar an icon in action button style shows up
-- (idea from BugLab, own code). While whispers are unread it pulses and a round badge shows the count; right-click
-- answers the last whisper. New whispers show in a small popup next to it that fades in and out. Optional: the
-- window minimizes itself after a while without use. Blizzard's minimize and maximize stay in charge; this
-- module only post-hooks them, so the chat code is never replaced.
local Minimize = ChatPlus:RegisterModule("Minimize")

local BUTTON_SIZE = 36
local BADGE_HEIGHT = 16
-- Blizzard's round portrait mask turns plain color into circles; badge = two circles + a bar between them.
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local TOAST_WIDTH = 260
-- Seconds a popup stays; after the mouse leaves it a shorter time.
local TOAST_HOLD, TOAST_LINGER, TOAST_FADE = 6, 1.5, 0.4

local function Settings()
	return ChatPlus.db.window
end

local function History()
	return ChatPlus:GetModule("History")
end

local function ChatWindow()
	return ChatPlus.windowFrame
end

----------------------------------------------------------------------
-- Badge
----------------------------------------------------------------------

local function Circle(parent, color)
	local texture = parent:CreateTexture(nil, "ARTWORK")
	texture:SetColorTexture(color.r, color.g, color.b, 1)
	texture:SetSize(BADGE_HEIGHT, BADGE_HEIGHT)
	local mask = parent.CreateMaskTexture and texture.AddMaskTexture and parent:CreateMaskTexture()
	if mask then
		mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(texture)
		texture:AddMaskTexture(mask)
	end
	return texture
end

local function CreateBadge(button)
	local color = ChatPlus.colors.alert
	local badge = CreateFrame("Frame", nil, button)
	badge:SetHeight(BADGE_HEIGHT)
	badge:SetPoint("CENTER", button, "TOPRIGHT", -4, -4)
	badge:SetFrameLevel(button:GetFrameLevel() + 5)
	local left = Circle(badge, color)
	left:SetPoint("LEFT")
	local right = Circle(badge, color)
	right:SetPoint("RIGHT")
	local bar = badge:CreateTexture(nil, "ARTWORK")
	bar:SetColorTexture(color.r, color.g, color.b, 1)
	bar:SetPoint("TOPLEFT", left, "TOP")
	bar:SetPoint("BOTTOMRIGHT", right, "BOTTOM")
	badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	badge.text:SetPoint("CENTER", 0, 0)
	badge:Hide()
	return badge
end

local function SetBadge(badge, count)
	if count <= 0 then
		badge:Hide()
		return
	end
	badge.text:SetText(count > 999 and "999+" or tostring(count))
	-- Own font string, no secret value; a single digit keeps the badge a circle.
	local width = badge.text:GetStringWidth() or 0
	badge:SetWidth(math.max(BADGE_HEIGHT, width + 10))
	badge:Show()
end

----------------------------------------------------------------------
-- Button
----------------------------------------------------------------------

-- Classic action button look from Blizzard's own textures (slot frame, pressed, hover, red flash). The real
-- ActionButtonTemplate brings action bar scripts and mixins, which a plain clickable icon does not need.
local function AddPulse(button)
	local flash = button:CreateTexture(nil, "OVERLAY")
	flash:SetTexture("Interface\\Buttons\\UI-QuickslotRed")
	flash:SetAllPoints(button.icon)
	flash:SetBlendMode("ADD")
	flash:Hide()
	button.flash = flash

	local group = button:CreateAnimationGroup()
	group:SetLooping("BOUNCE")
	local grow = group:CreateAnimation("Scale")
	if grow.SetScaleTo then
		grow:SetScaleFrom(1, 1)
		grow:SetScaleTo(1.12, 1.12)
	else
		grow:SetScale(1.12, 1.12)
	end
	grow:SetOrigin("CENTER", 0, 0)
	grow:SetDuration(0.6)
	grow:SetSmoothing("IN_OUT")
	button.pulse = group

	-- Same fade as the red tabs in the window.
	local fade = flash:CreateAnimationGroup()
	fade:SetLooping("BOUNCE")
	local alpha = fade:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0.15)
	alpha:SetToAlpha(1)
	alpha:SetDuration(0.6)
	flash.FlashAnim = fade
end

local function SavePosition(button)
	local point, _, relativePoint, x, y = button:GetPoint(1)
	if point then
		Settings().miniPoint = { point, relativePoint, x, y }
	end
end

local function PlaceButton(button)
	button:ClearAllPoints()
	local saved = Settings().miniPoint
	local frame = ChatWindow()
	if type(saved) == "table" and saved[1] then
		button:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
	elseif frame then
		-- Where Blizzard puts its minimized bar: the window's upper left corner.
		button:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	else
		button:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	end
end

function Minimize:ShowTooltip(button)
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:AddLine(ChatPlus:Colorize(ChatPlus.title, "primary"))
	local count = History() and History().key and History():UnreadTotal() or 0
	local accent = ChatPlus.colors.accent
	GameTooltip:AddDoubleLine(L.MINI_UNREAD, tostring(count), 1, 1, 1, accent.r, accent.g, accent.b)
	local action, key = ChatPlus.colors.primary, ChatPlus.colors.neutralLight
	GameTooltip:AddDoubleLine(L.MINI_HINT_OPEN, L.MINI_CLICK_LEFT, action.r, action.g, action.b, key.r, key.g, key.b)
	GameTooltip:AddDoubleLine(L.MINI_HINT_REPLY, L.MINI_CLICK_RIGHT, action.r, action.g, action.b, key.r, key.g, key.b)
	GameTooltip:AddDoubleLine(L.MINI_HINT_OPTIONS, L.MINI_CLICK_SHIFT_RIGHT, action.r, action.g, action.b, key.r, key.g, key.b)
	GameTooltip:AddDoubleLine(L.MINI_HINT_MOVE, L.MINI_CLICK_DRAG, action.r, action.g, action.b, key.r, key.g, key.b)
	GameTooltip:Show()
end

function Minimize:GetButton()
	if self.button then
		return self.button
	end
	local button = CreateFrame("Button", "ChatPlusMinimizedButton", UIParent)
	button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	button:SetFrameStrata("MEDIUM")
	button:SetClampedToScreen(true)
	button:SetMovable(true)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled")
	background:SetPoint("CENTER")
	background:SetSize(BUTTON_SIZE * 64 / 36, BUTTON_SIZE * 64 / 36)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ChatPlus.icon)
	icon:SetPoint("TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", -2, 2)
	button.icon = icon

	-- Blizzard's action button frame is 64 px art for a 36 px button.
	button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
	local normal = button:GetNormalTexture()
	if normal then
		normal:ClearAllPoints()
		normal:SetPoint("CENTER", 0, -1)
		normal:SetSize(BUTTON_SIZE * 66 / 36, BUTTON_SIZE * 66 / 36)
	end
	button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	for _, texture in ipairs({ button:GetPushedTexture(), button:GetHighlightTexture() }) do
		texture:SetAllPoints(icon)
	end

	AddPulse(button)
	button.badge = CreateBadge(button)

	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" and IsShiftKeyDown() then
			ChatPlus:OpenOptions()
		elseif mouse == "RightButton" then
			self:Reply(self:LastIncoming())
		else
			self:Restore()
		end
	end)
	button:SetScript("OnDragStart", function(b)
		b:StartMoving()
	end)
	button:SetScript("OnDragStop", function(b)
		b:StopMovingOrSizing()
		SavePosition(b)
	end)
	button:SetScript("OnEnter", function(b)
		self:ShowTooltip(b)
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	button:Hide()

	self.button = button
	PlaceButton(button)
	return button
end

function Minimize:UpdateButton()
	local button = self.button
	if not (button and button:IsShown()) then
		return
	end
	local count = History() and History().key and History():UnreadTotal() or 0
	SetBadge(button.badge, count)
	local alerting = count > 0
	button.flash:SetShown(alerting)
	-- Not restarted on every new whisper so the pulse stays even.
	if alerting then
		if not button.pulse:IsPlaying() then
			button.pulse:Play()
			button.flash.FlashAnim:Play()
		end
	else
		button.pulse:Stop()
		button.flash.FlashAnim:Stop()
	end
end

----------------------------------------------------------------------
-- Minimize / restore (Blizzard's functions, post-hooked)
----------------------------------------------------------------------

function Minimize:OnMinimized(frame)
	if frame ~= ChatWindow() or not Settings().enabled then
		return
	end
	-- Blizzard's bar would sit next to the icon; it comes back when Blizzard maximizes and hides it itself.
	if frame.minFrame then
		frame.minFrame:Hide()
	end
	self:CancelTimer()
	Settings().minimized = true
	local button = self:GetButton()
	PlaceButton(button)
	button:Show()
	self:UpdateButton()
end

function Minimize:OnRestored(frame)
	if frame ~= ChatWindow() then
		return
	end
	Settings().minimized = nil
	self.combatMinimized = nil
	if not self.button then
		return
	end
	self.button:Hide()
	self.button.pulse:Stop()
	self.button.flash.FlashAnim:Stop()
	self:HideToast()
end

function Minimize:Restore()
	local frame = ChatWindow()
	if frame and frame.minimized and FCF_MaximizeFrame then
		pcall(FCF_MaximizeFrame, frame)
	elseif self.button then
		self.button:Hide()
	end
end

-- `force`: also for a window that is not on screen yet (state restored after login).
function Minimize:MinimizeNow(force)
	local frame = ChatWindow()
	if not (frame and (force or frame:IsShown()) and not frame.minimized and FCF_MinimizeFrame) then
		return
	end
	-- Same side as Blizzard's minimize button.
	local side = string.upper(frame.buttonSide or "left")
	local ok, err = pcall(FCF_MinimizeFrame, frame, side)
	if not ok then
		ChatPlus:Debug("minimize: %s", tostring(err))
	end
end

----------------------------------------------------------------------
-- Reply
----------------------------------------------------------------------

-- Last person who wrote: remembered this session, otherwise the newest conversation in the history.
function Minimize:LastIncoming()
	if self.lastIncoming then
		return self.lastIncoming
	end
	local history = History()
	local partners = history and history.key and history:GetPartners() or {}
	return partners[1]
end

-- Opens the chat input with a whisper to that person; the window stays minimized.
function Minimize:Reply(key)
	if not key or key:find("?", 1, true) then
		return
	end
	ChatPlus.Friends:Whisper(key, DEFAULT_CHAT_FRAME)
end

-- Restores the window on that person's tab.
function Minimize:OpenChat(key)
	self:Restore()
	local window = ChatPlus:GetModule("Window")
	if window and key then
		window:Open(key)
	end
end

----------------------------------------------------------------------
-- Popup for new whispers while minimized
----------------------------------------------------------------------

local function ToastAnchor(toast, button)
	toast:ClearAllPoints()
	-- Opens towards the middle of the screen so it never runs off the edge.
	local x = button:GetCenter() or 0
	local y = select(2, button:GetCenter()) or 0
	local width, height = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
	local vertical = y > height / 2 and "TOP" or "BOTTOM"
	if x > width / 2 then
		toast:SetPoint(vertical .. "RIGHT", button, vertical .. "LEFT", -6, 0)
	else
		toast:SetPoint(vertical .. "LEFT", button, vertical .. "RIGHT", 6, 0)
	end
end

function Minimize:GetToast()
	if self.toast then
		return self.toast
	end
	local toast = CreateFrame("Button", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	toast:SetFrameStrata("DIALOG")
	toast:SetWidth(TOAST_WIDTH)
	toast:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	if toast.SetBackdrop then
		toast:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		toast:SetBackdropColor(0, 0, 0, 0.9)
	end

	toast.name = toast:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	toast.name:SetPoint("TOPLEFT", 10, -9)
	toast.name:SetJustifyH("LEFT")
	toast.time = toast:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	toast.time:SetPoint("TOPRIGHT", -10, -10)
	toast.name:SetPoint("RIGHT", toast.time, "LEFT", -6, 0)
	toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	toast.text:SetPoint("TOPLEFT", toast.name, "BOTTOMLEFT", 0, -4)
	toast.text:SetWidth(TOAST_WIDTH - 20)
	toast.text:SetJustifyH("LEFT")
	toast.text:SetWordWrap(true)
	if toast.text.SetMaxLines then
		toast.text:SetMaxLines(4)
	end
	toast.hint = toast:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	toast.hint:SetPoint("TOPLEFT", toast.text, "BOTTOMLEFT", 0, -5)
	toast.hint:SetText(L.TOAST_HINT)

	local fadeIn = toast:CreateAnimationGroup()
	local inAlpha = fadeIn:CreateAnimation("Alpha")
	inAlpha:SetFromAlpha(0)
	inAlpha:SetToAlpha(1)
	inAlpha:SetDuration(TOAST_FADE)
	fadeIn:SetScript("OnFinished", function() toast:SetAlpha(1) end)
	toast.fadeIn = fadeIn
	local fadeOut = toast:CreateAnimationGroup()
	local outAlpha = fadeOut:CreateAnimation("Alpha")
	outAlpha:SetFromAlpha(1)
	outAlpha:SetToAlpha(0)
	outAlpha:SetDuration(TOAST_FADE * 2)
	fadeOut:SetScript("OnFinished", function() toast:Hide() end)
	toast.fadeOut = fadeOut

	toast:SetScript("OnEnter", function()
		-- Stays while the mouse is on it.
		self:CancelToastTimer()
		toast.fadeOut:Stop()
		toast:SetAlpha(1)
	end)
	toast:SetScript("OnLeave", function()
		self:HoldToast(TOAST_LINGER)
	end)
	toast:SetScript("OnClick", function(_, mouse)
		local key = toast.key
		self:HideToast()
		if mouse == "RightButton" then
			self:Reply(key)
		else
			self:OpenChat(key)
		end
	end)
	toast:Hide()
	self.toast = toast
	return toast
end

function Minimize:CancelToastTimer()
	if self.toastTimer then
		self.toastTimer:Cancel()
		self.toastTimer = nil
	end
end

function Minimize:HoldToast(seconds)
	self:CancelToastTimer()
	if not (C_Timer and C_Timer.NewTimer) then
		return
	end
	self.toastTimer = C_Timer.NewTimer(seconds, function()
		self.toastTimer = nil
		local toast = self.toast
		if toast and toast:IsShown() and not toast:IsMouseOver() then
			toast.fadeOut:Play()
		end
	end)
end

function Minimize:HideToast()
	self:CancelToastTimer()
	if self.toast then
		self.toast.fadeIn:Stop()
		self.toast.fadeOut:Stop()
		self.toast:Hide()
	end
end

function Minimize:ShowToast(key, record)
	local button = self.button
	if not (button and button:IsShown()) or Settings().toast == false then
		return
	end
	local history = History()
	local toast = self:GetToast()
	local name = history and history:DisplayName(key) or key
	local color = ChatPlus.Friends:ClassColor(record.c)
	if record.bn or not color then
		color = ChatTypeInfo and ChatTypeInfo[record.bn and "BN_WHISPER" or "WHISPER"] or { r = 1, g = 0.5, b = 1 }
	end
	toast.key = key
	toast.name:SetText(name)
	toast.name:SetTextColor(color.r, color.g, color.b)
	toast.time:SetText(record.t and date("%H:%M", record.t) or "")
	toast.text:SetText(record.m or "")
	local function height(fontString)
		return fontString:GetStringHeight() or 12
	end
	toast:SetHeight(9 + height(toast.name) + 4 + height(toast.text) + 5 + height(toast.hint) + 9)
	ToastAnchor(toast, button)
	local wasShown = toast:IsShown() and not toast.fadeOut:IsPlaying()
	toast.fadeOut:Stop()
	toast:Show()
	if not wasShown then
		toast:SetAlpha(0)
		toast.fadeIn:Play()
	end
	if not toast:IsMouseOver() then
		self:HoldToast(TOAST_HOLD)
	end
end

----------------------------------------------------------------------
-- Auto minimize: a one-shot timer, restarted by use of the window; no OnUpdate.
----------------------------------------------------------------------

-- Mouse over the window or one of its children (own tabs, buttons) counts as use.
local function MouseOnWindow(frame)
	if frame:IsMouseOver() then
		return true
	end
	local foci
	if GetMouseFoci then
		foci = GetMouseFoci()
	elseif GetMouseFocus then
		foci = { GetMouseFocus() }
	end
	for _, focus in ipairs(foci or {}) do
		local current, depth = focus, 0
		while current and depth < 10 do
			if current == frame then
				return true
			end
			current = current.GetParent and current:GetParent() or nil
			depth = depth + 1
		end
	end
	return false
end

local function Typing()
	local util = ChatFrameUtil
	local get = (util and util.GetActiveWindow) or ChatEdit_GetActiveWindow
	local editBox = get and get()
	return editBox ~= nil and editBox:HasFocus()
end

function Minimize:CancelTimer()
	if self.timer then
		self.timer:Cancel()
		self.timer = nil
	end
end

function Minimize:Touch()
	self:CancelTimer()
	local delay = Settings().autoMinimize or 0
	local frame = ChatWindow()
	if delay <= 0 or not Settings().enabled or not (frame and frame:IsShown()) or frame.minimized then
		return
	end
	if not (C_Timer and C_Timer.NewTimer) then
		return
	end
	self.timer = C_Timer.NewTimer(delay, function()
		self.timer = nil
		if MouseOnWindow(frame) or Typing() then
			self:Touch()
		else
			self:MinimizeNow()
		end
	end)
end

function Minimize:HookWindow(frame)
	if not frame or self.hooked == frame then
		return
	end
	self.hooked = frame
	frame:HookScript("OnShow", function() self:Touch() end)
	frame:HookScript("OnHide", function() self:CancelTimer() end)
	-- Leaving the window starts the full delay again.
	frame:HookScript("OnLeave", function() self:Touch() end)
	frame:HookScript("OnMouseWheel", function() self:Touch() end)
	self:Touch()
end

----------------------------------------------------------------------
-- Window place and state across reloads and characters
--
-- Blizzard keeps chat window positions per character, and Chat+ takes a found docked window out to a fixed place.
-- Chat+ keeps its own copy account-wide: written whenever Blizzard saves the window (drag, resize, own tab drag),
-- put back after login. The minimized state is not saved by Blizzard at all.
----------------------------------------------------------------------

function Minimize:SaveFramePlace(frame)
	-- Not before the saved place is back: detaching at login saves Blizzard's fixed start place.
	if frame ~= ChatWindow() or self.restoring or not self.placeReady then
		return
	end
	local left, bottom = frame:GetLeft(), frame:GetBottom()
	local width, height = frame:GetWidth(), frame:GetHeight()
	if not (left and bottom and width and height) or width <= 0 or height <= 0 then
		return
	end
	Settings().framePlace = { left, bottom, width, height }
end

function Minimize:RestoreFramePlace(frame)
	local place = Settings().framePlace
	if type(place) ~= "table" or not place[4] or frame.isDocked then
		return
	end
	self.restoring = true
	local ok, err = pcall(function()
		frame:ClearAllPoints()
		frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", place[1], place[2])
		frame:SetSize(place[3], place[4])
	end)
	-- Blizzard's own copy follows, so its next layout pass keeps the place.
	if ok and FCF_SavePositionAndDimensions then
		pcall(FCF_SavePositionAndDimensions, frame)
	end
	self.restoring = false
	if not ok then
		ChatPlus:Debug("place: %s", tostring(err))
	end
end

-- After login: place first, then minimize again if it was minimized before the reload or logout.
function Minimize:RestoreState()
	local frame = ChatWindow()
	if not (frame and Settings().enabled) then
		return
	end
	self:HookWindow(frame)
	self:RestoreFramePlace(frame)
	self.placeReady = true
	if Settings().minimized then
		self:MinimizeNow(true)
	end
end

----------------------------------------------------------------------
-- Messages and lifecycle
----------------------------------------------------------------------

function Minimize:UnreadChanged()
	self:UpdateButton()
end

-- Only own whispers count as use; incoming ones show up on the badge and, while minimized, in the popup.
function Minimize:WhisperStored(_, key, record)
	if not record then
		return
	end
	if record.o then
		self:Touch()
		return
	end
	if key and not key:find("?", 1, true) then
		self.lastIncoming = key
	end
	local frame = ChatWindow()
	if frame and frame.minimized then
		self:ShowToast(key, record)
	end
end

function Minimize:SettingsChanged()
	if not Settings().enabled then
		self:CancelTimer()
		if self.button then
			self.button:Hide()
		end
		return
	end
	self:Touch()
end

function Minimize:OnInitialize()
	ChatPlus:On("UnreadChanged", self)
	ChatPlus:On("WhisperStored", self)
	ChatPlus:On("SettingsChanged", self)
	if hooksecurefunc then
		if FCF_MinimizeFrame then
			hooksecurefunc("FCF_MinimizeFrame", function(frame) self:OnMinimized(frame) end)
		end
		if FCF_MaximizeFrame then
			hooksecurefunc("FCF_MaximizeFrame", function(frame) self:OnRestored(frame) end)
		end
		if FCF_Close then
			hooksecurefunc("FCF_Close", function(frame) self:OnRestored(frame) end)
		end
		if FCF_SavePositionAndDimensions then
			hooksecurefunc("FCF_SavePositionAndDimensions", function(frame) self:SaveFramePlace(frame) end)
		end
	end
	ChatPlus:RegisterModuleEvent(self, "PLAYER_ENTERING_WORLD")
	ChatPlus:RegisterModuleEvent(self, "PLAYER_REGEN_DISABLED")
	ChatPlus:RegisterModuleEvent(self, "PLAYER_REGEN_ENABLED")
end

-- Combat: chat frames are not protected, so minimizing and restoring work in combat as well.
function Minimize:PLAYER_REGEN_DISABLED()
	local frame = ChatWindow()
	if not (Settings().combatMinimize and Settings().enabled and frame and frame:IsShown()) or frame.minimized then
		return
	end
	self:MinimizeNow()
	self.combatMinimized = frame.minimized and true or nil
end

-- Only a window Chat+ minimized for the fight comes back; one minimized by hand stays down.
function Minimize:PLAYER_REGEN_ENABLED()
	if not self.combatMinimized then
		return
	end
	self.combatMinimized = nil
	local frame = ChatWindow()
	if Settings().combatRestore ~= false and frame and frame.minimized then
		self:Restore()
	end
end

function Minimize:PLAYER_ENTERING_WORLD(_, isInitialLogin, isReloadingUi)
	if self.started or not (isInitialLogin or isReloadingUi) then
		return
	end
	self.started = true
	-- Window looks for its frame two seconds after login (and detaches it if docked); right after that.
	C_Timer.After(2.5, function()
		self:RestoreState()
	end)
end
