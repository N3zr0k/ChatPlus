local _, ns = ...
local ChatPlus = ns.ChatPlus
local L = ns.L

-- Deliberately few commands; everything else lives in the options panel.
local commands = {}

commands[""] = function()
	ChatPlus:OpenOptions()
end

-- "/chatplus history" for everyone, "/chatplus history Anna" for one person.
commands.history = function(name)
	local history = ChatPlus:GetModule("History")
	if not history then
		return
	end
	if name ~= "" then
		history:ShowPerson(name)
	else
		history:ShowAll()
	end
end

commands.people = function()
	local history = ChatPlus:GetModule("History")
	if history then
		history:ShowPartners()
	end
end

-- "/chatplus tab Anna": shows the person in the Chat+ window (favorite tab or switch slot).
commands.tab = function(name)
	local history, window = ChatPlus:GetModule("History"), ChatPlus:GetModule("Window")
	if history and window and name ~= "" then
		window:Open(history:ResolvePartner(name))
	end
end

commands.minimap = function()
	local broker = ChatPlus:GetModule("Broker")
	if broker then
		broker:ToggleMinimapButton()
	end
end

commands.help = function()
	ChatPlus:Print(L.CMD_HELP)
end

SLASH_CHATPLUS1 = "/chatplus"
SLASH_CHATPLUS2 = "/cp"
SlashCmdList.CHATPLUS = function(input)
	local command, argument = strtrim(input or ""):match("^(%S*)%s*(.-)$")
	local handler = commands[command:lower()]
	if handler then
		handler(argument)
	else
		ChatPlus:Print(L.CMD_UNKNOWN)
		commands.help()
	end
end
