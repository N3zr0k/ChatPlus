local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L
local Frames = ChatPlus.ChatFrames

-- Search and copy buttons outside the chat, in Blizzard's button column next to every chat frame (buttonFrame, the
-- side follows the frame): below the minimize button, or at the top of the column when there is none (docked
-- frames). The column fades with the chat like Blizzard's own buttons. Without a button column they sit in the top
-- right corner of the frame.
local ChatButtons = ChatPlus:RegisterModule("ChatButtons")

-- Blizzard textures that exist in Retail and Forever; no own artwork.
local BUTTONS = {
	{ key = "search", icon = "Interface\\Common\\UI-Searchbox-Icon", title = "BUTTON_SEARCH", hint = "BUTTON_SEARCH_HINT", module = "Search" },
	{ key = "copy", icon = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", title = "BUTTON_COPY", hint = "BUTTON_COPY_HINT", module = "Copy" },
}
local SIZE = 16
local COLUMN_SIZE = 20
local IDLE_ALPHA = 0.35
-- In the button column the column itself fades; the icons stay almost opaque like Blizzard's.
local COLUMN_IDLE_ALPHA = 0.9
local GREY = 0.75
local HOVER = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }

local perFrame = {}

local function Column(frame)
	local column = frame.buttonFrame
	if column and column.GetObjectType then
		return column
	end
end

local function CreateButton(frame, spec)
	local column = Column(frame)
	local parent = column or frame
	local idle = column and COLUMN_IDLE_ALPHA or IDLE_ALPHA
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(column and COLUMN_SIZE or SIZE, column and COLUMN_SIZE or SIZE)
	button:SetFrameLevel(parent:GetFrameLevel() + 5)
	-- Grey at rest, yellow under the mouse (Blizzard's gold); desaturated first so the tint is the only color.
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexture(spec.icon)
	icon:SetDesaturated(true)
	icon:SetVertexColor(GREY, GREY, GREY)
	button:SetAlpha(idle)
	button:SetScript("OnEnter", function(self)
		self:SetAlpha(1)
		icon:SetVertexColor(HOVER.r, HOVER.g, HOVER.b)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(L[spec.title], ChatPlus.colors.primary.r, ChatPlus.colors.primary.g, ChatPlus.colors.primary.b)
		GameTooltip:AddLine(L[spec.hint], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function(self)
		self:SetAlpha(idle)
		icon:SetVertexColor(GREY, GREY, GREY)
		GameTooltip:Hide()
	end)
	button:SetScript("OnClick", function()
		local module = ChatPlus:GetModule(spec.module)
		if module then
			module:Toggle(frame)
		end
	end)
	return button
end

local function Layout(frame)
	local buttons = perFrame[frame]
	local column = Column(frame)
	local minimize = column and column.minimizeButton
	local previous
	for _, spec in ipairs(BUTTONS) do
		local button = buttons[spec.key]
		local shown = ChatPlus.db.buttons[spec.key]
		button:SetShown(shown)
		button:ClearAllPoints()
		if shown then
			if column then
				if previous then
					button:SetPoint("TOP", previous, "BOTTOM", 0, -4)
				elseif minimize and minimize:IsShown() then
					-- The minimize button's texture has empty space at the bottom.
					button:SetPoint("TOP", minimize, "BOTTOM", 0, 4)
				else
					button:SetPoint("TOP", column, "TOP", 0, -4)
				end
			elseif previous then
				button:SetPoint("RIGHT", previous, "LEFT", -4, 0)
			else
				button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
			end
			previous = button
		end
	end
end

local function LayoutAll()
	for frame in pairs(perFrame) do
		Layout(frame)
	end
end

local function AddButtons(frame)
	if perFrame[frame] then
		return
	end
	local buttons = {}
	for _, spec in ipairs(BUTTONS) do
		buttons[spec.key] = CreateButton(frame, spec)
	end
	perFrame[frame] = buttons
	Layout(frame)
end

function ChatButtons:SettingsChanged()
	LayoutAll()
end

function ChatButtons:OnInitialize()
	ChatPlus:On("SettingsChanged", self)
end

function ChatButtons:OnEnable()
	Frames:OnFrame(AddButtons)
	Frames:WatchNewFrames()
	-- Docking shows or hides the minimize button; post-hooks only, the chat code stays Blizzard's.
	for _, name in ipairs({ "FCF_DockFrame", "FCF_UnDockFrame" }) do
		if type(_G[name]) == "function" then
			hooksecurefunc(name, LayoutAll)
		end
	end
end
