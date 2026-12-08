local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L

-- String helpers shared by History, Links, Search and Copy. Callers check secret values before handing text in.
local Text = {}
ChatPlus.Text = Text

local URL_PREFIX = "addon:" .. ChatPlus.name .. ":url:"
Text.URL_PREFIX = URL_PREFIX

----------------------------------------------------------------------
-- URLs
----------------------------------------------------------------------

-- Punctuation that ends a sentence rather than the address ("see www.x.com.").
local TRAILING = "[%.,;:!%?%)%]'\"]+$"

local function MakeURLLink(url)
	return "|cff" .. ChatPlus.colors.link.hex .. "|H" .. URL_PREFIX .. url .. "|h" .. url .. "|h|r"
end

local function LinkifyToken(token)
	if not (token:find("^https?://%w") or token:find("^www%.%w")) then
		return nil
	end
	local tail = token:match(TRAILING) or ""
	local url = tail ~= "" and token:sub(1, #token - #tail) or token
	-- "www." alone or a bare scheme is no address.
	if not url:find("%w%.%w") then
		return nil
	end
	return MakeURLLink(url) .. tail
end

local function LinkifyPlain(segment)
	-- Tokens stop at "|" so color codes and escapes are never part of an address.
	return (segment:gsub("[^%s|]+", LinkifyToken))
end

-- Turns web addresses into clickable links. Existing hyperlinks (items, players, ...) stay untouched.
function Text:Linkify(text)
	if not text:find("https?://") and not text:find("www%.") then
		return text
	end
	local parts, pos = {}, 1
	while true do
		local first, last = text:find("|H.-|h.-|h", pos)
		parts[#parts + 1] = LinkifyPlain(text:sub(pos, first and first - 1 or #text))
		if not first then
			break
		end
		parts[#parts + 1] = text:sub(first, last)
		pos = last + 1
	end
	return table.concat(parts)
end

-- URL from one of our links, nil for every other link type.
function Text:GetURL(link)
	if type(link) ~= "string" or link:sub(1, #URL_PREFIX) ~= URL_PREFIX then
		return nil
	end
	return link:sub(#URL_PREFIX + 1)
end

----------------------------------------------------------------------
-- Plain text
----------------------------------------------------------------------

-- Readable text without escape codes, for copy and search. No "|" may remain: edit boxes treat it as an escape.
function Text:Strip(text)
	text = text:gsub("||", "\1")
	-- Battle.net names are protected strings that only the chat can render.
	text = text:gsub("|K.-|k", L.BNET_NAME)
	text = text:gsub("|T.-|t", ""):gsub("|A.-|a", "")
	text = text:gsub("|H.-|h(.-)|h", "%1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
	text = text:gsub("|n", " "):gsub("|", "")
	return (text:gsub("\1", "/"))
end

-- Text shown by a hyperlink ("[Hearthstone]" -> "Hearthstone"), for the hover copy.
function Text:LinkDisplay(fullLink)
	local shown = fullLink:match("|h(.-)|h$") or fullLink:match("|h(.-)|h")
	if not shown then
		return nil
	end
	shown = self:Strip(shown)
	return (shown:gsub("^%[", ""):gsub("%]$", ""))
end

-- Case-insensitive plain find; search input is never treated as a Lua pattern.
function Text:Contains(text, needle)
	return text:lower():find(needle:lower(), 1, true) ~= nil
end

----------------------------------------------------------------------
-- Dates
----------------------------------------------------------------------

-- WoW's date() uses the C locale, so weekdays come from the addon's own locale files.
function Text:FormatDay(timestamp)
	local parts = date("*t", timestamp)
	return L["WEEKDAY_" .. parts.wday] .. ", " .. date(L.DATE_FORMAT, timestamp)
end

function Text:DayKey(timestamp)
	return date("%Y-%m-%d", timestamp)
end

-- Divider with the day in the middle; dashes instead of a texture, because a chat line can only carry text.
function Text:DateLine(timestamp)
	local dashes = "— — — — —"
	return ChatPlus:Colorize(dashes .. "  " .. self:FormatDay(timestamp) .. "  " .. dashes, "neutralDark")
end
