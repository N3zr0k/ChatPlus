std = "lua51"
max_line_length = false
-- Methods often ignore self (module tables); that is not a mistake.
self = false
exclude_files = { "ChatPlus/Libs/", ".tests/" }

-- Globals Chat+ defines on purpose.
globals = {
	"ChatPlus",
	"ChatPlus_Settings",
	"ChatPlus_History",
	"SLASH_CHATPLUS1",
	"SLASH_CHATPLUS2",
	"SlashCmdList",
	"StaticPopupDialogs",
	"ChatPlus_OnAddonCompartmentClick",
	"ChatPlus_OnAddonCompartmentEnter",
	"ChatPlus_OnAddonCompartmentLeave",
}

-- WoW API used by Chat+; extend when new API is used.
read_globals = {
	"BugLab", "C_ChatInfo", "PlaySound", "SOUNDKIT", "BNGetNumFriends", "FRIENDS_TEXTURE_ONLINE", "FRIENDS_TEXTURE_AFK", "FRIENDS_TEXTURE_DND",
	"FRIENDS_TEXTURE_OFFLINE", "C_CreatureInfo", "C_FriendList", "CreateFont", "FRIENDS_BUTTON_TYPE_BNET",
	"FRIENDS_BUTTON_TYPE_WOW", "FriendsListButtonMixin", "FriendsTooltip", "GetNumClasses", "LOCALIZED_CLASS_NAMES_FEMALE",
	"LOCALIZED_CLASS_NAMES_MALE", "LibStub", "CreateFrame", "UIParent", "GameTooltip", "C_AddOns", "GetAddOnMetadata", "GetLocale",
	"WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "PixelUtil", "issecretvalue", "C_Timer", "C_CVar", "GetCVar", "SetCVar",
	"NUM_CHAT_WINDOWS", "GetChatWindowInfo", "FCF_OpenNewWindow", "FCF_OpenTemporaryWindow", "IsCombatLog", "CHAT_FRAMES",
	"ChatFrameUtil", "UnitClass", "GetRealmID", "UnitFactionGroup", "ChatFrame_SendTell", "ChatFrame_SendBNetTell", "ChatFrame_ContainsMessageGroup", "ChatFrame_AddMessageEventFilter", "DEFAULT_CHAT_FRAME",
	"hooksecurefunc", "ChatTypeInfo", "Ambiguate", "C_ClassColor", "RAID_CLASS_COLORS", "GetPlayerInfoByGUID",
	"C_BattleNet", "BNGetFriendInfoByID", "BNGetInfo", "UnitFullName", "UnitName", "GetRealmName",
	"CHAT_WHISPER_GET", "CHAT_WHISPER_INFORM_GET", "CHAT_BN_WHISPER_GET", "CHAT_BN_WHISPER_INFORM_GET",
	"StaticPopup_Show", "CLOSE", "YES", "NO", "ChatFontNormal", "GetCurrentKeyBoardFocus", "IsControlKeyDown",
	"IsMetaKeyDown", "IsShiftKeyDown", "BackdropTemplateMixin", "InCombatLockdown", "Settings",
	"InterfaceOptions_AddCategory", "InterfaceOptionsFrame_OpenToCategory", "strtrim", "date", "time",
	"FCF_UnDockFrame", "IsInGuild", "GetNumGuildMembers", "GetGuildRosterInfo", "GetGuildRosterLastOnline", "GetGuildInfo", "C_GuildInfo", "GuildRoster", "CanViewOfficerNote", "FCF_MinimizeFrame", "FCF_MaximizeFrame", "FCF_Close", "GetMouseFoci", "GetMouseFocus", "ChatEdit_GetActiveWindow", "FCF_SetLocked", "FCF_SavePositionAndDimensions", "FCF_DockUpdate", "GetNormalizedRealmName", "Menu", "MenuUtil", "DEFAULT_TAB_SELECTED_COLOR_TABLE", "NORMAL_FONT_COLOR", "GameFontNormalSmall",
}
