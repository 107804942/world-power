-- PLAGUE MOD
include( "Plague_UI.lua" );
include( "Health_Events.lua" );
------------------------------------------------- 
-- CityBannerManager
-------------------------------------------------
include( "IconSupport" );
include( "InstanceManager" );
include( "InfoTooltipInclude" );
include( "CityStateStatusHelper" );
include( "CorruptionUIUtils" );

local g_TeamIM  = InstanceManager:new( "TeamCityBanner",  "Anchor", Controls.CityBanners );
local g_OtherIM = InstanceManager:new( "OtherCityBanner", "Anchor", Controls.CityBanners  );
local g_SVStrikeIM = InstanceManager:new( "SVRangeStrikeButton", "Anchor", Controls.StrategicViewStrikeButtons );

-----------------------------------------------------------------
-- External mark interface (ExtMark API v1)
--
--   Purpose: let other mods (e.g. Han Duhu) hand their small city-banner
--   badges to the banner so it renders them itself.
--
--   Caller side (any Context, registered through LuaEvents):
--     LuaEvents.SP_CityBanner_AddMarkProvider("HAN_DUHU", fn)
--     fn(cityID, playerID) -> tMarks
--     each mark = { texture = "Xxx.dds", offsetX = 26, offsetY = 0,
--                   size = 45, tooltip = "...",
--                   onClick = f, onEnter = f, onExit = f }
--       offsetX/offsetY: centre of the mark relative to the banner's visible
--                        right edge; the caller decides the gap.
--       size: default 45. Callbacks receive (cityID, playerID).
--     announce changes with: LuaEvents.SP_CityBanner_RefreshMarks()
--   A provider is called on every banner refresh; keep it cheap (table lookup).
--
--   Icon-row variant (22px icons in the banner's IconsStack):
--     LuaEvents.SP_CityBanner_AddIconProvider("HAN_DUHU", fn)
--     fn(cityID, playerID) -> tIcons
--     each icon = { texture = "Xxx22.dds", tooltip = "...",
--                   onClick = f, onEnter = f, onExit = f }
--       texture is a vertical state strip sized to the icon (normal, hover,
--       pressed, disabled). Callbacks receive (cityID, playerID).
--     RefreshMarks also refreshes icon providers.
-----------------------------------------------------------------

local g_ExtProviders = {}
local g_ExtOrder = {}
local g_ExtRefreshAll = nil -- assigned to OnCityUpdate (defined later in this file)
local g_ExtBad = {} -- providers that have thrown; logged once
local g_ExtIconProviders = {}
local g_ExtIconOrder = {}
local g_ExtIconBad = {} -- icon providers that have thrown; logged once

-- One lazily-built pool per banner: controls are created once and hidden, not
-- destroyed (banner instances themselves are pooled by InstanceManager)
local function ExtMarkEnsure(controls, i)
	controls.ExtMarkPool = controls.ExtMarkPool or {}
	local t = controls.ExtMarkPool[i]
	if t ~= nil then
		return t
	end
	local container = controls.ExtMarks
	if container == nil then
		return nil
	end
	t = {}
	ContextPtr:BuildInstanceForControl("ExtMark", t, container)
	local btn = t.ExtMarkButton
	if btn == nil then
		return nil
	end
	-- Callbacks are registered once; each refresh only replaces t.__mark,
	-- which the callbacks read at call time to avoid stale closures
	btn:RegisterCallback(Mouse.eLClick, function()
		local mk = t.__mark
		if mk ~= nil and type(mk.onClick) == "function" then
			mk.onClick(t.__cityID, t.__playerID)
		end
	end)
	btn:RegisterCallback(Mouse.eMouseEnter, function()
		local mk = t.__mark
		if mk ~= nil and type(mk.onEnter) == "function" then
			mk.onEnter(t.__cityID, t.__playerID)
		end
	end)
	btn:RegisterCallback(Mouse.eMouseExit, function()
		local mk = t.__mark
		if mk ~= nil and type(mk.onExit) == "function" then
			mk.onExit(t.__cityID, t.__playerID)
		end
	end)
	controls.ExtMarkPool[i] = t
	return t
end

-- Called for every banner refresh (end of RefreshCityBanner); cheap when no
-- provider is registered
function ApplyExtMarks(cityBanner)
	local controls = cityBanner.SubControls
	if controls == nil or controls.ExtMarks == nil then
		return
	end

	local iCount = 0
	if #g_ExtOrder > 0 then
		local iAnchorX = 0
		if controls.BannerButton ~= nil and controls.BannerButton.GetSizeX ~= nil then
			-- Anchor at the banner's visible right edge. The right background cap
			-- sits just outside the BannerButton (TeamCityBanner: CityBannerLeftBackground,
			-- OtherCityBanner: RightBackground); read its width from the control.
			local rightCap = controls.CityBannerLeftBackground or controls.RightBackground
			local iCap = 0
			if rightCap ~= nil and rightCap.GetSizeX ~= nil then
				iCap = rightCap:GetSizeX() or 0
			end
			iAnchorX = math.floor((controls.BannerButton:GetSizeX() or 0) / 2 + iCap)
		end

		for _, sKey in ipairs(g_ExtOrder) do
			local fn = g_ExtProviders[sKey]
			if fn ~= nil then
				local ok, tMarks = pcall(fn, cityBanner.cityID, cityBanner.playerID)
				if not ok then
					if not g_ExtBad[sKey] then
						g_ExtBad[sKey] = true
						print("[SP] CityBanner ext provider failed: " .. tostring(sKey) .. " -> " .. tostring(tMarks))
					end
				elseif type(tMarks) == "table" then
					for k = 1, #tMarks do
						local mk = tMarks[k]
						if type(mk) == "table" and mk.texture ~= nil then
							local t = ExtMarkEnsure(controls, iCount + 1)
							if t == nil then
								break
							end
							iCount = iCount + 1
							local btn = t.ExtMarkButton
							t.__mark = mk
							t.__cityID = cityBanner.cityID
							t.__playerID = cityBanner.playerID
							local iSize = mk.size or 45
							btn:SetSizeVal(iSize, iSize)
							btn:SetTexture(mk.texture)
							btn:SetToolTipString(mk.tooltip or "")
							btn:SetOffsetVal(iAnchorX + (mk.offsetX or 0), mk.offsetY or 0)
							btn:SetHide(false)
						end
					end
				end
			end
		end
	end

	-- Hide unused slots (keep them for reuse)
	local pool = controls.ExtMarkPool
	if pool ~= nil then
		for i = iCount + 1, #pool do
			pool[i].__mark = nil
			pool[i].ExtMarkButton:SetHide(true)
		end
	end
end

-- One lazily-built icon pool per banner, parented to IconsStack
local function ExtIconEnsure(controls, i)
	controls.ExtIconPool = controls.ExtIconPool or {}
	local t = controls.ExtIconPool[i]
	if t ~= nil then
		return t
	end
	if controls.IconsStack == nil then
		return nil
	end
	t = {}
	ContextPtr:BuildInstanceForControl("ExtIcon", t, controls.IconsStack)
	local btn = t.ExtIconButton
	if btn == nil then
		return nil
	end
	btn:RegisterCallback(Mouse.eLClick, function()
		local ic = t.__icon
		if ic ~= nil and type(ic.onClick) == "function" then
			ic.onClick(t.__cityID, t.__playerID)
		end
	end)
	btn:RegisterCallback(Mouse.eMouseEnter, function()
		local ic = t.__icon
		if ic ~= nil and type(ic.onEnter) == "function" then
			ic.onEnter(t.__cityID, t.__playerID)
		end
	end)
	btn:RegisterCallback(Mouse.eMouseExit, function()
		local ic = t.__icon
		if ic ~= nil and type(ic.onExit) == "function" then
			ic.onExit(t.__cityID, t.__playerID)
		end
	end)
	controls.ExtIconPool[i] = t
	return t
end

-- Called for every banner refresh (before IconsStack is laid out)
function ApplyExtIcons(cityBanner)
	local controls = cityBanner.SubControls
	if controls == nil or controls.IconsStack == nil then
		return
	end

	local iCount = 0
	for _, sKey in ipairs(g_ExtIconOrder) do
		local fn = g_ExtIconProviders[sKey]
		if fn ~= nil then
			local ok, tIcons = pcall(fn, cityBanner.cityID, cityBanner.playerID)
			if not ok then
				if not g_ExtIconBad[sKey] then
					g_ExtIconBad[sKey] = true
					print("[SP] CityBanner icon provider failed: " .. tostring(sKey) .. " -> " .. tostring(tIcons))
				end
			elseif type(tIcons) == "table" then
				for k = 1, #tIcons do
					local ic = tIcons[k]
					if type(ic) == "table" and ic.texture ~= nil then
						local t = ExtIconEnsure(controls, iCount + 1)
						if t == nil then
							break
						end
						iCount = iCount + 1
						local btn = t.ExtIconButton
						t.__icon = ic
						t.__cityID = cityBanner.cityID
						t.__playerID = cityBanner.playerID
						local iSize = ic.size or 22
						btn:SetSizeVal(iSize, iSize)
						btn:SetTexture(ic.texture)
						btn:SetToolTipString(ic.tooltip or "")
						btn:SetHide(false)
					end
				end
			end
		end
	end

	local pool = controls.ExtIconPool
	if pool ~= nil then
		for i = iCount + 1, #pool do
			pool[i].__icon = nil
			pool[i].ExtIconButton:SetHide(true)
		end
	end
end

-- Register / manual refresh
local function ExtAddProvider(sKey, fn)
	if type(sKey) ~= "string" or type(fn) ~= "function" then
		return
	end
	if g_ExtProviders[sKey] == nil then
		g_ExtOrder[#g_ExtOrder + 1] = sKey
	end
	g_ExtProviders[sKey] = fn
	g_ExtBad[sKey] = nil
	if g_ExtRefreshAll ~= nil then
		g_ExtRefreshAll()
	end
end
LuaEvents.SP_CityBanner_AddMarkProvider.Add(ExtAddProvider)

local function ExtAddIconProvider(sKey, fn)
	if type(sKey) ~= "string" or type(fn) ~= "function" then
		return
	end
	if g_ExtIconProviders[sKey] == nil then
		g_ExtIconOrder[#g_ExtIconOrder + 1] = sKey
	end
	g_ExtIconProviders[sKey] = fn
	g_ExtIconBad[sKey] = nil
	if g_ExtRefreshAll ~= nil then
		g_ExtRefreshAll()
	end
end
LuaEvents.SP_CityBanner_AddIconProvider.Add(ExtAddIconProvider)

LuaEvents.SP_CityBanner_RefreshMarks.Add(function()
	if g_ExtRefreshAll ~= nil then
		g_ExtRefreshAll()
	end
end)


-- Globals
local Instances = {};
local SVInstances = {};
local WorldPositionOffset = { x = 0, y = 0, z = 35 };

local BlackFog = 0; -- invisible
local GreyFog  = 1; -- once seen
local WhiteFog = 2; -- eyes on

local defaultErrorTextureSheet = "CityBannerProductionImage.dds";
local nullOffset = Vector2( 0, 0 );

-------------------------------------------------
-- Determines whether or not to show the Range Strike Button
-------------------------------------------------
function ShouldShowRangeStrikeButton(city) 
	if city == nil then
		return false;
	end
	
	if (city:GetOwner() ~= Game.GetActivePlayer()) then
		return false;
	end
		
	return city:CanRangeStrikeNow();
end

-------------------------------------------------
-- Show/hide the range strike icon
-------------------------------------------------
function UpdateRangeStrikeIcon(cityBanner)

	local player = Players[cityBanner.playerID];		
	if (player ~= nil) then
		
		local city = player:GetCityByID(cityBanner.cityID);
		local controls = cityBanner.SubControls;
	
		local svStrikeButton = nil;	
		if (SVInstances[cityBanner.playerID] ~= nil) then
			svStrikeButton = SVInstances[cityBanner.playerID][cityBanner.cityID];
		end
		if ShouldShowRangeStrikeButton(city) then
			if (controls.CityRangeStrikeButton ~= nil) then
				controls.CityRangeStrikeButton:SetHide(false);
				controls.CityRangeStrikeAnim:SetHide( false );
			end
			
			if svStrikeButton ~= nil then
				if (svStrikeButton.CityRangeStrikeButton ~= nil) then
					svStrikeButton.CityRangeStrikeButton:SetHide(false);
					svStrikeButton.CityRangeStrikeAnim:SetHide(false);
				end
			end
		else
			if (controls.CityRangeStrikeButton ~= nil) then
				controls.CityRangeStrikeButton:SetHide(true);
				controls.CityRangeStrikeAnim:SetHide( true );
			end
			
			if svStrikeButton ~= nil then
				if (svStrikeButton.CityRangeStrikeButton ~= nil) then
					svStrikeButton.CityRangeStrikeButton:SetHide(true);
					svStrikeButton.CityRangeStrikeAnim:SetHide(true);
				end
			end
		end
	end
end
-------------------------------------------------
-- Updates banner to reflect latest city info.
-------------------------------------------------





-------------------------------------------------
-- Local happiness (SP): banner icon and its breakdown tooltip
-------------------------------------------------
-- Values come in hundredths; keep only the decimals that are needed
local function FormatHundredths(iTimes100)
	if iTimes100 % 100 == 0 then
		return tostring(iTimes100 / 100)
	end
	if iTimes100 % 10 == 0 then
		return string.format("%.1f", iTimes100 / 100)
	end
	return string.format("%.2f", iTimes100 / 100)
end

-- "+6" / "-2" (red) / "0", followed by the happiness face
local function SourceLineText(strTag, iValue)
	local strValue = "0"
	if iValue > 0 then
		strValue = "+" .. tostring(iValue)
	elseif iValue < 0 then
		strValue = "[COLOR:255:80:80:255]" .. tostring(iValue) .. "[/COLOR]"
	end
	return "[ICON_BULLET]" .. Locale.ConvertTextKey(strTag) .. " " .. strValue .. "[ICON_HAPPINESS_1]"
end

local function UnrestLineText(strTag, iTimes100)
	return "[COLOR:255:130:130:255][ICON_BULLET]" .. Locale.ConvertTextKey(strTag) .. " +" .. FormatHundredths(iTimes100) .. "[ICON_HAPPINESS_4][/COLOR]"
end

local function GetLocalHappinessTooltip(city)
	local iCap = city:GetLocalHappinessCap()

	local strTooltip = Locale.ConvertTextKey("TXT_KEY_SP_LOCAL_HAPPINESS_SUMMARY", city:GetLocalHappiness(), iCap) .. "[NEWLINE][NEWLINE]"

	-- 1 buildings, 2 garrison, 3 belief per city, 4 belief buildings, 5 policy per religion,
	-- 6 policy buildings, 7 policy improvements, 8 UA buildings, 9 UA improvements,
	-- 10 WLTKD, 11 faith
	local aiSources = {}
	if city.GetLocalHappinessSources ~= nil then
		aiSources = city:GetLocalHappinessSources()
	end
	local function S(i)
		return aiSources[i] or 0
	end

	local iGross = 0
	for i = 1, 11 do
		iGross = iGross + S(i)
	end

	-- Zero-valued sources are left out; the total is always shown
	local function AppendSourceLine(strLine, strTag, iValue)
		if iValue ~= 0 then
			strLine = strLine .. SourceLineText(strTag, iValue) .. "[NEWLINE]"
		end
		return strLine
	end

	-- Building happiness carries its policy, city-state UA and belief building-class bonuses
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_BUILDINGS", S(1) + S(4) + S(6) + S(8))
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_GARRISON", S(2))
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_BELIEFS", S(3))
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_POLICY", 0)
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_POLICY_RELIGION", S(5))
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_FAITH", S(11))
	-- Improvements carry their policy and city-state UA bonuses
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_POLICY_IMPROVEMENTS", S(7) + S(9))
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_CITYSTATE", 0)
	strTooltip = AppendSourceLine(strTooltip, "TXT_KEY_SP_LOCAL_HAPPINESS_WLTKD", S(10))

	local iTotal = iGross
	if iTotal > iCap then
		iTotal = iCap
	end
	strTooltip = strTooltip .. SourceLineText("TXT_KEY_SP_LOCAL_HAPPINESS_TOTAL", iTotal)
	if iGross > iCap then
		strTooltip = strTooltip .. Locale.ConvertTextKey("TXT_KEY_SP_LOCAL_HAPPINESS_CAPPED", iGross)
	end
	strTooltip = strTooltip .. "[NEWLINE][NEWLINE]"

	if city.GetReligiousUnrestTimes100 ~= nil then
		local iUnrestTimes100 = city:GetReligiousUnrestTimes100()
		if iUnrestTimes100 >= 100 then
			strTooltip = strTooltip .. UnrestLineText("TXT_KEY_SP_LOCAL_HAPPINESS_UNREST", iUnrestTimes100) .. "[NEWLINE]"
		end
	end

	if city.GetClassDivideUnrestTimes100 ~= nil then
		local iUnrestTimes100 = city:GetClassDivideUnrestTimes100()
		if iUnrestTimes100 >= 100 then
			strTooltip = strTooltip .. UnrestLineText("TXT_KEY_SP_LOCAL_HAPPINESS_CLASS_DIVIDE", iUnrestTimes100) .. "[NEWLINE]"
		end
	end

	if city.GetUnemploymentUnrestTimes100 ~= nil then
		local iUnrestTimes100 = city:GetUnemploymentUnrestTimes100()
		if iUnrestTimes100 >= 100 then
			strTooltip = strTooltip .. UnrestLineText("TXT_KEY_SP_LOCAL_HAPPINESS_UNEMPLOYMENT", iUnrestTimes100) .. "[NEWLINE]"
		end
	end

	if city.GetEthnicConflictUnrestTimes100 ~= nil then
		local iUnrestTimes100 = city:GetEthnicConflictUnrestTimes100()
		if iUnrestTimes100 >= 100 then
			strTooltip = strTooltip .. UnrestLineText("TXT_KEY_SP_LOCAL_HAPPINESS_ETHNIC_CONFLICT", iUnrestTimes100) .. "[NEWLINE]"
		end
	end

	return strTooltip
end
function RefreshCityBanner(cityBanner, iActiveTeam, iActivePlayer)
	if ( Instances[ cityBanner.playerID ] == nil or Instances[ cityBanner.playerID ][ cityBanner.cityID ] == nil ) then
	    return;
    end
		
	local strToolTip = "";
	local player = Players[cityBanner.playerID];
	
	local team = Players[cityBanner.playerID]:GetTeam();
	local isActivePlayerCity = (cityBanner.playerID == iActivePlayer);
	local isActiveTeamCity = false;
	if (iActiveTeam == team) then
		isActiveTeamCity = true;
	end	
		
	-- grab city using playerID and cityID
	local city = player:GetCityByID(cityBanner.cityID);
	-- for debugging purposes, we want to be able to create a city banner without a DLL-side city
	--assert(city);
	
	local bHasSpy = false;
	local bHasDiplomat = false;
	local strSpyName = nil;
	local strSpyRank = nil;
	
	if(city ~= nil) then
		local cityX = city:GetX();
		local cityY = city:GetY();
		
		local activePlayer = Players[iActivePlayer]
		local spies = activePlayer:GetEspionageSpies();
		for i,v in ipairs(spies) do
			if(v.CityX == cityX and v.CityY == cityY) then
				if (v.IsDiplomat) then
					bHasDiplomat = true;
				else
					bHasSpy = true;
				end
				strSpyName = Locale.Lookup(v.Name);
				strSpyRank = Locale.Lookup(v.Rank);
			end
		end
	end
	
	local controls = cityBanner.SubControls;
	
	-- Update colors
	local primaryColor, secondaryColor = player:GetPlayerColors();
	if player:IsMinorCiv() then
		primaryColor, secondaryColor = secondaryColor, primaryColor;
	end
	
	local backgroundColor = {x = secondaryColor.x, y = secondaryColor.y, z = secondaryColor.z, w = 0.7};
	
	controls.CityBannerBackground:SetColor(backgroundColor);
	if( isActiveTeamCity )then
		if (controls.CityBannerBGLeftHL ~= nil) then
			controls.CityBannerBGLeftHL:SetColor( backgroundColor );
		end
		if (controls.CityBannerBGRightHL ~= nil) then
			controls.CityBannerBGRightHL:SetColor( backgroundColor );
		end
		if (controls.CityBannerRightBackground ~= nill) then
			controls.CityBannerRightBackground:SetColor( backgroundColor );
		end
		if (controls.CityBannerLeftBackground ~= nil) then
			controls.CityBannerLeftBackground:SetColor( backgroundColor );
		end
	else
		--NOTE: If the active player were to ever change (such as during an auto play) these controls will not exist because
		--		the city banner is of the "active player" type and not the "other player" type.
		--		This fix is merely a fix to the Lua nil value error and not a proper solution to the problem.
		if(controls.RightBackground ~= nil and controls.LeftBackground ~= nil) then
			controls.RightBackground:SetColor( backgroundColor );
			controls.LeftBackground:SetColor( backgroundColor );
	    end
	end
	
	local textColor = {x = primaryColor.x, y = primaryColor.y, z = primaryColor.z, w = 1};
	local textColor200 = {x = primaryColor.x, y = primaryColor.y, z = primaryColor.z, w = 0.7};	
	local textColorShadow = {x = 0, y = 0, z = 0, w = 0.5};
	local textColorSoft = {x = 1, y = 1, z = 1, w = 0.5};
	if(controls.CityProductionName) then
		controls.CityProductionName:SetColor(textColor200, 0);
	end

	controls.CityName:SetColor(textColor, 0);
	controls.CityName:SetColor(textColorShadow, 1);
	controls.CityName:SetColor(textColorSoft, 2);
    
	--print("No city");
    	
	if city ~= nil then
		-- Update name
		local cityName = city:GetNameKey();
		local localizedCityName = Locale.ConvertTextKey(cityName);
		local convertedKey = Locale.ToUpper(localizedCityName);
		
		
	
		
		-- Update capital icon
		local isCapital = city:IsCapital() or Players[city:GetOriginalOwner()]:IsMinorCiv();
		if (city:IsCapital() and not player:IsMinorCiv()) then		
			convertedKey = "[ICON_CAPITAL]" .. convertedKey;
		elseif city:IsSecondCapital() then
			convertedKey = "[ICON_FLOWER]" .. convertedKey
		end
		
			--------------------------------------------SP City Show City Focus--------------------------

		local cityOwner = Players[city:GetOwner()]
		
		if cityOwner:IsHuman() then	
			if city:IsForcedAvoidGrowth() then
			   convertedKey = convertedKey .. " [ICON_LOCKED]";	
			else
			   convertedKey = convertedKey	
			end
			
			local CityFocus = city:GetFocusType()	
			if CityFocus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_FOOD then
				convertedKey = convertedKey .. " [ICON_FOOD]";	
			elseif CityFocus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_PRODUCTION then
				convertedKey = convertedKey .. " [ICON_PRODUCTION]";	
			elseif CityFocus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_GOLD then
				convertedKey = convertedKey .. " [ICON_GOLD]";			
			elseif CityFocus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_SCIENCE then
				convertedKey = convertedKey .. " [ICON_RESEARCH]";
			elseif CityFocus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_CULTURE then
				convertedKey = convertedKey .. " [ICON_CULTURE]";	
			elseif CityFocus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_GREAT_PEOPLE then
				convertedKey = convertedKey .. " [ICON_GREAT_PEOPLE]";	
			elseif CityFocus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_FAITH then
				convertedKey = convertedKey .. " [ICON_PEACE]";	
			else
				convertedKey = convertedKey						
			end
			
			if city:IsNoAutoAssignSpecialists() then
			   convertedKey = convertedKey .. " [ICON_CHECKBOX]";	
			else
			   convertedKey = convertedKey	
			end
			
			
			--------------Indicate Unemployed Citizens			
			local slackerType = GameDefines.DEFAULT_SPECIALIST;
			local numSlackersInThisCity = city:GetSpecialistCount( slackerType );
			
			if numSlackersInThisCity > 0 then
			   convertedKey = convertedKey .. " [ICON_CITYBANNER_CITY_UNEMPLOYED]";	
			else
			   convertedKey = convertedKey	
			end
			
			
			
		end
	
	
	
	--------------------------------------------SP City Show City Focus END--------------------------
		
	
		
	
		
		
		if Players[Game.GetActivePlayer()]:IsObserver() then
			convertedKey = convertedKey .. " " .. Locale.ConvertTextKey(city:GetProductionNameKey())
			local iTurnsLeft = city:GetProductionTurnsLeft()
			if iTurnsLeft < 999 then
				convertedKey = convertedKey .. "(" .. iTurnsLeft .. ")"
			end
		end
		controls.CityName:SetText(convertedKey);
		
		if (isActivePlayerCity) then
		
		
		

		
		
			if (city:IsPuppet() and not player:MayNotAnnex()) then
				strToolTip = Locale.ConvertTextKey("TXT_KEY_CITY_ANNEX_TT");
			else
				strToolTip = Locale.ConvertTextKey("TXT_KEY_CITY_ENTER_CITY_SCREEN");		
			end
		elseif (isActiveTeamCity) then
			strToolTip = Locale.ConvertTextKey("TXT_KEY_CITY_TEAMMATE");
		elseif (Game.IsOption( GameOptionTypes.GAMEOPTION_ALWAYS_WAR )) then
			strToolTip = Locale.ConvertTextKey("TXT_KEY_ALWAYS_AT_WAR_WITH_CITY");
		elseif (player:IsMinorCiv()) then
			local strStatusTT = GetCityStateStatusToolTip(iActivePlayer, cityBanner.playerID, false);
			-- SP 援建点数：城邦条悬停时一并显示（外交威望已在城邦状态 tooltip 内）
			if (player.GetEconomicAidPoints ~= nil) then
				local iAidPoints = player:GetEconomicAidPoints(iActivePlayer);
				if (iAidPoints > 0) then
					strStatusTT = strStatusTT .. "[NEWLINE][NEWLINE]" .. Locale.ConvertTextKey("TXT_KEY_POP_CSTATE_AID_SPEND", iAidPoints);
				end
			end
			strToolTip = strToolTip .. strStatusTT;	
			controls.StatusIconBG:SetToolTipString(strStatusTT);
			controls.StatusIcon:SetToolTipString(strStatusTT);
		elseif (not Teams[Game.GetActiveTeam()]:IsHasMet(player:GetTeam())) then
			strToolTip = Locale.ConvertTextKey("TXT_KEY_HAVENT_MET");
		else
			strToolTip = Locale.ConvertTextKey("TXT_KEY_TALK_TO_PLAYER");
		end
		
		if (Teams[Game.GetActiveTeam()]:IsAtWar(player:GetTeam())) then
			strToolTip = strToolTip .. "[NEWLINE]----------------[NEWLINE]"
			strToolTip = strToolTip .. player:GetWarmongerPreviewString(city:GetOwner());
			if (city:GetOriginalOwner() ~= city:GetOwner()) then
				strToolTip = strToolTip .. "[NEWLINE]----------------[NEWLINE]"
				strToolTip = strToolTip .. player:GetLiberationPreviewString(city:GetOriginalOwner());
			end
		end
		
		local eReligion = city:GetReligiousMajority();
		
		if (eReligion >= 0) then
			local religion = GameInfo.Religions[eReligion];
			IconHookup( religion.PortraitIndex, 32, religion.IconAtlas, controls.ReligiousIcon );
			IconHookup( religion.PortraitIndex, 32, religion.IconAtlas, controls.ReligiousIconShadow );
		end	
		
		local religionToolTip = "";
		if(GetReligionTooltip) then
			religionToolTip = GetReligionTooltip(city);
		end	
		
		if (religionToolTip ~= "") then
			strToolTip = strToolTip .. "[NEWLINE]----------------[NEWLINE]" .. religionToolTip;
		end
		controls.BannerButton:SetToolTipString(strToolTip);
	
		if (controls.ReligiousIcon ~= nil) then
			controls.ReligiousIcon:SetToolTipString(religionToolTip);
		end		
			
		local bHasReligion = (eReligion >= 0);
		if (controls.ReligiousIcon ~= nil) then
			controls.ReligiousIconContainer:SetHide(not bHasReligion);
		end
		
		DoResizeBanner(controls);

		-- Connected to capital?
		if (isActiveTeamCity) then
			if (not city:IsCapital() and player:IsCapitalConnectedToCity(city) and not city:IsBlockaded()) then
				controls.ConnectedIcon:SetHide(false);
				controls.ConnectedIcon:SetToolTipString(Locale.ConvertTextKey("TXT_KEY_CITY_CONNECTED"));
			else
				controls.ConnectedIcon:SetHide(true);
			end
		end
			
		-- Blockaded
		if (city:IsBlockaded()) then
			controls.BlockadedIcon:SetHide(false);
			controls.BlockadedIcon:SetToolTipString(Locale.ConvertTextKey("TXT_KEY_CITY_BLOCKADED"));
		else
			controls.BlockadedIcon:SetHide(true);
		end
		
		-- Being Razed
		if (city:IsRazing()) then
			controls.RazingIcon:SetHide(false);
			controls.RazingIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_CITY_BURNING", tostring(city:GetRazingTurns()) ));
		else
			controls.RazingIcon:SetHide(true);
		end
		
		-- In Resistance
		if (city:IsResistance()) then
			controls.ResistanceIcon:SetHide(false);
			controls.ResistanceIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_CITY_RESISTANCE", tostring(city:GetResistanceTurns()) ));
		else
			controls.ResistanceIcon:SetHide(true);
		end

		-- Puppet Status
		if (city:IsPuppet()) then
			controls.PuppetIcon:SetHide(false);
			
			if(isActivePlayerCity) then
				local estimatedLevel = city:DecideCorruptionLevelForNormalCity(city:GetCorruptionScore()) - GameInfoTypes["CORRUPTION_LV0"];
				local tip = Locale.ConvertTextKey("TXT_KEY_CITY_PUPPET")
				if estimatedLevel >= 0 then
					tip = tip .. "[NEWLINE]" .. Locale.ConvertTextKey("TXT_KEY_CITYBANNER_CORRUPTION_ANNEX_PUPPET_LEVEL_PREVIEW", estimatedLevel)
				end
				controls.PuppetIcon:SetToolTipString(tip);
			else
				controls.PuppetIcon:SetToolTipString(Locale.ConvertTextKey("TXT_KEY_CITY_PUPPET_OTHER"));
			end
		else
			controls.PuppetIcon:SetHide(true);
		end
		
		-- Occupation Status
		if (city:IsOccupied() and not city:IsNoOccupiedUnhappiness()) then
			controls.OccupiedIcon:SetHide(false);
			controls.OccupiedIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_CITY_OCCUPIED"));
		else
			controls.OccupiedIcon:SetHide(true);
		end



		-------------------------------------------- 新增-----------------------------------------
		if  city:HasPlague()  then  
		    local plagueID = city:GetPlagueType()
			local plague = GameInfo.Plagues[plagueID]
			controls.PlagueIcon:SetHide(false);
			controls.PlagueIcon:SetText(plague.IconString)
			--controls.PlagueIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_PM_CITY_PLAGUED", iTurns));
			controls.PlagueIcon:LocalizeAndSetToolTip("TXT_KEY_CITYBANNER_HEALTH_TEXT_TT_PLAGUE", plague.IconString, plague.Description, city:GetPlagueTurns())
		else
			controls.PlagueIcon:SetHide(true);
		end


		-------------------------------------------- end-----------------------------------------

		
		
		
		
		-------------------------------------------- SP City Levels & Sizes & Resource Demend Icon-----------------------------------------
		local cityOwner = Players[city:GetOwner()]
		
		if city:GetPopulation() > 0 and cityOwner:IsHuman() and controls.CityIcon_NOUTILITY ~= nil then
		
			if not city:CanGrowNormally() then
				local strNoUtilityTT = Locale.ConvertTextKey( "TXT_KEY_CITY_NO_UTILITY_HELP");
				-- WHO resolution: the city keeps part of its surplus even without the building
				local iWHOKept = (Game.GetLeagueWHOSanitationFoodKeptPercent and Game.GetLeagueWHOSanitationFoodKeptPercent()) or 0;
				if iWHOKept > 0 then
					strNoUtilityTT = strNoUtilityTT .. "[NEWLINE]" .. Locale.ConvertTextKey("TXT_KEY_WHO_FOOD_KEPT_HELP", iWHOKept);
				end
				controls.CityIcon_NOUTILITY:SetHide(false);
				controls.CityIcon_NOUTILITY:SetToolTipString(strNoUtilityTT);
			else
				controls.CityIcon_NOUTILITY:SetHide(true);
			end
		
			if city:IsHasBuilding(GameInfoTypes["BUILDING_CITY_SIZE_GLOBAL"])then
				controls.CityIcon_TOWN:SetHide(true);
				controls.CityIcon_SMALL:SetHide(true);
				controls.CityIcon_MEDIUM:SetHide(true);			
				controls.CityIcon_LARGE:SetHide(true);					
				controls.CityIcon_XL:SetHide(true);					
				controls.CityIcon_XXL:SetHide(true);		
				controls.CityIcon_GLOBAL:SetHide(false);
				controls.CityIcon_GLOBAL:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_SIZE_GLOBAL_HELP"));
							
			elseif city:IsHasBuilding(GameInfoTypes["BUILDING_CITY_SIZE_XXL"])then
				controls.CityIcon_TOWN:SetHide(true);
				controls.CityIcon_SMALL:SetHide(true);
				controls.CityIcon_MEDIUM:SetHide(true);			
				controls.CityIcon_LARGE:SetHide(true);					
				controls.CityIcon_XL:SetHide(true);					
				controls.CityIcon_XXL:SetHide(false);		
				controls.CityIcon_GLOBAL:SetHide(true);				
				controls.CityIcon_XXL:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_SIZE_XXL_HELP"));
				
			elseif city:IsHasBuilding(GameInfoTypes["BUILDING_CITY_SIZE_XL"])then
				controls.CityIcon_TOWN:SetHide(true);
				controls.CityIcon_SMALL:SetHide(true);
				controls.CityIcon_MEDIUM:SetHide(true);			
				controls.CityIcon_LARGE:SetHide(true);					
				controls.CityIcon_XL:SetHide(false);					
				controls.CityIcon_XXL:SetHide(true);		
				controls.CityIcon_GLOBAL:SetHide(true);
				controls.CityIcon_XL:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_SIZE_XL_HELP"));
				
			elseif city:IsHasBuilding(GameInfoTypes["BUILDING_CITY_SIZE_LARGE"])then
				controls.CityIcon_TOWN:SetHide(true);
				controls.CityIcon_SMALL:SetHide(true);
				controls.CityIcon_MEDIUM:SetHide(true);			
				controls.CityIcon_LARGE:SetHide(false);					
				controls.CityIcon_XL:SetHide(true);					
				controls.CityIcon_XXL:SetHide(true);		
				controls.CityIcon_GLOBAL:SetHide(true);
				controls.CityIcon_LARGE:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_SIZE_LARGE_HELP"));
				
			elseif city:IsHasBuilding(GameInfoTypes["BUILDING_CITY_SIZE_MEDIUM"])then
				controls.CityIcon_TOWN:SetHide(true);
				controls.CityIcon_SMALL:SetHide(true);
				controls.CityIcon_MEDIUM:SetHide(false);			
				controls.CityIcon_LARGE:SetHide(true);					
				controls.CityIcon_XL:SetHide(true);					
				controls.CityIcon_XXL:SetHide(true);		
				controls.CityIcon_GLOBAL:SetHide(true);
				controls.CityIcon_MEDIUM:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_SIZE_MEDIUM_HELP"));
				
			elseif city:IsHasBuilding(GameInfoTypes["BUILDING_CITY_SIZE_SMALL"])then
				controls.CityIcon_TOWN:SetHide(true);
				controls.CityIcon_SMALL:SetHide(false);
				controls.CityIcon_MEDIUM:SetHide(true);			
				controls.CityIcon_LARGE:SetHide(true);					
				controls.CityIcon_XL:SetHide(true);					
				controls.CityIcon_XXL:SetHide(true);		
				controls.CityIcon_GLOBAL:SetHide(true);
				controls.CityIcon_SMALL:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_SIZE_SMALL_HELP"));
				
			elseif city:IsHasBuilding(GameInfoTypes["BUILDING_CITY_SIZE_TOWN"])then
				controls.CityIcon_TOWN:SetHide(false);
				controls.CityIcon_SMALL:SetHide(true);
				controls.CityIcon_MEDIUM:SetHide(true);			
				controls.CityIcon_LARGE:SetHide(true);					
				controls.CityIcon_XL:SetHide(true);					
				controls.CityIcon_XXL:SetHide(true);		
				controls.CityIcon_GLOBAL:SetHide(true);				
				controls.CityIcon_TOWN:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_SIZE_TOWN_HELP"));
										
			end
		end
		
		
		


	
	
		if cityOwner:IsHuman() and controls.CityIcon_Lv1 ~= nil then
			
			controls.CityIcon_Lv1:SetHide(true);
			controls.CityIcon_Lv2:SetHide(true);
			controls.CityIcon_Lv3:SetHide(true);
			controls.CityIcon_Lv4:SetHide(true);
			controls.CityIcon_Lv5:SetHide(true);
			controls.CityIcon_NOAC:SetHide(true);

			local iCityLevel = city:GetCorruptionLevel()
			local sCityLevelIconTT = getCorruptionScoreReport(player, city)
			if iCityLevel == GameInfoTypes["CORRUPTION_LV1"] then
				controls.CityIcon_Lv1:SetHide(false);
				controls.CityIcon_Lv1:SetToolTipString(sCityLevelIconTT .. Locale.ConvertTextKey( "TXT_KEY_BUILDING_CITY_HALL_LV1_HELP"));
			elseif iCityLevel == GameInfoTypes["CORRUPTION_LV2"] then
				controls.CityIcon_Lv2:SetHide(false);
				controls.CityIcon_Lv2:SetToolTipString(sCityLevelIconTT .. Locale.ConvertTextKey("TXT_KEY_BUILDING_CITY_HALL_LV2_HELP"));
			elseif iCityLevel == GameInfoTypes["CORRUPTION_LV3"] then
				controls.CityIcon_Lv3:SetHide(false);
				controls.CityIcon_Lv3:SetToolTipString(sCityLevelIconTT .. Locale.ConvertTextKey("TXT_KEY_BUILDING_CITY_HALL_LV3_HELP"));
			elseif iCityLevel == GameInfoTypes["CORRUPTION_LV4"] then
				controls.CityIcon_Lv4:SetHide(false);
				controls.CityIcon_Lv4:SetToolTipString(sCityLevelIconTT .. Locale.ConvertTextKey("TXT_KEY_BUILDING_CITY_HALL_LV4_HELP"));
			elseif iCityLevel == GameInfoTypes["CORRUPTION_LV5"] then
				controls.CityIcon_Lv5:SetHide(false);
				controls.CityIcon_Lv5:SetToolTipString(sCityLevelIconTT .. Locale.ConvertTextKey("TXT_KEY_BUILDING_CITY_HALL_LV5_HELP"));
			end
			
			local iAntiCorruptionBuildingID = getAntiCorruptionBuildingID(player, iCityLevel)
			if iAntiCorruptionBuildingID ~= -1 and not city:IsHasBuilding(iAntiCorruptionBuildingID) then
				controls.CityIcon_NOAC:SetHide(false);
			end
			
			
			if city:GetResourceDemanded(true) ~= -1 and city:GetWeLoveTheKingDayCounter() <= 0 then
--				local ResourceDemand = city:GetResourceDemanded()
				local pResourceInfo = GameInfo.Resources[city:GetResourceDemanded()];
				controls.CityIcon_ResurceDemand:SetText( pResourceInfo.IconString )
				controls.CityIcon_ResurceDemand:SetToolTipString(Locale.ConvertTextKey("TXT_KEY_CITYVIEW_RESOURCE_DEMANDED_TT"));
				controls.CityIcon_ResurceDemand:SetHide(false);
			else
				controls.CityIcon_ResurceDemand:SetHide(true);
			end

		end
			
		
		
		
		-------------------------------------------- Local Happiness (SP) -----------------------------------------
		if controls.HappinessIcon ~= nil then
			if isActivePlayerCity and city.GetLocalHappiness ~= nil then
				local function UpdateLocalHappinessDisplay()
					local pPlayer = Players[cityBanner.playerID]
					if pPlayer == nil then
						return
					end
					local pCity = pPlayer:GetCityByID(cityBanner.cityID)
					if pCity == nil or pCity.GetLocalHappiness == nil then
						return
					end
					local iLocalHappiness = pCity:GetLocalHappiness()
					local strHappinessColor = "[COLOR:90:245:90:255]"
					if iLocalHappiness <= 0 then
						strHappinessColor = "[COLOR:255:120:120:255]"
					end
					controls.HappinessIcon:SetText("[ICON_HAPPINESS_1]" .. strHappinessColor .. tostring(iLocalHappiness) .. "[/COLOR]")
					controls.HappinessIcon:SetToolTipString(GetLocalHappinessTooltip(pCity))
				end
				if controls.HappinessIcon.RegisterCallback ~= nil and cityBanner.bLocalHappinessMouseEnter == nil then
					cityBanner.bLocalHappinessMouseEnter = true
					controls.HappinessIcon:RegisterCallback(Mouse.eMouseEnter, UpdateLocalHappinessDisplay)
				end
				UpdateLocalHappinessDisplay()
				controls.HappinessIcon:SetHide(false)
			else
				controls.HappinessIcon:SetHide(true)
			end
		end
		-------------------------------------------- SP City Levels & Sizes & Resource Demend Icon END-----------------------------------------	
		
		
	
		
		if(bHasSpy) then
			controls.SpyIcon:SetHide(false);
			if (isActivePlayerCity) then
				controls.SpyIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_SPY_YOUR_CITY_TT", strSpyRank, strSpyName, city:GetName(), strSpyRank, strSpyName);
			elseif (player:IsMinorCiv()) then
				controls.SpyIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_SPY_CITY_STATE_TT", strSpyRank, strSpyName, city:GetName(), strSpyRank, strSpyName);			
			else
				controls.SpyIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_SPY_OTHER_CIV_TT", strSpyRank, strSpyName, city:GetName(), strSpyRank, strSpyName, strSpyRank, strSpyName);
			end
		else
			controls.SpyIcon:SetHide(true);
		end

		if(bHasDiplomat) then
			controls.DiplomatIcon:SetHide(false);
			controls.DiplomatIcon:LocalizeAndSetToolTip("TXT_KEY_CITY_DIPLOMAT_OTHER_CIV_TT", strSpyRank, strSpyName, city:GetName(), strSpyRank, strSpyName, strSpyRank, strSpyName);
		else
			controls.DiplomatIcon:SetHide(true);
		end




--------------------------------------------------------------------------------Focus Status-----------------------------------------------------------------------------------------------
		if (isActiveTeamCity) then
			controls.FocusFoodIcon:SetHide(true);
			controls.FocusProdIcon:SetHide(true);
			controls.FocusGoldIcon:SetHide(true);
			controls.FocusGPIcon:SetHide(true);
			controls.FocusScienceIcon:SetHide(true);
			controls.FocusCultureIcon:SetHide(true);
			controls.FocusFaithIcon:SetHide(true);
			controls.NoGrowthIcon:SetHide(true);
			focus = city:GetFocusType()
			if (focus ~= CityAIFocusTypes.NO_CITY_AI_FOCUS_TYPE) then
				if (focus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_FOOD) then
					controls.FocusFoodIcon:SetHide(false);
					controls.FocusFoodIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_FOCUS_FOOD" ));
				else
					controls.FocusFoodIcon:SetHide(true);
				end
				if (focus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_PRODUCTION) then
					controls.FocusProdIcon:SetHide(false);
					controls.FocusProdIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_FOCUS_PROD" ));
				else
					controls.FocusProdIcon:SetHide(true);
				end
				if (focus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_GOLD) then
					controls.FocusGoldIcon:SetHide(false);
					controls.FocusGoldIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_FOCUS_GOLD" ));
				else
					controls.FocusGoldIcon:SetHide(true);
				end
				if (focus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_GREAT_PEOPLE) then
					controls.FocusGPIcon:SetHide(false);
					controls.FocusGPIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_FOCUS_GP" ));
				else
					controls.FocusGPIcon:SetHide(true);
				end
				if (focus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_SCIENCE) then
					controls.FocusScienceIcon:SetHide(false);
					controls.FocusScienceIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_FOCUS_SCIENCE" ));
				else
					controls.FocusScienceIcon:SetHide(true);
				end
				if (focus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_CULTURE) then
					controls.FocusCultureIcon:SetHide(false);
					controls.FocusCultureIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_FOCUS_CULTURE" ));
				else
					controls.FocusCultureIcon:SetHide(true);
				end
				if (focus == CityAIFocusTypes.CITY_AI_FOCUS_TYPE_FAITH) then
					controls.FocusFaithIcon:SetHide(false);
					controls.FocusFaithIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_FOCUS_FAITH" ));
				else
					controls.FocusFaithIcon:SetHide(true);
				end
			end
			if (city:IsForcedAvoidGrowth()) then
				controls.NoGrowthIcon:SetHide(false);
				controls.NoGrowthIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_NOGROWTH" ));
			end
		end

		-- No Growth Status
		if (city:IsOccupied() and not city:IsNoOccupiedUnhappiness()) then
			controls.OccupiedIcon:SetHide(false);
			controls.OccupiedIcon:SetToolTipString(Locale.ConvertTextKey( "TXT_KEY_CITY_OCCUPIED"));
		else
			controls.OccupiedIcon:SetHide(true);
		end


--------------------------------------------------------------------------------Focus Status-----END----------------------------------------------------------------------







		
		controls.IconsStack:ReprocessAnchoring();



		-- Update strength
		local cityStrengthStr = math.floor(city:GetStrengthValue() / 100);
		
		local garrisonedUnit = city:GetGarrisonedUnit();
		if garrisonedUnit == nil then
			if isActiveTeamCity then
				controls.GarrisonFrame:SetHide(true);
			end	
		end
		
		controls.CityStrength:SetText(cityStrengthStr);
		
    	if isActiveTeamCity then
			controls.EjectGarrison:SetHide(true);
		end

		UpdateRangeStrikeIcon(cityBanner);
		
		-- Update population
		local cityPopulation = math.floor(city:GetPopulation());
		controls.CityPopulation:SetText(cityPopulation);
		
		-- Update Growth Time
		if(controls.CityGrowth) then
			local cityGrowth = city:GetFoodTurnsLeft();
			
			if (city:IsFoodProduction() or city:FoodDifferenceTimes100() == 0) then
				cityGrowth = "-";
				controls.CityBannerRightBackground:SetToolTipString(Locale.ConvertTextKey("TXT_KEY_CITY_STOPPED_GROWING_TT", localizedCityName, cityPopulation));
			elseif city:FoodDifferenceTimes100() < 0 then
				cityGrowth = "[COLOR_WARNING_TEXT]-[ENDCOLOR]";
				controls.CityBannerRightBackground:SetToolTipString(Locale.ConvertTextKey("TXT_KEY_CITY_STARVING_TT",localizedCityName ));
			else
				controls.CityBannerRightBackground:SetToolTipString(Locale.ConvertTextKey("TXT_KEY_CITY_WILL_GROW_TT", localizedCityName, cityPopulation, cityPopulation+1, cityGrowth));
			end
			
			controls.CityGrowth:SetText(cityGrowth);
		end
		
		-- Update Production Time
		if(controls.BuildGrowth) then
			local buildGrowth = "-";
			
			if (city:IsProduction() and not city:IsProductionProcess()) then
				if (city:GetCurrentProductionDifferenceTimes100(false, false) > 0) then
					buildGrowth = city:GetProductionTurnsLeft();
				end
			end
			
			controls.BuildGrowth:SetText(buildGrowth);

		end
		
		-- Update Growth Meter
		if (controls.GrowthBar) then
			
			local iCurrentFood = city:GetFood();
			local iFoodNeeded = city:GrowthThreshold();
			local iFoodPerTurn = city:FoodDifference();
			local iCurrentFoodPlusThisTurn = iCurrentFood + iFoodPerTurn;
			
			local fGrowthProgressPercent = iCurrentFood / iFoodNeeded;
			local fGrowthProgressPlusThisTurnPercent = iCurrentFoodPlusThisTurn / iFoodNeeded;
			if (fGrowthProgressPlusThisTurnPercent > 1) then
				fGrowthProgressPlusThisTurnPercent = 1
			end
			
			controls.GrowthBar:SetPercent( fGrowthProgressPercent );
			controls.GrowthBarShadow:SetPercent( fGrowthProgressPlusThisTurnPercent );
			
		end
		
		-- Update Production Meter
		if (controls.ProductionBar) then
			
			local iCurrentProduction = city:GetProduction();
			local iProductionNeeded = city:GetProductionNeeded();
			local iProductionPerTurn = city:GetYieldRate(YieldTypes.YIELD_PRODUCTION);
			if (city:IsFoodProduction()) then
				iProductionPerTurn = iProductionPerTurn + city:GetYieldRate(YieldTypes.YIELD_FOOD) - city:FoodConsumption(true);
			end
			local iCurrentProductionPlusThisTurn = iCurrentProduction + iProductionPerTurn;
			
			local fProductionProgressPercent = iCurrentProduction / iProductionNeeded;
			local fProductionProgressPlusThisTurnPercent = iCurrentProductionPlusThisTurn / iProductionNeeded;
			if (fProductionProgressPlusThisTurnPercent > 1) then
				fProductionProgressPlusThisTurnPercent = 1
			end
			
			controls.ProductionBar:SetPercent( fProductionProgressPercent );
			controls.ProductionBarShadow:SetPercent( fProductionProgressPlusThisTurnPercent );
		end

            -------------------------------------------------------------新增 Update Production Meter   2------------------------------------------------------------------------------- 
	if ( controls.CultureBar ) then
			local iCultureStored = city:GetJONSCultureStored();
			local iCultureNeeded = city:GetJONSCultureThreshold();
			local iCulturePerTurn = city:GetJONSCulturePerTurn();

			local iCultureStoredPlusThisTurn = iCultureStored + iCulturePerTurn;
			local fCultureProgressPercent = iCultureStored / iCultureNeeded;
			local fCultureProgressPlusThisTurnPercent = iCultureStoredPlusThisTurn / iCultureNeeded;
			if (fCultureProgressPlusThisTurnPercent > 1) then
					fCultureProgressPlusThisTurnPercent = 1;
			end

			controls.CultureBar:SetPercent( fCultureProgressPercent );
			controls.CultureBarShadow:SetPercent( fCultureProgressPlusThisTurnPercent );
			if iCulturePerTurn > 0 then
				controls.CultureGrowth:SetText(math.ceil( (iCultureNeeded-iCultureStored) / iCulturePerTurn ));
			else
				controls.CultureGrowth:SetText("-");
			end
		end


        -------------------------------------------------新增城市建造面板-------------------------------------------------------------
		-- Update Production Name
		local cityProductionName = city:GetProductionNameKey();
		if cityProductionName == nil or string.len(cityProductionName) == 0 then
			cityProductionName = "TXT_KEY_PRODUCTION_NO_PRODUCTION";
		end
		if (controls.CityProductionName) then
			convertedKey = Locale.ConvertTextKey(cityProductionName);
			controls.CityProductionName:SetText(convertedKey);

			if (controls.CityBannerLeftBackground) then
				-- 用闭包捕获 city 对象，避免依赖 Image 控件不支持的 GetVoid1/GetVoid2
				local thisCity = city
				controls.CityBannerLeftBackground:SetToolTipCallback( function()
					if not thisCity then return "" end
					
					local unitProduction = thisCity:GetProductionUnit()
					local buildingProduction = thisCity:GetProductionBuilding()
					local projectProduction = thisCity:GetProductionProject()
					local processProduction = thisCity:GetProductionProcess()

					-- 计算当前在建项目的建造进度（供左侧图标的黄色进度环使用）
					local progress, progressEnd = 0, 0
					if unitProduction ~= -1 or buildingProduction ~= -1 or projectProduction ~= -1 then
						local needed = thisCity:GetProductionNeeded() * 100
						if needed and needed > 0 then
							local change = thisCity:GetCurrentProductionDifferenceTimes100( false, false )
							local stored = thisCity:GetProductionTimes100() + thisCity:GetCurrentProductionDifferenceTimes100( false, true ) - change
							progress = stored / needed
							progressEnd = ( stored + change ) / needed
						end
					end
					
					if unitProduction ~= -1 then
						local index, atlas = UI.GetUnitPortraitIcon( unitProduction, thisCity:GetOwner() )
						local tip = GetHelpTextForUnit2( unitProduction )
						-- 通过 LuaEvent 触发 EUI_ItemTooltip 的 handler
						LuaEvents.EUI_ItemProgressTooltip.Call( tip, index, atlas, unitProduction, progress, progressEnd )
						return ""
					elseif buildingProduction ~= -1 then
						local building = GameInfo.Buildings[ buildingProduction ]
						local tip = GetHelpTextForBuilding( buildingProduction, false, false, thisCity:GetNumFreeBuilding(buildingProduction) > 0, thisCity )
						LuaEvents.EUI_ItemProgressTooltip.Call( tip, building and building.PortraitIndex, building and building.IconAtlas, nil, progress, progressEnd )
						return ""
					elseif projectProduction ~= -1 then
						local project = GameInfo.Projects[ projectProduction ]
						local tip = GetHelpTextForProject( projectProduction, true, thisCity )
						LuaEvents.EUI_ItemProgressTooltip.Call( tip, project and project.PortraitIndex, project and project.IconAtlas, nil, progress, progressEnd )
						return ""
					elseif processProduction ~= -1 then
						local process = GameInfo.Processes[ processProduction ]
						local tip = GetHelpTextForProcess( processProduction, true )
						LuaEvents.EUI_ItemProgressTooltip.Call( tip, process and process.PortraitIndex, process and process.IconAtlas, nil )
						return ""
					else
						local localizedCityName = Locale.ConvertTextKey( thisCity:GetNameKey() )
						local tip = Locale.ConvertTextKey( "TXT_KEY_CITY_NOT_PRODUCING", localizedCityName )
						LuaEvents.EUI_ItemProgressTooltip.Call( tip, nil, nil, nil )
						return ""
					end
				end )
			end
		end

		-- Update Production icon
		if controls.CityBannerProductionImage then
			local unitProduction = city:GetProductionUnit();
			local buildingProduction = city:GetProductionBuilding();
			local projectProduction = city:GetProductionProject();
			local processProduction = city:GetProductionProcess();
			local noProduction = false;

			if unitProduction ~= -1 then
				local portraitOffset, portraitAtlas = UI.GetUnitPortraitIcon(unitProduction, city:GetOwner());			
				if IconHookup( portraitOffset, 45, portraitAtlas, controls.CityBannerProductionImage ) then
					controls.CityBannerProductionImage:SetHide( false );
					--------------------------------------------------------
		           --local tip = GetHelpTextForUnit2(unitProduction)
					--ShowTextToolTipAndPicture3( tip,unitProduction ,portraitOffset, portraitAtlas)
					--controls.CityBannerProductionButton:SetToolTipType( "City_Tooltip" )
					--------------------------------------------------------
					
				else
					controls.CityBannerProductionImage:SetHide( true );
				end
				
				
			elseif buildingProduction ~= -1 then
				local thisBuildingInfo = GameInfo.Buildings[buildingProduction];
				if IconHookup( thisBuildingInfo.PortraitIndex, 45, thisBuildingInfo.IconAtlas, controls.CityBannerProductionImage ) then
					controls.CityBannerProductionImage:SetHide( false );
					
						
					--------------------------------------------------------
		          -- local tip = GetHelpTextForBuilding(buildingProduction)
					--ShowTextToolTipAndPicture4( tip,thisBuildingInfo.PortraitIndex, thisBuildingInfo.IconAtlas)
					-------------------------------------------------
					--controls.CityBannerProductionButton:SetToolTipType( "City_Tooltip" )
					
				else
					controls.CityBannerProductionImage:SetHide( true );
				end
				
				
			elseif projectProduction ~= -1 then
				local thisProjectInfo = GameInfo.Projects[projectProduction];
				if IconHookup( thisProjectInfo.PortraitIndex, 45, thisProjectInfo.IconAtlas, controls.CityBannerProductionImage ) then
					controls.CityBannerProductionImage:SetHide( false );
					
					--------------------------------------------------------
		           --- local tip = GetHelpTextForProject( projectProduction, true )
					---ShowTextToolTipAndPicture4( tip,thisProjectInfo.PortraitIndex, thisProjectInfo.IconAtlas)
					--------------------------------------------------------
					--controls.CityBannerProductionButton:SetToolTipType( "City_Tooltip" )
					
				else
					controls.CityBannerProductionImage:SetHide( true );
				end

			elseif processProduction ~= -1 then
				local thisProcessInfo = GameInfo.Processes[processProduction];
				if IconHookup( thisProcessInfo.PortraitIndex, 45, thisProcessInfo.IconAtlas, controls.CityBannerProductionImage ) then
					controls.CityBannerProductionImage:SetHide( false );
					
					--------------------------------------------------------
		           --local tip =  GetHelpTextForProcess( processProduction, true )
					---ShowTextToolTipAndPicture4( tip,thisProcessInfo.PortraitIndex, thisProcessInfo.IconAtlas)
					--------------------------------------------------------
						--controls.CityBannerProductionButton:SetToolTipType( "City_Tooltip" )		
				else
					controls.CityBannerProductionImage:SetHide( true );
				end
				
				
				
				
			else -- really should have an error texture
				controls.CityBannerProductionImage:SetHide(true);
			end
			
			
			if isActivePlayerCity then
    			controls.CityBannerProductionButton:RegisterCallback( Mouse.eLClick, OnProdClick );
    			controls.CityBannerProductionButton:SetVoids( city:GetID(), nil );
    			controls.BannerButton:SetDisabled( false );


			end


			
		end
		
		-- This is another player's banner instance
		if( controls.MinorIndicator and controls.StatusIcon ) then
		
			controls.StatusIcon:SetColor( textColor );
			local civType = player:GetCivilizationType();
			local civInfo = GameInfo.Civilizations[civType];

			if( player:IsMinorCiv() ) then

				SetUpMinorMeter(iActivePlayer, cityBanner.playerID, controls, textColor );
				
				-- minor trait icon
				controls.StatusIcon:SetTexture( GameInfo.MinorCivTraits[ GameInfo.MinorCivilizations[ player:GetMinorCivType() ].MinorCivTrait ].TraitIcon );
				controls.StatusIcon:SetTextureOffsetVal( 0, 0 );

			else
				IconHookup( civInfo.PortraitIndex, 32, civInfo.AlphaIconAtlas, controls.StatusIcon );
				controls.StatusIcon:SetOffsetX( 0 );
				controls.StatusIconBG:SetHide( true );
            	controls.StatusMeterFrame:SetHide( true );
			end

			local pOriginalOwner = Players[ city:GetOriginalOwner() ];
			if( pOriginalOwner:IsMinorCiv() ) then
			
        		--if( city:IsPuppet() or city:IsOccupied() ) then
        		--if( pOriginalOwner ~= player ) then
			
            	local _, originalColor = pOriginalOwner:GetPlayerColors();
            	originalColor.w = 1;
            	
				civType = pOriginalOwner:GetCivilizationType();
				civInfo = GameInfo.Civilizations[civType];
				IconHookup( civInfo.PortraitIndex, 32, civInfo.AlphaIconAtlas, controls.MinorIndicator );
				
				controls.MinorIndicator:SetColor( originalColor );
				controls.MinorIndicator:SetHide( false );
			--    controls.MinorOccupiedSpacer:SetHide( false );
			--    controls.NameStack:SetOffsetX( -7 );
			else
			    controls.MinorIndicator:SetHide( true );
			 --   controls.MinorOccupiedSpacer:SetHide( true );
			 --   controls.NameStack:SetOffsetX( -3 );
			end
			
			controls.NameStack:CalculateSize();
			controls.NameStack:ReprocessAnchoring();
			
		end	
		
		-- Refresh the damage bar too
		RefreshCityDamage( cityBanner, city:GetDamage(), city:GetMaxHitPoints() );		
	end

	if(controls.NameStack)then
		controls.NameStack:CalculateSize();
		controls.NameStack:ReprocessAnchoring();
	end
	
	-- Icon-row marks must be added before IconsStack is laid out
	ApplyExtIcons(cityBanner);

	controls.IconsStack:CalculateSize();
	controls.IconsStack:ReprocessAnchoring();

	-- Right-side external marks: positions depend on the DoResizeBanner / NameStack results above, so this must stay at the end
	ApplyExtMarks(cityBanner);
end


----------------------------------------------------------------
----------------------------------------------------------------
function SetUpMinorMeter( iMajor, iMinor, controls, minorColor )
    
	controls.StatusMeterFrame:SetHide( false );
	controls.StatusIconBG:SetHide( false );
	controls.StatusIcon:SetOffsetX( 0 );
	controls.StatusIcon:SetColor( {x=1, y=1, z=1, w=1 } );
	
	-- If we're neutral, show the minor's own colors
	if (GetCityStateStatusType(iMajor, iMinor) == "MINOR_FRIENDSHIP_STATUS_NEUTRAL") then
		controls.StatusIcon:SetColor( minorColor );
		controls.StatusIconBG:SetHide( true );
    	controls.StatusIcon:SetOffsetX( -5 );
    end
	
	-- If INF is 0, don't bother showing the meter
	if (Players[iMinor]:GetMinorCivFriendshipWithMajor(iMajor) == 0) then
		controls.StatusMeterFrame:SetHide(true);
	end
	
	UpdateCityStateStatusUI(iMajor, iMinor, controls.PositiveStatusMeter, controls.NegativeStatusMeter, controls.StatusMeterMarker, controls.StatusIconBG);
end


-------------------------------------------------
-- On City Created
-------------------------------------------------
function OnCityCreated( hexPos, playerID, cityID, cultureType, eraType, continent, populationSize, size, fowState )
	local controlTable = {};
	local svStrikeButton = {};
	
	--If the player is on your team, display TeamCityBanner, otherwise display OtherCityBanner.
	local iActivePlayer = Game.GetActivePlayer();
	local iActiveTeam = Players[iActivePlayer]:GetTeam();
	local team = Players[playerID]:GetTeam();
	
	if( Instances[ playerID ] ~= nil and
	    Instances[ playerID ][ cityID ] ~= nil ) then
	    return;
    end
    
	if (SVInstances[playerID] == nil) then
		SVInstances[playerID] = {}
	end
    
    local gridPosX, gridPosY = ToGridFromHex( hexPos.x, hexPos.y );
		
	local isActiveType = false;
	if(iActiveTeam ~= team) then
	    controlTable = g_OtherIM:GetInstance();
	    controlTable.BannerButton:RegisterCallback( Mouse.eLClick, OnBannerClick );
	    controlTable.BannerButton:SetVoid1( gridPosX );
	    controlTable.BannerButton:SetVoid2( gridPosY );
	else
	    controlTable = g_TeamIM:GetInstance();
	    controlTable.BannerButton:RegisterCallback( Mouse.eLClick, OnBannerClick );
	    
	    controlTable.BannerButton:SetVoid1( gridPosX );
	    controlTable.BannerButton:SetVoid2( gridPosY );
	    
		controlTable.EjectGarrison:RegisterCallback( Mouse.eLClick, OnEjectGarrisonClick );		
		controlTable.EjectGarrison:SetVoid1(playerID);
		controlTable.EjectGarrison:SetVoid2(cityID);
		controlTable.CityRangeStrikeButton:RegisterCallback( Mouse.eLClick, OnCityRangeStrikeButtonClick );		
		controlTable.CityRangeStrikeButton:SetVoid1(playerID);
		controlTable.CityRangeStrikeButton:SetVoid2(cityID);
		
		svStrikeButton = g_SVStrikeIM:GetInstance();
		svStrikeButton.Anchor:SetWorldPosition( HexToWorld(hexPos) );
		svStrikeButton.CityRangeStrikeButton:RegisterCallback( Mouse.eLClick, OnCityRangeStrikeButtonClick );		
		svStrikeButton.CityRangeStrikeButton:SetVoid1(playerID);
		svStrikeButton.CityRangeStrikeButton:SetVoid2(cityID);
				
		SVInstances[playerID][cityID] = svStrikeButton;
		isActiveType = true;
	end
	
	local cityBanner = {
		playerID = playerID,
		cityID = cityID,
		IsActiveType = isActiveType,
		SubControls = controlTable,
		Hex = hexPos,
	};
	
	if (Instances[playerID] == nil) then
		Instances[playerID] = {}
	end
	
	Instances[playerID][cityID] = cityBanner;
	
	local HexPos = HexToWorld( hexPos );
	controlTable.Anchor:SetWorldPosition( VecAdd( HexPos, WorldPositionOffset ) );
	
	RefreshCityBanner(cityBanner, iActiveTeam, iActivePlayer);
	
	if fowState == BlackFog then
	    controlTable.Anchor:SetHide( true );
    else
	    controlTable.Anchor:SetHide( false );
	end
	
end
Events.SerialEventCityCreated.Add( OnCityCreated );

-------------------------------------------------------------------------------
-- Check the banner to see if it needs to be rebuilt (active player change)
-------------------------------------------------------------------------------
function CheckCityBannerRebuild( instance, iActiveTeam, iActivePlayer )
		
	local cityTeam = Players[instance.playerID]:GetTeam();		
	
    -- If the city banner was instanced for the active team and now its not or vice versa, rebuild the banner
	local bWantActive = cityTeam == iActiveTeam;	
	if (instance.IsActiveType ~= bWantActive) then
		-- rebuild the banner
		local controlTable = {};
		local gridPosX, gridPosY = ToGridFromHex( instance.Hex.x, instance.Hex.y );
		local worldPos = HexToWorld( instance.Hex );
	
		local bWasHidden = instance.SubControls.Anchor:IsHidden();
		-- print("Rebuilding banner for player: " .. tostring(instance.playerID) .. " city: " .. tostring(instance.cityID) .. " from active = " .. tostring(instance.IsActiveType) .. " to active = " .. tostring(bWantActive));
		
		if (not bWantActive) then
			-- If we don't want the 'active' style, then it must have been active.
			-- Release the old one
			if (instance.SubControls ~= nil) then
				g_TeamIM:ReleaseInstance( instance.SubControls );
			end
			if (SVInstances[instance.playerID] ~= nil) then
				local svInstance = SVInstances[instance.playerID][instance.cityID];
				if svInstance ~= nil then
					g_SVStrikeIM:ReleaseInstance( svInstance );
				end
				SVInstances[instance.playerID][instance.cityID] = nil;
			end
		    -- Create the new, non-active banner
			controlTable = g_OtherIM:GetInstance();
			controlTable.BannerButton:RegisterCallback( Mouse.eLClick, OnBannerClick );
			controlTable.BannerButton:SetVoid1( gridPosX );
			controlTable.BannerButton:SetVoid2( gridPosY );			
		else
			-- Release the old one
			if (instance.SubControls ~= nil) then
				g_OtherIM:ReleaseInstance( instance.SubControls );
			end
			
			-- Create the new active banner
			controlTable = g_TeamIM:GetInstance();
			controlTable.BannerButton:RegisterCallback( Mouse.eLClick, OnBannerClick );
	    
		    controlTable.BannerButton:SetVoid1( gridPosX );
		    controlTable.BannerButton:SetVoid2( gridPosY );
	    
			controlTable.EjectGarrison:RegisterCallback( Mouse.eLClick, OnEjectGarrisonClick );		
			controlTable.EjectGarrison:SetVoid1(instance.playerID);
			controlTable.EjectGarrison:SetVoid2(instance.cityID);
			controlTable.CityRangeStrikeButton:RegisterCallback( Mouse.eLClick, OnCityRangeStrikeButtonClick );		
			controlTable.CityRangeStrikeButton:SetVoid1(instance.playerID);
			controlTable.CityRangeStrikeButton:SetVoid2(instance.cityID);
		
			if (SVInstances[instance.playerID] == nil) then
				SVInstances[instance.playerID] = {}
			end
			
		    local svInstance = SVInstances[instance.playerID][instance.cityID];
		    if svInstance ~= nil then
				g_SVStrikeIM:ReleaseInstance( svInstance );
			end
					
			local svStrikeButton = {};
			svStrikeButton = g_SVStrikeIM:GetInstance();
			svStrikeButton.Anchor:SetWorldPosition( worldPos );
			svStrikeButton.CityRangeStrikeButton:RegisterCallback( Mouse.eLClick, OnCityRangeStrikeButtonClick );		
			svStrikeButton.CityRangeStrikeButton:SetVoid1(instance.playerID);
			svStrikeButton.CityRangeStrikeButton:SetVoid2(instance.cityID);
		
			SVInstances[instance.playerID][instance.cityID] = svStrikeButton;			
		end
		
		controlTable.Anchor:SetWorldPosition( VecAdd( worldPos, WorldPositionOffset ) );
	
		-- Attach
		instance.SubControls = controlTable;
		-- Set the new active type flag
		instance.IsActiveType = bWantActive;
		
		RefreshCityBanner(instance, iActiveTeam, iActivePlayer);

		-- Keep the hidden state	
		controlTable.Anchor:SetHide( bWasHidden );
	end
end

-------------------------------------------------
-- Change the width of the banner so it looks good with the length of the city name
-------------------------------------------------
function DoResizeBanner(BannerInstance)

	-- Just in case
	BannerInstance.NameStack:CalculateSize();
	BannerInstance.NameStack:ReprocessAnchoring();

	local iWidth = BannerInstance.NameStack:GetSizeX();
		
	-- If this control doesn't exist, then we're using the active player banner as opposed to the other player.
	-- NOTE:	There are rare instances when the active player will change (hotseat, autoplay) so just checking
	--			the active player is not good enough.
	if (BannerInstance.CityBannerBaseFrame == nil) then
		iWidth = iWidth + 60;	-- Offset for human player's banners

		BannerInstance.CityBannerBackgroundIcon:SetSizeX(iWidth);
		BannerInstance.CityBannerButtonGlow:SetSizeX(iWidth);
		BannerInstance.CityBannerButtonBase:SetSizeX(iWidth);
		
	else
		iWidth = iWidth + 10;	-- Offset for other player's banners
		BannerInstance.CityBannerBaseFrame:SetSizeX(iWidth);
	end

	BannerInstance.BannerButton:SetSizeX(iWidth);
	BannerInstance.CityBannerBackground:SetSizeX(iWidth);
	BannerInstance.CityBannerBackgroundHL:SetSizeX(iWidth);
	
	BannerInstance.BannerButton:ReprocessAnchoring();
	BannerInstance.NameStack:ReprocessAnchoring();
end


-------------------------------------------------
-- On City Update
-------------------------------------------------
function OnCityUpdate()
	-- Update all cities
	local iActivePlayer = Game.GetActivePlayer();
	local iActiveTeam = Players[iActivePlayer]:GetTeam();
	
	-- TODO: Refresh only visible city banners?
	for i, v in pairs(Instances) do
		for iCities, vCities in pairs(v) do
			RefreshCityBanner(vCities, iActiveTeam, iActivePlayer);
		end
	end
end
Events.SerialEventCityInfoDirty.Add(OnCityUpdate);

-- ExtMark API: callers can trigger a full refresh from this point on
g_ExtRefreshAll = OnCityUpdate;

-------------------------------------------------
-- On City Destroyed
-------------------------------------------------
function OnCityDestroyed(hexPos, playerID, cityID, newPlayerID)
	
	local playerTable = Instances[ playerID ];
	local banner = playerTable[ cityID ];
	
	local active_team = Players[Game.GetActivePlayer()]:GetTeam();
	local team = Players[playerID]:GetTeam();
	
	if(active_team ~= team) 
	then
	    g_OtherIM:ReleaseInstance( banner.SubControls );
    else
	    g_TeamIM:ReleaseInstance( banner.SubControls );
	    
	    if (SVInstances[playerID] ~= nil) then
			local svInstance = SVInstances[playerID][cityID];
			if svInstance ~= nil then
				g_SVStrikeIM:ReleaseInstance( svInstance );
				SVInstances[playerID][cityID] = nil;
			end
		end
    end
	
	playerTable[cityID] = nil;
	
end
Events.SerialEventCityDestroyed.Add(OnCityDestroyed);
Events.SerialEventCityCaptured.Add(OnCityDestroyed);

-------------------------------------------------
-- Refresh the City Damage bar
-------------------------------------------------
function RefreshCityDamage(instance, iDamage, iMaxDamage)
	
	if instance == nil then
	    return;
    end
	
	local iHealthPercent = 1 - (iDamage / iMaxDamage);

    instance.SubControls.CityBannerHealthBar:SetPercent(iHealthPercent);
    
	---- Health bar color based on amount of damage
	local tBarColor = {};
	
    if iHealthPercent > 0.66 then
        tBarColor.x = 0;
        tBarColor.y = 1;
        tBarColor.z = 0;
        tBarColor.w = 1;
        instance.SubControls.CityBannerHealthBar:SetFGColor( tBarColor );
    elseif iHealthPercent > 0.33 then
        tBarColor.x = 1;
        tBarColor.y = 1;
        tBarColor.z = 0;
        tBarColor.w = 1;
        instance.SubControls.CityBannerHealthBar:SetFGColor( tBarColor );
    else
        tBarColor.x = 1;
        tBarColor.y = 0;
        tBarColor.z = 0;
        tBarColor.w = 1;
        instance.SubControls.CityBannerHealthBar:SetFGColor( tBarColor );
    end
    
    -- Show or hide the Health Bar as necessary
    if (iDamage == 0) then
		--print("Damage is 0, hiding health bar")
		instance.SubControls.CityBannerHealthBarBase:SetHide( true );
		instance.SubControls.CityBannerHealthBar:SetHide( true );
	else
		--print("Damage is NOT 0, showing health bar")
		instance.SubControls.CityBannerHealthBarBase:SetHide( false );
		instance.SubControls.CityBannerHealthBar:SetHide( false );
    end

end


-------------------------------------------------
-- On City Set Damage
-------------------------------------------------
function OnCitySetDamage(iPlayerID, iCityID, iDamage, iPreviousDamage)
	
	local playerTable = Instances[ iPlayerID ];
	local instance = playerTable[ iCityID ];
	local city = Players[iPlayerID]:GetCityByID(iCityID);
	
	if (instance ~= nil) then
		local iMaxHitPoints = 200;
		-- It is possible that the city is gone by now, but the banner still exists as messages are played back
		-- Get the max hit points from the city, but if it is not there get the global max.
		if (city ~= nil) then
			iMaxHitPoints = city:GetMaxHitPoints();
		else
			iMaxHitPoints = GameDefines["MAX_CITY_HIT_POINTS"];
		end
		 
		RefreshCityDamage(instance, iDamage, iMaxHitPoints);
	end
end
Events.SerialEventCitySetDamage.Add(OnCitySetDamage);


-------------------------------------------------
-- On Specific City changed
-------------------------------------------------
function OnSpecificCityInfoDirty(iPlayerID, iCityID, eUpdateType)
	
	if (eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_BANNER or
	    eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_ENEMY_IN_RANGE or
	    eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_GARRISON) then
		
		local playerTable = Instances[ iPlayerID ];
		if playerTable == nil then
			return;
		end
		
		local instance = playerTable[ iCityID ];
		if instance == nil then
			return;
		end
						
		if (eUpdateType == CityUpdateTypes.CITY_UPDATE_TYPE_ENEMY_IN_RANGE) then
			UpdateRangeStrikeIcon(instance);
		else		
			local iActivePlayer = Game.GetActivePlayer();
			local iActiveTeam = Players[iActivePlayer]:GetTeam();
			RefreshCityBanner(instance, iActiveTeam, iActivePlayer);
		end		
	end
	
end
Events.SpecificCityInfoDirty.Add(OnSpecificCityInfoDirty);


------------------------------------------------------------
------------------------------------------------------------
function OnHexFogEvent( hexPos, fowType, bWholeMap )
    if( bWholeMap ) then
        for playerID,playerTable in pairs( Instances ) do
            for cityID,instance in pairs( playerTable ) do
                if( fowType == BlackFog ) then
                    instance.SubControls.Anchor:SetHide( true );
                elseif( fowType == GreyFog ) then
                    instance.SubControls.Anchor:SetHide( false );
                else
                    instance.SubControls.Anchor:SetHide( false );
                end
            end
        end
    else
        local gridPosX, gridPosY = ToGridFromHex( hexPos.x, hexPos.y );
		local plot = Map.GetPlot( gridPosX, gridPosY );
		if plot ~= nil then
			local city = plot:GetPlotCity();
			if city ~= nil then
				local cityID = city:GetID();
				local player = city:GetOwner();
				if player ~= -1 then
					local playerTable = Instances[ player ];
					if playerTable then
						local instance = playerTable[ cityID ];
						if instance then
							if fowType == BlackFog  then
								instance.SubControls.Anchor:SetHide( true );
							else
								local garrisonedUnit = city:GetGarrisonedUnit();
								if garrisonedUnit and not UnitMoving(garrisonedUnit:GetOwner(), garrisonedUnit:GetID()) then
									GarrisonComplete( instance, city );
								end
								instance.SubControls.Anchor:SetHide( false );
							end
						end
					end
				end
			end
		end
	end
end
Events.HexFOWStateChanged.Add( OnHexFogEvent );

-------------------------------------------------
-- On City Range Strike Button Selected
-------------------------------------------------
function OnCityRangeStrikeButtonClick( PlayerID, CityID )
	local player = Players[PlayerID];
	if (player == nil) then
		print("Invalid player");
		return;
	end
	
	local city = player:GetCityByID(CityID);

	if (player:GetID() ~= Game.GetActivePlayer()) then
		print("Not my player!");
		return;
	end

	if (city == nil) then
		print("No city!");
		return;
	end;
	
	UI.SetInterfaceMode(InterfaceModeTypes.INTERFACEMODE_CITY_RANGE_ATTACK);
	UI.ClearSelectionList();
	UI.SelectCity( city );

	Events.InitCityRangeStrike( PlayerID, CityID );
end


function OnInitCityRangeStrike( PlayerID, CityID )

	local player = Players[PlayerID];
	if (player == nil) then
		print("Invalid player");
		return;
	end
	
	local city = player:GetCityByID(CityID);

	if (player:GetID() ~= Game.GetActivePlayer()) then
		print("Not my player!");
		return;
	end

	if (city == nil) then
		print("No city!");
		return;
	end;

	UI.SelectCity( city );
	UI.SetInterfaceMode(InterfaceModeTypes.INTERFACEMODE_CITY_RANGE_ATTACK);
end
Events.InitCityRangeStrike.Add( OnInitCityRangeStrike );




------------------------------------------------------------
-- OnEjectGarrisonClick - kick out the city's garrison!
------------------------------------------------------------
function OnEjectGarrisonClick ( PlayerID, CityID )
	
	local player = Players[PlayerID];
	if (player == nil) then
		print("Invalid player");
		return;
	end
	
	local city = player:GetCityByID(CityID);

	if (player:GetID() ~= Game.GetActivePlayer()) then
		print("Not my player!");
		return;
	end

	if (city == nil) then
		print("No city!");
		return;
	end;

	local unit = city:GetGarrisonedUnit();
	if (unit == nil) then
		print("No unit!");
		return;
	end;
	
	UI.SetPlaceUnit(unit);
	UI.SetInterfaceMode(InterfaceModeTypes.INTERFACEMODE_PLACE_UNIT);
	OnCityUpdate();
	UI.HighlightCanPlacePlots(unit, city:Plot());
end

------------------------------------------------------------
------------------------------------------------------------
function LeaderSelected( ePlayer )

	if not Players[Game.GetActivePlayer()]:IsTurnActive() or Game.IsProcessingMessages() then
		return;
	end

	local player = Players[ePlayer];
    if player:IsHuman() then
        Events.OpenPlayerDealScreenEvent( ePlayer );
    else
        UI.SetRepeatActionPlayer(ePlayer);
        UI.ChangeStartDiploRepeatCount(1);
    	player:DoBeginDiploWithHuman();
	end
end

------------------------------------------------------------
------------------------------------------------------------
function OnBannerClick( x, y )
	local plot = Map.GetPlot( x, y );
	if plot then
		local playerID = plot:GetOwner();
		local player = Players[playerID];
		local bActivePlayerObserver = Players[Game.GetActivePlayer()]:IsObserver()

		-- Active player city
		if playerID == Game.GetActivePlayer() 
		or bActivePlayerObserver
		then
			-- Puppets are special
			if plot:GetPlotCity():IsPuppet() 
			and not player:MayNotAnnex() 
			and not bActivePlayerObserver
			then
				local popupInfo = {
						Type = ButtonPopupTypes.BUTTONPOPUP_ANNEX_CITY,
						Data1 = plot:GetPlotCity():GetID(),
						Data2 = -1,
						Data3 = -1,
						Option1 = false,
						Option2 = false;
					}
				Events.SerialEventGameMessagePopup(popupInfo);
			else
				UI.DoSelectCityAtPlot( plot );
			end
			
		-- Other player, which has been met
		elseif (Teams[Game.GetActiveTeam()]:IsHasMet(player:GetTeam())) then
			
			if player:IsMinorCiv() then
				UI.DoSelectCityAtPlot( plot );
			else
				LeaderSelected( playerID );
			end
		end
	end
end

------------------------------------------------------------
------------------------------------------------------------
function GarrisonComplete( cityBanner, pCity )
	local active_team = Players[Game.GetActivePlayer()]:GetTeam();
	local team = Players[cityBanner.playerID]:GetTeam();
	
	local controls = cityBanner.SubControls;
	if active_team == team then
		controls.GarrisonFrame:SetHide(false);
	end	
end

-------------------------------------------------
-- On Unit Garrison
-------------------------------------------------
function OnUnitGarrison( playerID, unitID, bGarrisoned )
	if bGarrisoned and not UnitMoving(playerID, unitID) then
		local player = Players[ playerID ];
		local unit = player:GetUnitByID( unitID );
		local cityBanners = Instances[ playerID ];
		if unit ~= nil and cityBanners ~= nil then
			local city = unit:GetGarrisonedCity();
			if city ~= nil then
				local banner = cityBanners[city:GetID()];
				if banner ~= nil then
					GarrisonComplete( banner, city );
				end
			end
		end
	end
end
Events.UnitGarrison.Add( OnUnitGarrison );

-------------------------------------------------
-- On Unit Move Queue Changed
-------------------------------------------------
function OnUnitMoveQueueChanged( playerID, unitID, bRemainingMoves )
	if not bRemainingMoves then
		local player = Players[ playerID ];
		local unit = player:GetUnitByID( unitID );
		local cityBanners = Instances[ playerID ];
		if unit ~= nil and cityBanners ~= nil and unit:IsGarrisoned() then
			local city = unit:GetGarrisonedCity();
			if city ~= nil then
				local banner = cityBanners[city:GetID()];
				if banner ~= nil then
					GarrisonComplete( banner, city );
				end
			end
		end
	end
end
Events.UnitMoveQueueChanged.Add( OnUnitMoveQueueChanged );

-------------------------------------------------
-------------------------------------------------
function OnProdClick( cityID, prodName )
	local playerID = Game.GetActivePlayer();
	local activePlayer = Players[playerID]
	local city = activePlayer:GetCityByID(cityID);
	if city and not city:IsPuppet() then
		local popupInfo = {
				Type = ButtonPopupTypes.BUTTONPOPUP_CHOOSEPRODUCTION,
				Data1 = cityID,
				Data2 = -1,
				Data3 = -1,
				Option1 = false,
				Option2 = false;
			}
		Events.SerialEventGameMessagePopup(popupInfo);
		-- send production popup message
	end
end

------------------------------------------------------------
------------------------------------------------------------
function OnInterfaceModeChanged(oldInterfaceMode, newInterfaceMode)
	local disableBanners = newInterfaceMode ~= InterfaceModeTypes.INTERFACEMODE_SELECTION;
	for iPlayer, playerCityBanners in pairs(Instances) do
		for iCity, cityBanner in pairs(playerCityBanners) do
			cityBanner.SubControls.BannerButton:SetDisabled(disableBanners);
			cityBanner.SubControls.BannerButton:EnableToolTip(not disableBanners);
		end
	end
end
Events.InterfaceModeChanged.Add(OnInterfaceModeChanged);

------------------------------------------------------------
------------------------------------------------------------
function OnStrategicViewStateChanged(bStrategicView, bCityBanners)
	local bShowBanners = bCityBanners or not bStrategicView;
	Controls.CityBanners:SetHide(not bShowBanners);
	Controls.StrategicViewStrikeButtons:SetHide(bShowBanners);
end
Events.StrategicViewStateChanged.Add(OnStrategicViewStateChanged);

----------------------------------------------------------------
-- 'Active' (local human) player has changed
----------------------------------------------------------------
function OnCityBannerActivePlayerChanged( iActivePlayer, iPrevActivePlayer )

	local iActiveTeam = Players[iActivePlayer]:GetTeam();
	-- Update all cities
	for i, v in pairs(Instances) do
		for iCities, vCities in pairs(v) do
			CheckCityBannerRebuild(vCities, iActiveTeam, iActivePlayer);
		end
	end
end
Events.GameplaySetActivePlayer.Add(OnCityBannerActivePlayerChanged);

------------------------------------------------------------
------------------------------------------------------------
function HideGarrisonRing(iX, iY, bHide)

	local pPlot = Map.GetPlot( iX, iY );
	if pPlot ~= nil then
		local pCity = pPlot:GetPlotCity();
		if pCity ~= nil then
			local cityID = pCity:GetID();
			local playerID = pCity:GetOwner();
			if playerID ~= -1 then
				-- Only the active team has a Garrison ring			
				local eActiveTeam = Players[Game.GetActivePlayer()]:GetTeam();
				local eCityTeam = Players[playerID]:GetTeam();
	
				if eActiveTeam == eCityTeam then			
					local playerTable = Instances[ playerID ];
					if playerTable then
						local pBannerInstance = playerTable[ cityID ];
						if pBannerInstance ~= nil then					
							if (bHide) then
								pBannerInstance.SubControls.GarrisonFrame:SetHide(true);
							else
								-- Only show it if we really need to
								local garrisonedUnit = pCity:GetGarrisonedUnit();
								if garrisonedUnit ~= nil then
									pBannerInstance.SubControls.GarrisonFrame:SetHide(false);
								end							
							end
						end
					end
				end
			end
		end
	end
end
------------------------------------------------------------
------------------------------------------------------------
function OnCombatBegin( attackerPlayerID,
                        attackerUnitID,
                        attackerUnitDamage,
                        attackerFinalUnitDamage,
                        attackerMaxHitPoints,
                        defenderPlayerID,
                        defenderUnitID,
                        defenderUnitDamage,
                        defenderFinalUnitDamage,
                        defenderMaxHitPoints, 
                        bContinuation,
                        attackerX,
                        attackerY,
                        defenderX,
                        defenderY )
    print( "CityBanner CombatBegin" );                        
				
	HideGarrisonRing(attackerX, attackerY, true);
	HideGarrisonRing(defenderX, defenderY, true);
end
Events.RunCombatSim.Add( OnCombatBegin );


------------------------------------------------------------
------------------------------------------------------------
function OnCombatEnd( attackerPlayerID,
                      attackerUnitID,
                      attackerUnitDamage,
                      attackerFinalUnitDamage,
                      attackerMaxHitPoints,
                      defenderPlayerOD,
                      defenderUnitID,
                      defenderUnitDamage,
                      defenderFinalUnitDamage,
                      defenderMaxHitPoints,
                      attackerX,
                      attackerY,
					  defenderX,
                      defenderY )
                         
    print( "CityBanner CombatEnd" );                        
    
	HideGarrisonRing(attackerX, attackerY, false);
	HideGarrisonRing(defenderX, defenderY, false);
end
Events.EndCombatSim.Add( OnCombatEnd );

--------------------------------------------------------------
-- The active player's turn has begin, make sure their range strike icons are correct
--------------------------------------------------------------
function OnActivePlayerTurnStart()

	local iPlayerID = Game.GetActivePlayer();
	local playerTable = Instances[ iPlayerID ];
	if playerTable == nil then
		return;
	end
	
    local pPlayer = Players[iPlayerID];
    if (pPlayer ~= nil) then
        if (pPlayer:IsAlive()) then
            for cityIndex = 0, pPlayer:GetNumCities() - 1, 1
            do
    			local pCity = pPlayer:GetCityByID( cityIndex );
    			if ( pCity ~= nil ) then
					local pBannerInstance = playerTable[ pCity:GetID() ];
					if (pBannerInstance ~= nil) then
						UpdateRangeStrikeIcon(pBannerInstance);
					end									
    			end
            end
        end
    end	
	
end
Events.ActivePlayerTurnStart.Add( OnActivePlayerTurnStart );

------------------------------------------------------------
-- scan for all cities when we are loaded
-- this keeps the banners from disappearing on hotload
------------------------------------------------------------

if( ContextPtr:IsHotLoad() ) then
    local i = 0;
    local player = Players[i];
    while player ~= nil 
    do
        if( player:IsAlive() )
        then
            for cityIndex = 0, player:GetNumCities() - 1, 1
            do
    			local city = player:GetCityByID( cityIndex );
    			if( city ~= nil )
    			then
    				OnCityCreated( ToHexFromGrid( Vector2( city:GetX(), city:GetY() ) ), player:GetID(), city:GetID() );
    			end
            end
        end

        i = i + 1;
        player = Players[i];
    end
end
	