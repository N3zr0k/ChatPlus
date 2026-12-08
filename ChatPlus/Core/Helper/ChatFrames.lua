local _, ns = ...
local ChatPlus = ns.ChatPlus

-- Access to Blizzard's chat frames. The function names moved into ChatFrameUtil in newer clients,
-- so every entry point is looked up and the old global used as fallback.
local Frames = {}
ChatPlus.ChatFrames = Frames

local function IsCombatLogFrame(frame)
	if IsCombatLog then
		local ok, result = pcall(IsCombatLog, frame)
		if ok and result then
			return true
		end
	end
	return frame == _G.COMBATLOG
end

-- All usable chat frames: the numbered windows plus temporary whisper windows. The combat log is left out,
-- it is no chat and adding lines there would mix them into combat text.
function Frames:Each(callback)
	local seen = {}
	local function visit(frame)
		if frame and not seen[frame] and frame.AddMessage and not IsCombatLogFrame(frame) then
			seen[frame] = true
			callback(frame)
		end
	end
	for index = 1, NUM_CHAT_WINDOWS or 10 do
		visit(_G["ChatFrame" .. index])
	end
	if type(CHAT_FRAMES) == "table" then
		for _, name in ipairs(CHAT_FRAMES) do
			visit(_G[name])
		end
	end
end

function Frames:ContainsGroup(frame, group)
	-- 12.0: methods of ChatFrameMixin; older clients: ChatFrame_ globals.
	if type(frame.ContainsMessageGroup) == "function" then
		local ok, result = pcall(frame.ContainsMessageGroup, frame, group)
		if ok then
			return result and true or false
		end
	end
	local check = (ChatFrameUtil and ChatFrameUtil.ContainsMessageGroup) or ChatFrame_ContainsMessageGroup
	if check then
		local ok, result = pcall(check, frame, group)
		if ok then
			return result and true or false
		end
	end
	if type(frame.messageTypeList) == "table" then
		for _, entry in ipairs(frame.messageTypeList) do
			if entry == group then
				return true
			end
		end
	end
	return false
end

-- Calls a chat helper by its short name on a frame, e.g. "AddMessageGroup". 12.0 has these as frame methods
-- (ChatFrameMixin); older clients as ChatFrame_ globals or in ChatFrameUtil.
function Frames:Call(name, frame, ...)
	local ok, err
	if type(frame[name]) == "function" then
		ok, err = pcall(frame[name], frame, ...)
	else
		local fn = (ChatFrameUtil and ChatFrameUtil[name]) or _G["ChatFrame_" .. name]
		if type(fn) ~= "function" then
			ChatPlus:Debug("chat: %s not available", name)
			return false
		end
		ok, err = pcall(fn, frame, ...)
	end
	if not ok then
		ChatPlus:Debug("chat: %s failed: %s", name, tostring(err))
	end
	return ok
end

function Frames:AddMessageEventFilter(event, filter)
	local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
	if add then
		add(event, filter)
		return true
	end
	return false
end

----------------------------------------------------------------------
-- Message buffer
----------------------------------------------------------------------

-- Whether GetMessageInfo(1) is the newest or the oldest line is not documented. The newest line every frame
-- received is remembered (plain text only) and compared with both ends of the buffer; default is newest first.
local function RememberLast(frame, text)
	if not ChatPlus:IsSecret(text) and type(text) == "string" then
		frame.chatPlusLast = text
	end
end

local function NewestFirst(frame, count)
	local last = frame.chatPlusLast
	if last and count > 1 then
		local first = ChatPlus:SafeString((frame:GetMessageInfo(1)))
		local final = ChatPlus:SafeString((frame:GetMessageInfo(count)))
		if final == last and first ~= last then
			return false
		end
	end
	return true
end

function Frames:NumMessages(frame)
	if not (frame.GetNumMessages and frame.GetMessageInfo) then
		return 0
	end
	return frame:GetNumMessages() or 0
end

-- Message text by age: step 1 is the newest line (scroll offset 0). Secret text comes back as nil.
function Frames:Messages(frame)
	local count = self:NumMessages(frame)
	local newestFirst = count > 0 and NewestFirst(frame, count)
	return function(_, step)
		step = step + 1
		if step > count then
			return nil
		end
		local index = newestFirst and step or (count - step + 1)
		return step, ChatPlus:SafeString((frame:GetMessageInfo(index)))
	end, nil, 0
end

----------------------------------------------------------------------
-- Messenger lines (Chat+ window)
----------------------------------------------------------------------

-- A ScrollingMessageFrame justifies all lines alike and wraps at its full width. For the messenger look each message
-- is wrapped here at a share of the width and every piece added as its own line; own lines are pushed right with
-- Blizzard's transparent spacer texture as wide as the free space.
local SPACER = "Interface\\Common\\spacer"
-- Room at the right edge: rendering and measuring differ by a few pixels; without it a full line wraps again.
local RIGHT_MARGIN = 16

-- Width of text in the frame's font. The measuring string is a child of the chat frame itself, so it shares the
-- frame's font object and effective scale (one on UIParent measured short when the chat window is scaled, and
-- longer lines ended further right). Kept as a method so the mock tests can replace it.
function Frames:TextWidth(frame, text)
	if not frame.GetFont then
		return nil
	end
	local font, size, flags = frame:GetFont()
	if not font then
		return nil
	end
	local measure = frame.chatPlusMeasure
	if not measure then
		measure = frame:CreateFontString(nil, "BACKGROUND")
		measure:Hide()
		frame.chatPlusMeasure = measure
	end
	if frame.GetFontObject and frame:GetFontObject() then
		measure:SetFontObject(frame:GetFontObject())
	end
	measure:SetFont(font, size, flags)
	measure:SetText(text)
	return measure.GetUnboundedStringWidth and measure:GetUnboundedStringWidth() or measure:GetStringWidth()
