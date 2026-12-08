local _, ns = ...
local ChatPlus = ns.ChatPlus
local Text = ChatPlus.Text
local Frames = ChatPlus.ChatFrames

-- Display tweaks: the time in front of every line and a date line when the day changes.
-- The time itself is Blizzard's chat timestamp, see ChatPlus:SetTimeFormat in Core.lua.
local DateLine = ChatPlus:RegisterModule("DateLine")

----------------------------------------------------------------------
-- Date line at midnight
----------------------------------------------------------------------

local function SecondsToMidnight()
	local now = date("*t")
	return (23 - now.hour) * 3600 + (59 - now.min) * 60 + (60 - now.sec)
end

function DateLine:AddToAllFrames(timestamp)
	Frames:Each(function(frame)
		frame:AddMessage(Text:DateLine(timestamp))
	end)
end

-- One timer per day instead of checking the date on every message.
function DateLine:ScheduleMidnight()
	if not (C_Timer and C_Timer.After) then
		return
	end
	-- A second of margin so date() already reports the new day.
	C_Timer.After(SecondsToMidnight() + 1, function()
		if ChatPlus.db.display.dateLine then
			self:AddToAllFrames(time())
		end
		self:ScheduleMidnight()
	end)
end

-- After the replayed history the frame continues with today; the line marks where old and new meet.
function DateLine:HistoryShown(_, frame, lastDay)
	local now = time()
	if ChatPlus.db.display.dateLine and lastDay and lastDay ~= Text:DayKey(now) then
		frame:AddMessage(Text:DateLine(now))
	end
end

function DateLine:OnInitialize()
	ChatPlus:On("HistoryShown", self)
end

function DateLine:OnEnable()
	self:ScheduleMidnight()
end
