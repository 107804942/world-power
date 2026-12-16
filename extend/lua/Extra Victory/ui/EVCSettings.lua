----------------------------------------------------------------
-- EVCSettings.lua  (EVC mod: shared on/off state for the added victories)
--
-- Why this file exists:
--   The Economic / Religious victory toggles used to be stored only in
--   Modding.OpenSaveData() under "EVC_VICTORY_<ID>". That store belongs to the
--   save data of the CURRENT game and is written by exactly one place: the
--   checkbox handler on the AdvancedSetup screen. The in-game "Restart Game"
--   never shows AdvancedSetup and creates a fresh, empty save-data store, so
--   the key is missing -> GetValue() returns nil -> the old test
--   ("== 0 means disabled") failed -> both victories silently came back on.
--
--   Fix: keep the toggle in PreGame game options (GAMEOPTION_EVC_*), the same
--   "start-of-game configuration" channel that vanilla victories use through
--   PreGame.SetVictory(), which restart replays. The old save-data key is still
--   written as a mirror so saves started before this patch keep working.
----------------------------------------------------------------
EVC = EVC or {};

local db = Modding.OpenSaveData();

-- Mod-added victory type -> the pregame option that disables it
local tOptionForVictory = {
	VICTORY_RELIGIOUS = "GAMEOPTION_EVC_NO_RELIGIOUS_VICTORY",
	VICTORY_ECONOMIC  = "GAMEOPTION_EVC_NO_ECONOMIC_VICTORY",
};
EVC.tOptionForVictory = tOptionForVictory;

local tMigrated = {};

----------------------------------------------------------------
-- True if this victory was added by this mod (i.e. it cannot use
-- PreGame.SetVictory and must go through a pregame game option).
----------------------------------------------------------------
function EVC.IsModVictory(strVictoryType)
	return tOptionForVictory[strVictoryType] ~= nil;
end

----------------------------------------------------------------
-- Read: returns true when the victory is ENABLED, false when disabled.
----------------------------------------------------------------
function EVC.IsVictoryEnabled(iVictoryID)
	local row = GameInfo.Victories[iVictoryID];
	if row == nil then
		return false;
	end

	-- mirror written to the save data: 0 = disabled, 1 = enabled, nil = unknown
	local iStored = db.GetValue("EVC_VICTORY_"..iVictoryID);
	local bStoredDisabled = (iStored == 0);

	local strOption = tOptionForVictory[row.Type];
	if strOption ~= nil then
		local iValue = PreGame.GetGameOption(strOption);
		if iValue == 0 or iValue == 1 then
			-- Migration for saves created before this patch: the save data says
			-- "disabled" while the pregame option is still at its default (0 =
			-- enabled). Restore the save's own choice, once per session.
			if iValue == 0 and bStoredDisabled and not tMigrated[iVictoryID] then
				tMigrated[iVictoryID] = true;
				pcall(function() PreGame.SetGameOption(strOption, 1); end);
				print("[EVC] restored disabled state from save data for victory "..iVictoryID);
				return false;
			end
			return iValue ~= 1;
		end
	end

	-- No pregame option available (mod XML not loaded, or older save): use the mirror
	return not bStoredDisabled;
end

----------------------------------------------------------------
-- Write: bEnabled = true when the victory should be enabled.
-- Call from the setup screen (pre-game) so the value survives "Restart Game".
----------------------------------------------------------------
function EVC.SetVictoryEnabled(iVictoryID, bEnabled)
	local row = GameInfo.Victories[iVictoryID];
	if row == nil then
		return;
	end

	local iEnabled = bEnabled and 1 or 0;

	local strOption = tOptionForVictory[row.Type];
	if strOption ~= nil then
		PreGame.SetGameOption(strOption, 1 - iEnabled);
	end

	-- Mirror into the save data: backwards compatibility, and the migration
	-- source for games started before this patch.
	db.SetValue("EVC_VICTORY_"..iVictoryID, iEnabled);
end

----------------------------------------------------------------
-- Console helper: log the state of every mod victory.
--   EVC.LogSettings()
----------------------------------------------------------------
function EVC.LogSettings()
	for strType, strOption in pairs(tOptionForVictory) do
		local row = GameInfo.Victories[strType];
		if row ~= nil then
			print(string.format("[EVC] %s (ID %d) option=%s stored=%s enabled=%s",
				strType, row.ID,
				tostring(PreGame.GetGameOption(strOption)),
				tostring(db.GetValue("EVC_VICTORY_"..row.ID)),
				tostring(EVC.IsVictoryEnabled(row.ID))));
		else
			print("[EVC] "..strType.." not found in GameInfo.Victories");
		end
	end
end