end

function Frames:RightAlign(frame, text)
	if type(text) ~= "string" or not frame.GetFont then
		return text
	end
	local width = self:TextWidth(frame, text)
	local free = width and ((frame:GetWidth() or 0) - width - RIGHT_MARGIN)
	if type(free) ~= "number" or free < 1 then
		return text
	end
	return ("|T%s:1:%d|t"):format(SPACER, math.floor(free)) .. text
end

-- Splits text into pieces that may not be broken: words, and escape sequences (color, hyperlink, texture) together
-- with whatever touches them. Color and link sequences stay whole even when they contain spaces.
local function Atoms(text)
	local atoms, current, index, length = {}, {}, 1, #text
	local function flush()
		if #current > 0 then
			atoms[#atoms + 1] = table.concat(current)
			current = {}
		end
	end
	while index <= length do
		local char = text:sub(index, index)
		if char == "|" then
			local kind = text:sub(index + 1, index + 1)
			local stop
			if kind == "c" then
				stop = select(2, text:find("|r", index + 2, true))
			elseif kind == "H" then
				local middle = text:find("|h", index + 2, true)
				stop = middle and select(2, text:find("|h", middle + 2, true))
			elseif kind == "T" then
				stop = select(2, text:find("|t", index + 2, true))
			end
			stop = stop or (index + 1)
			current[#current + 1] = text:sub(index, stop)
			index = stop + 1
		elseif char == " " then
			flush()
			index = index + 1
		else
			current[#current + 1] = char
			index = index + 1
		end
	end
	flush()
	return atoms
end

-- Lines of at most `share` of the frame width, broken between words. A single piece wider than that gets a line
-- of its own (the frame wraps it as usual).
function Frames:WrapLines(frame, text, share)
	local limit = (frame:GetWidth() or 0) * share
	if type(text) ~= "string" or limit <= 0 or not self:TextWidth(frame, text) then
		return { text }
	end
	if self:TextWidth(frame, text) <= limit then
		return { text }
	end
	local lines, line = {}, nil
	for _, atom in ipairs(Atoms(text)) do
		local candidate = line and (line .. " " .. atom) or atom
		if line and (self:TextWidth(frame, candidate) or 0) > limit then
			lines[#lines + 1] = line
			line = atom
		else
			line = candidate
		end
	end
	lines[#lines + 1] = line
	return lines
end

-- Own lines are right-justified on the line's own FontString: the ScrollingMessageFrame (Blizzard_SharedXML) gives
-- each visible line a FontString as wide as the frame and calls back after every refresh. The entries Chat+ added as
-- own lines are remembered (weak keys, Blizzard's entry tables are only read) and their lines get JustifyH RIGHT,
-- every other line LEFT again because the FontStrings are reused. No measuring is involved, so all own lines end
-- exactly at the right edge. Clients without that API fall back to the measured spacer.
local rightEntries = setmetatable({}, { __mode = "k" })

local function JustifyLines(frame)
	for _, line in ipairs(frame.visibleLines or {}) do
		local entry = line.messageInfo
		line:SetJustifyH(entry and rightEntries[entry] and "RIGHT" or "LEFT")
	end
end

local function CanJustify(frame)
	if frame.chatPlusJustify then
		return true
	end
	local buffer = frame.historyBuffer
	if not (buffer and buffer.GetEntryAtIndex and frame.AddOnDisplayRefreshedCallback and frame.visibleLines) then
		return false
	end
	frame:AddOnDisplayRefreshedCallback(JustifyLines)
	frame.chatPlusJustify = true
	return true
end

-- Adds a message as messenger lines: wrapped at `share` of the width, right-aligned when `right`.
function Frames:AddMessengerLines(frame, text, r, g, b, right, share)
	local justify = right and CanJustify(frame)
	for _, line in ipairs(self:WrapLines(frame, text, share or 0.75)) do
		if justify then
			frame:AddMessage(line, r, g, b)
			-- AddMessage pushes to the front of the history buffer: index 1 is the entry just added.
			local entry = frame.historyBuffer:GetEntryAtIndex(1)
			if entry then
				rightEntries[entry] = true
			end
		else
			frame:AddMessage(right and self:RightAlign(frame, line) or line, r, g, b)
		end
	end
	if justify and frame.MarkDisplayDirty then
		frame:MarkDisplayDirty()
	end
end

----------------------------------------------------------------------
-- New frames
----------------------------------------------------------------------

local known = {}
local listeners = {}

local function Announce()
	Frames:Each(function(frame)
		if not known[frame] then
			known[frame] = true
			-- Post-hook only: the chat's own AddMessage stays Blizzard's.
			hooksecurefunc(frame, "AddMessage", RememberLast)
			for _, callback in ipairs(listeners) do
				callback(frame)
			end
		end
	end)
end

-- Calls back once for every chat frame, existing ones now and new windows (also temporary whisper tabs) later.
function Frames:OnFrame(callback)
	table.insert(listeners, callback)
	for frame in pairs(known) do
		callback(frame)
	end
	Announce()
end

local hooked = false
function Frames:WatchNewFrames()
	if hooked then
		return
	end
	hooked = true
	-- Post-hooks only: the windows are created by Blizzard code and must stay untainted.
	for _, name in ipairs({ "FCF_OpenNewWindow", "FCF_OpenTemporaryWindow" }) do
		if type(_G[name]) == "function" then
			hooksecurefunc(name, Announce)
		end
	end
	Announce()
end
