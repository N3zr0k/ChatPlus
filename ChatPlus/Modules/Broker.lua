local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L

-- Titan Panel, minimap button and addon compartment share one LibDataBroker object.
local Broker = ChatPlus:RegisterModule("Broker")

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)

-- Size inside the round minimap border (Sven: 15 px; the logo fills its square more than Blizzard icons do).
local MINIMAP_ICON_SIZE = 15

local function HandleClick(button)
	ChatPlus:Debug("click: button = %s", tostring(button))
	if button == "RightButton" then
		local history = ChatPlus:GetModule("History")
		if history then
			history:ShowAll()
		end
	else
		ChatPlus:OpenOptions()
	end
end

----------------------------------------------------------------------
-- Tooltip
----------------------------------------------------------------------

-- Logo sits outside the tooltip on its left edge. One shared frame, re-parented to whichever tooltip shows it.
local LOGO_SIZE = 56
local logoFrame

local function AttachLogo(tooltip)
	if not logoFrame then
		logoFrame = CreateFrame("Frame")
		logoFrame:SetSize(LOGO_SIZE, LOGO_SIZE)
		local texture = logoFrame:CreateTexture(nil, "ARTWORK")
		texture:SetAllPoints()
		texture:SetTexture(ChatPlus.logo)
	end
	-- Shared tooltips (GameTooltip) are reused by other addons; detach on hide so the logo never leaks into them.
	if not tooltip.chatPlusLogoHooked then
		tooltip:HookScript("OnHide", function()
			if logoFrame:GetParent() == tooltip then
				logoFrame:Hide()
				logoFrame:SetParent(nil)
			end
		end)
		tooltip.chatPlusLogoHooked = true
	end
	logoFrame:SetParent(tooltip)
	logoFrame:SetFrameStrata(tooltip:GetFrameStrata())
	logoFrame:ClearAllPoints()
	logoFrame:SetPoint("TOPRIGHT", tooltip, "TOPLEFT", -6, 0)
	logoFrame:Show()
end

-- { action, click } locale keys, in the order shown.
local HINTS = {
	{ "HINT_OPTIONS", "CLICK_LEFT" },
	{ "HINT_HISTORY", "CLICK_RIGHT" },
}

local function FillTooltip(tooltip)
	AttachLogo(tooltip)
	tooltip:AddLine(ChatPlus:Colorize(ChatPlus.title, "primary"))
	local muted = ChatPlus.colors.neutralDark
	tooltip:AddLine(ChatPlus.version, muted.r, muted.g, muted.b)

	local history = ChatPlus:GetModule("History")
	if history and history.key then
		tooltip:AddLine(" ")
		local label, value = ChatPlus.colors.primary, ChatPlus.colors.accent
		tooltip:AddDoubleLine(L.BROKER_UNREAD, tostring(history:UnreadTotal()), label.r, label.g, label.b, value.r, value.g, value.b)
		tooltip:AddDoubleLine(L.BROKER_STORED, tostring((history:Count())), label.r, label.g, label.b, value.r, value.g, value.b)
	end

	tooltip:AddLine(" ")
	-- Two colors: the click bright, what it does in the normal color.
	local action, key = ChatPlus.colors.primary, ChatPlus.colors.neutralLight
	for _, hint in ipairs(HINTS) do
		tooltip:AddDoubleLine(L[hint[1]], L[hint[2]], action.r, action.g, action.b, key.r, key.g, key.b)
	end
end

----------------------------------------------------------------------
-- Minimap
----------------------------------------------------------------------

function Broker:SetMinimapButtonShown(shown)
	ChatPlus.db.minimap.hide = not shown
	if not LDBIcon then
		return
	end
	if shown then
		LDBIcon:Show(ChatPlus.name)
	else
		LDBIcon:Hide(ChatPlus.name)
	end
end

function Broker:ToggleMinimapButton()
	self:SetMinimapButtonShown(ChatPlus.db.minimap.hide)
end

function Broker:OnEnable()
	if not LDB then
		return
	end
	-- "data source" so Titan Panel and other displays show the unread count as text.
	self.dataObject = LDB:NewDataObject(ChatPlus.name, {
		type = "data source",
		label = ChatPlus.title,
		text = "0",
		icon = ChatPlus.icon,
		OnClick = function(_, button)
			HandleClick(button)
		end,
		OnTooltipShow = FillTooltip,
	})
	if LDBIcon then
		LDBIcon:Register(ChatPlus.name, self.dataObject, ChatPlus.db.minimap)
		if LDBIcon.SetButtonIcon then
			LDBIcon:SetButtonIcon(ChatPlus.name, nil, MINIMAP_ICON_SIZE, "CENTER")
		end
	end
	ChatPlus:On("UnreadChanged", self)
	self:UnreadChanged()
end

----------------------------------------------------------------------
-- Unread count
----------------------------------------------------------------------

-- Small number on the minimap button; LibDBIcon hands out the button, the badge is ours.
local function MinimapBadge()
	local button = LDBIcon and LDBIcon.GetMinimapButton and LDBIcon:GetMinimapButton(ChatPlus.name)
	if not button then
		return nil
	end
	if not button.chatPlusBadge then
		local badge = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		badge:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
		button.chatPlusBadge = badge
	end
	return button.chatPlusBadge
end

function Broker:UnreadChanged()
	local history = ChatPlus:GetModule("History")
	local count = history and history.key and history:UnreadTotal() or 0
	if self.dataObject then
		self.dataObject.text = count > 0 and ChatPlus:Colorize(tostring(count), "link") or "0"
	end
	local badge = MinimapBadge()
	if badge then
		badge:SetText(count > 0 and ChatPlus:Colorize(count > 99 and "99+" or tostring(count), "link") or "")
	end
end

----------------------------------------------------------------------
-- Addon compartment (Retail; the TOC entries are ignored where it does not exist)
----------------------------------------------------------------------

function ChatPlus_OnAddonCompartmentClick(_, button)
	HandleClick(button)
end

function ChatPlus_OnAddonCompartmentEnter(_, frame)
	GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
	FillTooltip(GameTooltip)
	GameTooltip:Show()
end

function ChatPlus_OnAddonCompartmentLeave()
	GameTooltip:Hide()
end
