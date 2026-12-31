std = "lua51"
max_line_length = 200
self = false
codes = true
exclude_files = { ".tools" }
globals = { "SuccuberDB", "SuccuberLog", "SLASH_SUCCUBERLOG1", "Succuber", "SLASH_SUCCUBER1", "SLASH_SUCCUBER2", "SlashCmdList", "StaticPopupDialogs" }
read_globals = {
	"AcceptGroup", "AddonCompartmentFrame", "CANCEL", "C_AddOns", "C_FriendList", "C_ChatInfo", "C_Item", "C_Map", "C_PartyInfo", "C_Spell", "C_SpellBook",
	"C_SummonInfo", "C_SuperTrack", "C_Timer", "ChatFontNormal", "ChatFrameUtil", "ChatFrame_AddMessageEventFilter", "ChatFrame_RemoveChannel", "CheckInteractDistance", "CreateFont",
	"CreateFontFamily", "CreateFrame", "CreateVector2D", "ERR_CHAT_PLAYER_NOT_FOUND_S", "ERR_TRADE_COMPLETE", "GameTooltip", "GetBuildInfo",
	"GetChannelList", "GetChannelName", "GetCursorPosition", "GetGuildRosterInfo", "GetLocale", "GetMoney", "GetServerTime", "GetNumGroupMembers",
	"GetNumGuildMembers", "GetPlayerTradeMoney", "GetTargetTradeMoney", "GetTime", "InCombatLockdown", "InitiateTrade", "IsAddOnLoaded", "IsInGuild",
	"IsInInstance", "IsInRaid", "IsMounted", "IsPlayerSpell", "IsRestrictedAccount", "IsShiftKeyDown", "IsTrialAccount", "IsVeteranTrialAccount",
	"JoinChannelByName", "JoinTemporaryChannel", "LeaveChannelByName", "MenuUtil", "Minimap", "TradeFrameTradeButton", "NUM_CHAT_WINDOWS",
	"OKAY", "PlaySound", "PlaySoundFile", "ReloadUI", "STANDARD_TEXT_FONT", "StaticPopup_ForEachShownDialog", "StaticPopup_Hide", "StaticPopup_Show",
	"SuccuberMeter", "GetTimePreciseSec", "debugstack", "UIParent", "UISpecialFrames", "UiMapPoint", "UnitClass", "UnitFactionGroup", "UnitIsConnected",
	"UnitIsDeadOrGhost", "UnitName", "WorldMapFrame", "date", "geterrorhandler", "hooksecurefunc", "issecretvalue", "time", "tinsert", "wipe",
}
files["Succuber/Data/**"] = { ignore = { "631" } }
files["Succuber/Locales/**"] = { ignore = { "631" } }
files["tests/**"] = { ignore = { "111", "112", "113", "121", "122", "131", "142", "143" } }
