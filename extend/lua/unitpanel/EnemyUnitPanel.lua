-------------------------------------------------
-- Enemy Unit Panel Screen 
-------------------------------------------------
include( "IconSupport" );
include( "InstanceManager" );
include( "FunctionUtilities" ); ---新增

local g_MyCombatDataIM = InstanceManager:new( "UsCombatInfo", "Text", Controls.MyCombatResultsStack );
local g_TheirCombatDataIM = InstanceManager:new( "ThemCombatInfo", "Text", Controls.TheirCombatResultsStack );

local g_EnemyPromotionIM  = InstanceManager:new( "EnemyPromotionInstance", "UnitPromotionImage", Controls.EnemyPromotionStack1 );
local g_EnemyPromotionIM2 = InstanceManager:new( "EnemyPromotionInstance", "UnitPromotionImage", Controls.EnemyPromotionStack2 );

local g_NumButtons = 12;
local g_lastUnitID = -1;		-- Used to determine if a different pUnit has been selected.

-- local maxUnitHitPoints = GameDefines["MAX_HIT_POINTS"];

local defaultErrorTextureSheet = "TechAtlasSmall.dds";
local nullOffset = Vector2( 0, 0 );

local g_iPortraitSize = Controls.UnitPortrait:GetSize().x;

local g_bWorldMouseOver = true;
local g_bShowPanel = false;




function SetName(name)

	name = Locale.ToUpper(name);

	-- Same font logic as the selected-unit panel: use TwCenMT24 and shrink
	-- only when the rendered text is wider than the name box.
	Controls.UnitName:SetText(name);
	Controls.UnitName:SetHide(false);
	Controls.LongUnitName:SetHide(true);
	Controls.ReallyLongUnitName:SetHide(true);

	Controls.UnitName:SetFontByName("TwCenMT24");
	local name_length = Controls.UnitName:GetSizeVal();
	if (name_length > (280 - 50)) then
		Controls.UnitName:SetFontByName("TwCenMT20");
		name_length = Controls.UnitName:GetSizeVal();
		if (name_length > (280 - 50)) then
			Controls.UnitName:SetFontByName("TwCenMT14");
		end
	end
end

--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
function UpdateCityPortrait( pCity )

	if pCity == nil then
		return;
	end

	SetName(pCity:GetName());
	local playerID = pCity:GetOwner();
	local pPlayer = Players[playerID];
    local thisCivType = PreGame.GetCivilization( playerID );
    local thisCiv = GameInfo.Civilizations[thisCivType];

	--print("thisCiv.AlphaIconAtlas:"..tostring(thisCiv.AlphaIconAtlas))

	local textureOffset, textureAtlas = IconLookup( thisCiv.PortraitIndex, 32, thisCiv.AlphaIconAtlas );
	--Controls.UnitIcon:SetTexture( textureAtlas );
	--Controls.UnitIconShadow:SetTexture( textureAtlas );
	--Controls.UnitIcon:SetTextureOffset( textureOffset );
	--Controls.UnitIconShadow:SetTextureOffset( textureOffset );

    local iconColor, flagColor = pPlayer:GetPlayerColors();
	if pPlayer:IsMinorCiv() then
		flagColor, iconColor = iconColor, flagColor;
	end
	--Controls.UnitBackColor:SetColor( flagColor );
	--Controls.UnitIcon:SetColor( iconColor );

	IconHookup( 0, g_iPortraitSize, "ENEMY_CITY_ATLAS", Controls.UnitPortrait );
end


--------------------------------------------------------------------------------
-- Refresh Unit portrait and name
--------------------------------------------------------------------------------
function UpdateUnitPortrait( pUnit )

	if pUnit == nil then
		return;
	end

	local name = pUnit:GetName();
	
	-- Corps & Armee & Casualties 
	if     pUnit:IsHasPromotion(GameInfoTypes["PROMOTION_CORPS_2"])
	and GameInfo.Unit_FreePromotions{ UnitType = GameInfo.Units[pUnit:GetUnitType()].Type, PromotionType = "PROMOTION_CORPS_2" }() == nil
	then
	    if     pUnit:GetDomainType() == DomainTypes.DOMAIN_LAND then
		name = name .. " " .. Locale.ConvertTextKey("TXT_KEY_PROMOTION_CORPS_2");
	    elseif pUnit:GetDomainType() == DomainTypes.DOMAIN_SEA then
	      if GameInfo.Leader_Traits{ LeaderType = GameInfo.Leaders[Players[pUnit:GetOwner()]:GetLeaderType()].Type, TraitType = "TRAIT_FIGHT_WELL_DAMAGED" }()
	      and(GameInfo.Traits["TRAIT_FIGHT_WELL_DAMAGED"].PrereqPolicy == nil or (GameInfo.Traits["TRAIT_FIGHT_WELL_DAMAGED"].PrereqPolicy
	      and Players[pUnit:GetOwner()]:HasPolicy(GameInfoTypes[GameInfo.Traits["TRAIT_FIGHT_WELL_DAMAGED"].PrereqPolicy])))
	      then
		name = name .. " " .. Locale.ConvertTextKey("TXT_KEY_PROMOTION_CORPS_2_CF");
	      else
		name = name .. " " .. Locale.ConvertTextKey("TXT_KEY_PROMOTION_CORPS_2_ARMADA");
	      end
	    end
	elseif pUnit:IsHasPromotion(GameInfoTypes["PROMOTION_CORPS_1"])
	and GameInfo.Unit_FreePromotions{ UnitType = GameInfo.Units[pUnit:GetUnitType()].Type, PromotionType = "PROMOTION_CORPS_1" }() == nil
	then
	    if     pUnit:GetDomainType() == DomainTypes.DOMAIN_LAND then
		name = name .. " " .. Locale.ConvertTextKey("TXT_KEY_PROMOTION_CORPS_1");
	    elseif pUnit:GetDomainType() == DomainTypes.DOMAIN_SEA then
		name = name .. " " .. Locale.ConvertTextKey("TXT_KEY_PROMOTION_CORPS_1_FLEET");
	    end
	end
	
	
	
	SetName(name);
	
	local flagOffset, flagAtlas = UI.GetUnitFlagIcon(pUnit);

	local textureOffset, textureSheet = IconLookup( flagOffset, 32, flagAtlas );
	--Controls.UnitIcon:SetTexture( textureSheet );
	--Controls.UnitIconShadow:SetTexture( textureSheet );
	--Controls.UnitIcon:SetTextureOffset( textureOffset );
	--Controls.UnitIconShadow:SetTextureOffset( textureOffset );

	local pPlayer = Players[pUnit:GetOwner()];
    local iconColor, flagColor = pPlayer:GetPlayerColors();
	if pPlayer:IsMinorCiv() then
		flagColor, iconColor = iconColor, flagColor;
	end
	--Controls.UnitBackColor:SetColor( flagColor );
	--Controls.UnitIcon:SetColor( iconColor );

	local portraitOffset, portraitAtlas = UI.GetUnitPortraitIcon(pUnit);
	textureOffset, textureSheet = IconLookup( portraitOffset, g_iPortraitSize, portraitAtlas );
	if textureOffset == nil then
		textureSheet = defaultErrorTextureSheet;
		textureOffset = nullOffset;
	end
	Controls.UnitPortrait:SetTexture(textureSheet);
	Controls.UnitPortrait:SetTextureOffset(textureOffset);
end


--------------------------------------------------------------------------------
-- Refresh Unit promotions
--------------------------------------------------------------------------------
function UpdateUnitPromotions(pUnit)
	g_EnemyPromotionIM:ResetInstances();
	g_EnemyPromotionIM2:ResetInstances();

	if pUnit then
		-- Collect promotions; PEDIA_UNIT_CATEGORY promotions first
		local promotionList = {};
		for unitPromotion in GameInfo.UnitPromotions() do
			local unitPromotionID = unitPromotion.ID;
			if(pUnit:IsHasPromotion(unitPromotionID)  and unitPromotion.ShowInUnitPanel ~= 0 ) then
				table.insert( promotionList, unitPromotion );
			end
		end
		table.sort( promotionList, function(a, b)
			local aCategory = (a.PediaType == "PEDIA_UNIT_CATEGORY");
			local bCategory = (b.PediaType == "PEDIA_UNIT_CATEGORY");
			if aCategory ~= bCategory then
				return aCategory;
			end
			return a.ID < b.ID;
		end );
		-- Two rows, same split as the selected-unit panel:
		-- row 1 = attributes / shared / unit-category, row 2 = the rest
		for _, unitPromotion in ipairs( promotionList ) do
			local controlTable;
			if unitPromotion.PediaType == "PEDIA_ATTRIBUTES" or unitPromotion.PediaType == "PEDIA_SHARED" or unitPromotion.PediaType == "PEDIA_UNIT_CATEGORY" then
				controlTable = g_EnemyPromotionIM:GetInstance();
			else
				controlTable = g_EnemyPromotionIM2:GetInstance();
			end
			IconHookup( unitPromotion.PortraitIndex, 32, unitPromotion.IconAtlas, controlTable.UnitPromotionImage );
			local strToolTip = Locale.ConvertTextKey(unitPromotion.Description);
			strToolTip = strToolTip .. "[NEWLINE][NEWLINE]" .. Locale.ConvertTextKey(unitPromotion.Help);
			controlTable.UnitPromotionImage:SetToolTipString(strToolTip);
		end
	end
end


--------------------------------------------------------------------------------
-- Refresh City stats
--------------------------------------------------------------------------------
--function UpdateCityStats(pCity)
	
	-- Strength
	--local strength = math.floor(pCity:GetStrengthValue() / 100);
	
	--strength = strength .. " [ICON_STRENGTH]";
	--Controls.UnitStrengthBox:SetHide(false);
	--Controls.UnitStatStrength:SetText(strength);
	
	--Controls.UnitMovementBox:SetHide(true);
	--Controls.UnitRangedAttackBox:SetHide(true);
	
--end

--------------------------------------------------------------------------------
-- Refresh City stats
--------------------------------------------------------------------------------
function UpdateCityStats(pCity)
	
	-- Strength
	local hp = pCity:GetMaxHitPoints()
	local strength = math.floor(pCity:GetStrengthValue() / 100);
	local maxhp = pCity:GetMaxHitPoints();
	local currenthp =pCity:GetMaxHitPoints()-pCity:GetDamage();
	
	hp=currenthp.. "/" ..maxhp;

	strength = strength .. " [ICON_STRENGTH]";
	Controls.UnitStrengthBox:SetHide(false);
	Controls.UnitStatStrength:SetText(strength);
	
	--Controls.UnitMovementBox:SetHide(true);
	Controls.UnitMovementBox:SetHide(false);
	Controls.UnitStatMovement:SetText(hp);
	Controls.UnitStatNameMovement:SetText("[ICON_SILVER_FIST]");

	Controls.UnitRangedAttackBox:SetHide(true);	
	
end


--------------------------------------------------------------------------------
-- Refresh Unit stats
--------------------------------------------------------------------------------
function UpdateUnitStats(pUnit)
	
	-- Movement
	local move_denominator = GameDefines["MOVE_DENOMINATOR"];
	local moves_left = pUnit:MovesLeft() / move_denominator;
	local max_moves = pUnit:MaxMoves() / move_denominator;
	local ignore_terrain = pUnit:IgnoreTerrainCost() and "*" or " ";
	local szMoveStr = math.floor(moves_left) .. "/" .. math.floor(max_moves) .. ignore_terrain .. "[ICON_MOVES]";
	local szMoveStrText = Locale.ConvertTextKey("TXT_KEY_EUPANEL_MOVEMENT")

	Controls.UnitStatMovement:SetText(szMoveStr);
	Controls.UnitStatNameMovement:SetText(szMoveStrText);
	Controls.UnitMovementBox:SetHide(false);
	
	-- Strength
	local strength = 0;
	local range    = 0;
	if(pUnit:GetDomainType() == DomainTypes.DOMAIN_AIR) then
		strength = pUnit:GetBaseRangedCombatStrength();
		range    = pUnit:Range();
	else
		strength = pUnit:GetBaseCombatStrength();
	end
	if(strength > 0) then
		strength = (range > 0 and strength .. " [ICON_RANGE_STRENGTH]" .. range) or strength .. " [ICON_STRENGTH]";
		Controls.UnitStrengthBox:SetHide(false);
		Controls.UnitStatStrength:SetText(strength);
	else
		Controls.UnitStrengthBox:SetHide(true);
	end
	
	-- Ranged Strength
	local iRangedStrength = 0;
	if(pUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR) then
		iRangedStrength = pUnit:GetBaseRangedCombatStrength();
	else
		iRangedStrength = 0;
	end
	if(iRangedStrength > 0) then
		local ignore_LOS = pUnit:IsRangeAttackIgnoreLOS() and "*" or "";
		local szRangedStrength = iRangedStrength .. " [ICON_RANGE_STRENGTH]" .. pUnit:Range() .. ignore_LOS;
		Controls.UnitRangedAttackBox:SetHide(false);
		Controls.UnitStatRangedAttack:SetText(szRangedStrength);
	else
		Controls.UnitRangedAttackBox:SetHide(true);
	end
	
end


--------------------------------------------------------------------------------
-- Format our text please!
--------------------------------------------------------------------------------
function GetFormattedText(strLocalizedText, iValue, bForMe, bPercent, strOptionalColor)
	
	local strTextToReturn = "";
	local strNumberPart = Locale.ToNumber(iValue, "#.##");
	
	if (bPercent) then
		strNumberPart = strNumberPart .. "%";
		
		if (bForMe) then
			if (iValue > 0) then
				strNumberPart = "[COLOR_POSITIVE_TEXT]+" .. strNumberPart .. "[ENDCOLOR]";
			elseif (iValue < 0) then
				strNumberPart = "[COLOR_NEGATIVE_TEXT]" .. strNumberPart .. "[ENDCOLOR]";
			end
		else
			if (iValue < 0) then
				strNumberPart = "[COLOR_POSITIVE_TEXT]" .. strNumberPart .. "[ENDCOLOR]";
			elseif (iValue > 0) then
				strNumberPart = "[COLOR_NEGATIVE_TEXT]+" .. strNumberPart .. "[ENDCOLOR]";
			end
		end
		
		-- Bullet for my side
		if (bForMe) then
			strNumberPart = strNumberPart .. "[]";
		-- Bullet for their side
		else
			strNumberPart = "[]" .. strNumberPart;
		end
	end
	
	if (strOptionalColor ~= nil) then
		strNumberPart = strOptionalColor .. strNumberPart .. "[ENDCOLOR]";
	end
	
	-- Formatting for my side
	if (bForMe) then
		strTextToReturn = " :  " .. strNumberPart;
	-- Formatting for their side
	else
		strTextToReturn = strNumberPart .. "  : ";
	end
	
	return strTextToReturn;
	
end


--------------------------------------------------------------------------------
-- Hanoi CS UA helper: scale a fixed-damage value by the owning unit's inside-borders scale.
-- Mirrors the DLL's integer division (value * scale / 100, truncating toward zero) so the preview
-- matches the real combat result. Returns the value unchanged when there is nothing to scale.
--------------------------------------------------------------------------------
function GetCSUAScaledFixedDamage(pUnit, pPlot, iValue)
	if iValue == 0 or pUnit == nil or pPlot == nil then
		return iValue
	end
	local iScale = pUnit:GetCSUAFixedDamageScale(pPlot)
	if iScale == 100 then
		return iValue
	end
	local iResult = iValue * iScale / 100
	if iResult >= 0 then
		return math.floor(iResult)
	else
		return math.ceil(iResult)
	end
end

--------------------------------------------------------------------------------
-- Refresh Combat Odds
--------------------------------------------------------------------------------
function UpdateCombatOddsUnitVsCity(pMyUnit, pCity)
	
	--print("Updating city combat odds");
	
	g_MyCombatDataIM:ResetInstances();
	g_TheirCombatDataIM:ResetInstances();
	local interfaceMode = UI.GetInterfaceMode();  --Modified
	local melee = false;
	if interfaceMode == InterfaceModeTypes.INTERFACEMODE_ATTACK or interfaceMode == InterfaceModeTypes.INTERFACEMODE_MOVE_TO then
	   melee = true;
	end
	if (pMyUnit ~= nil) then
		
		local iMyPlayer = pMyUnit:GetOwner();
		local iTheirPlayer = pCity:GetOwner();
		local pMyPlayer = Players[iMyPlayer];
		local pTheirPlayer = Players[iTheirPlayer];
		
		local iMyStrength = 0;
		local iTheirStrength = 0;
		local bRanged = false;
		local iNumVisibleAAUnits = 0;
		local bInterceptPossible = false;
		
		local pFromPlot = pMyUnit:GetPlot();
		local pToPlot = pCity:Plot();

	
		-- Ranged Unit
		if (pMyUnit:IsRangedSupportFire() == false and pMyUnit:Range() > 0 and pMyUnit:GetBaseRangedCombatStrength() > 0 and melee == false) then --Modified
			iMyStrength = pMyUnit:GetMaxRangedCombatStrength(nil, pCity, true, true);
			bRanged = true;
			
		-- Melee Unit
		else
			iMyStrength = pMyUnit:GetMaxAttackStrength(pFromPlot, pToPlot, nil);
		end
		
		iTheirStrength = pCity:GetStrengthValue();
		
		if (iMyStrength > 0) then
			
			local pPlot = pCity:Plot();
			
			-- Start with logic of combat estimation
			local iMyDamageInflicted = 0;
			local iTheirDamageInflicted = 0;
			local iTheirFireSupportCombatDamage = 0;
			
			-- Ranged Strike
			if (bRanged) then
				iMyDamageInflicted = pMyUnit:GetRangeCombatDamage(nil, pCity, false);
				
				if (pPlot ~= nil and pCity ~= nil and pMyUnit ~= nil and pMyUnit:GetDomainType() == DomainTypes.DOMAIN_AIR) then
					iTheirDamageInflicted = pCity:GetAirStrikeDefenseDamage(pMyUnit, false);
					iNumVisibleAAUnits = pMyUnit:GetInterceptorCount(pPlot, nil, true, true);
					bInterceptPossible = true;
				end
				
			-- Normal Melee Combat
			else
				local pFireSupportUnit = pMyUnit:GetFireSupportUnit(pCity:GetOwner(), pPlot:GetX(), pPlot:GetY());
				if (pFireSupportUnit ~= nil) then
					iTheirFireSupportCombatDamage = pFireSupportUnit:GetRangeCombatDamage(pMyUnit, nil, false);
				end
				
				iMyDamageInflicted = pMyUnit:GetCombatDamage(iMyStrength, iTheirStrength, pMyUnit:GetDamage() + iTheirFireSupportCombatDamage, false, false, true);
				iTheirDamageInflicted = pMyUnit:GetCombatDamage(iTheirStrength, iMyStrength, pCity:GetDamage(), false, true, false);
				iTheirDamageInflicted = iTheirDamageInflicted + iTheirFireSupportCombatDamage;
				
			end

			--Fixed damage increase
			iMyDamageInflicted = iMyDamageInflicted + GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetDamageFixValueToCity(pCity))

		--------------------------------------------------新增抵扣的最终伤害--------------------------------------------------
			local iCityChangeDamage = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pCity:GetChangeDamageValue())
			if  iCityChangeDamage ~= 0 then
				iMyDamageInflicted= iMyDamageInflicted + iCityChangeDamage
				if iMyDamageInflicted < 0 then
				iMyDamageInflicted=0
				end
            end

			----------------------------------------------------------------------------------------------------------------------
			--------------------------------------------------新增抵扣的最终伤害--------------------------------------------------
			local iMyForcedDamage = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetForcedDamageValue())
			if  iMyForcedDamage ~= 0 then
			    if iMyForcedDamage > 0 then
			    iTheirDamageInflicted= iMyForcedDamage
				   end
				end

			local iMyChangeDamage = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetChangeDamageValue())
			if  iMyChangeDamage ~= 0 then
				iTheirDamageInflicted= iTheirDamageInflicted + iMyChangeDamage
				if iTheirDamageInflicted < 0 then
				iTheirDamageInflicted=0
				end
            end
			--------------------------------------------------end--------------------------------------------------

			-- Milan CS UA: mirror the DLL's damage-taken scale so the unit's predicted damage taken from
			-- the city matches the real resolution (the city itself is never protected by this effect).
			local iMilanUnitScale = pMyUnit:GetCSUADamageTakenScale(nil, pCity)
			if iMilanUnitScale ~= 100 then
				iTheirDamageInflicted = math.floor(iTheirDamageInflicted * iMilanUnitScale / 100)
			end

			-- City's max HP
			local maxCityHitPoints = pCity:GetMaxHitPoints();
			if (iMyDamageInflicted > maxCityHitPoints) then
				iMyDamageInflicted = maxCityHitPoints;
			end
			-- Unit's max HP
			local maxUnitHitPoints = pMyUnit:GetMaxHitPoints();
			if (iTheirDamageInflicted > maxUnitHitPoints) then
				iTheirDamageInflicted = maxUnitHitPoints;
			end
			
			local bTheirCityLoss = false;
			local bMyUnitLoss = false;
			-- Will their City be captured in combat?
			if (pCity:GetDamage() + iMyDamageInflicted >= maxCityHitPoints) then
				bCityLoss = true;
			end
			-- Will my Unit die in combat?
			if (pMyUnit:GetDamage() + iTheirDamageInflicted >= maxUnitHitPoints) then
				bMyUnitLoss = true;
			end
			
			-- now do the health bars
			
			DoUpdateHealthBars(maxUnitHitPoints, maxCityHitPoints, pMyUnit:GetDamage(), pCity:GetDamage(), iMyDamageInflicted, iTheirDamageInflicted)
			
			-- Now do text stuff
			
			local controlTable;
			local strText;
			local iModifier;

			Controls.RangedAttackIndicator:SetHide(true);
			Controls.SafeAttackIndicator:SetHide(true);
			Controls.RiskyAttackIndicator:SetHide(true);
			Controls.TotalVictoryIndicator:SetHide(true);
			Controls.MajorVictoryIndicator:SetHide(true);
			Controls.SmallVictoryIndicator:SetHide(true);
			Controls.SmallDefeatIndicator:SetHide(true);
			Controls.MajorDefeatIndicator:SetHide(true);
			Controls.TotalDefeatIndicator:SetHide(true);
			Controls.StalemateIndicator:SetHide(true);
			
			local strMyDamageTextColor = "White_Black";
			local strTheirDamageTextColor = "White_Black";
			-- Ranged attack
			if (bRanged) then
				Controls.RangedAttackIndicator:SetHide(false);
				Controls.RangedAttackButtonLabel:SetText(Locale.ToUpper(Locale.ConvertTextKey("TXT_KEY_INTERFACEMODE_RANGE_ATTACK")));
			-- Our unit is weak
			elseif (pMyUnit:GetDamage() > (maxUnitHitPoints / 2) and iTheirDamageInflicted > 0) then
				Controls.RiskyAttackIndicator:SetHide(false);
			-- They are doing at least as much damage to us as we're doing to them
			elseif (iTheirDamageInflicted >= iMyDamageInflicted) then
				Controls.RiskyAttackIndicator:SetHide(false);
			-- Safe (?) attack
			else
				Controls.SafeAttackIndicator:SetHide(false);
			end
				
			-- Ranged fire support
			if (iTheirFireSupportCombatDamage > 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_SUPPORT_DMG" );
				controlTable.Value:SetText( GetFormattedText( "", iTheirFireSupportCombatDamage, true, false ) );

				-- Also add an entry in their stack, so that the gaps match up
				controlTable = g_TheirCombatDataIM:GetInstance();
			end
			
			-- My Damage
			Controls.MyDamageValue:SetText("[COLOR_GREEN]" .. iMyDamageInflicted .. "[ENDCOLOR]");
			-- My Strength
			Controls.MyStrengthValue:SetText( Locale.ToNumber(iMyStrength / 100, "#.##"));
			
			-- Their Damage
			Controls.TheirDamageValue:SetText("[COLOR_RED]" .. iTheirDamageInflicted .. "[ENDCOLOR]");

			--------------------------------------------------新增抵扣的最终伤害--------------------------------------------------
			if  pCity:GetChangeDamageValue() ~= 0 then
				local ChangeDamageValue= pCity:GetChangeDamageValue()
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_CHANGE_DAMAGEVALUE_SUPPORT",ChangeDamageValue);
				controlTable.Value:SetText("");
            end
			

			
			-- Their Strength
			Controls.TheirStrengthValue:SetText( Locale.ToNumber(iTheirStrength / 100, "#.##") );
			local UnitFixDamageValue = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetDamageFixValueToCity(pCity))
            if UnitFixDamageValue ~= 0 then
                controlTable = g_MyCombatDataIM:GetInstance();
                controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_FIXVALUE_SP");
                controlTable.Value:SetText(": [COLOR_CYAN]".. UnitFixDamageValue .. "[ENDCOLOR]");
            end
			
			
			----------------------------------------------------------------------------
			-- 全局攻击加成以及境外加成
			----------------------------------------------------------------------------

		   -----------------------------------------------新增抵扣的最终伤害------------
		    local UnitChangeDamageValue = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetChangeDamageValue())
			if  UnitChangeDamageValue ~= 0 
			and pMyUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR 
			then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_CHANGE_DAMAGEVALUE_SUPPORT",UnitChangeDamageValue);
				controlTable.Value:SetText("");
			end

			local iModifier = pMyUnit:GetAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_CITIES_MOD");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Melee Attack Bouns
			if (not bRanged) then
				iModifier = pMyUnit:GetMeleeAttackModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_MELEE");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
				end
			end


			iModifier = pMyUnit:GetNumTimesDoFallBackThisTurn() * pMyUnit:GetDoFallBackAttackMod()
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_CAUSE_FALLBACK_MOD");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			iModifier = pMyUnit:GetNumAttacksMadeThisTurnAttackMod()*pMyUnit:GetNumAttacksMadeThisTurn();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_NUM_MOD");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			iModifier = pMyPlayer:GetTraitCityStateFriendshipModifier() + pMyUnit:GetAllyCityStateCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_CITY_STATE_FRENDSHIP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end
			--Extra Resouce and Happiness Bonus
			iModifier = pMyUnit:GetResourceCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RESOURCE_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			iModifier = pMyUnit:GetHappinessCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EXCESS_HAPINESS_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Different Religion Bonus (Attack)
			iModifier = pMyUnit:GetDifferentReligionAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DIFFERENT_RELIGION_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Golden Age Turn Bonus (Attack)
			iModifier = pMyUnit:GetGoldenAgeTurnAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLDEN_AGE_TURN_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Follower Count Bonus
			iModifier = pMyUnit:GetFollowerCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWER_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Following City Count Bonus
			iModifier = pMyUnit:GetFollowingCityCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWING_CITY_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			-- Nearby Unit Promotion modifier
			iModifier = pMyUnit:GetNearbyUnitPromotionBonus()
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_UNIT_PROMOTION_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			-- Area-effect promotion: nearby friendly unit gives combat modifier
			iModifier = pMyUnit:GetGiveCombatModToUnit();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GIVE_COMBAT_MOD_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			-- Nearby city combat modifier (NearbyCity / FriendlyCity / EnemyCity)
			iModifier = pMyUnit:GetNearbyCityBonusCombatMod();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NEARBY_CITY_COMBAT_MOD_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Gold/Culture/Faith Bonus
			iModifier = pMyUnit:GetGoldAttackBonus();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLD_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			iModifier = pMyUnit:GetCultureAttackBonus();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CULTURE_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			iModifier = pMyUnit:GetFaithAttackBonus();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FAITH_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增原始首都数量加成
			iModifier = pMyUnit:GetNumOriginalCapitalAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumOriginalCapital()>1 ) then
			 local inum =pMyPlayer:GetNumOriginalCapital()-1
			 if inum>GameDefines["ORIGINAL_CAPITAL_MODMAX"]   then
			 inum =GameDefines["ORIGINAL_CAPITAL_MODMAX"]
			 end 
			 iModifier = pMyUnit:GetNumOriginalCapitalAttackMod()* inum
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ORIGINAL_CAPITAL_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增黄金时代加成
			iModifier = pMyUnit:GoldenAgeModTotal();
			if (iModifier ~= 0 and  pMyPlayer:IsGoldenAge()) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GOLDENAGE_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

				------新增对高人口加成
			iModifier = pMyUnit:GetAntiHigherPopMod();
			if (iModifier ~= 0 and  pMyPlayer:GetTotalPopulation()<pTheirPlayer:GetTotalPopulation() ) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_TRAIT_LOW_POP_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增与首都同大陆加成
			  iModifier = pMyUnit:GetOnCapitalLandAttackMod();
			  if pMyPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pMyPlayer:GetCapitalCity():GetX(),pMyPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = pMyUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea == pCapitalArea) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_SAME_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end

			------新增与首都不同大陆加成
			  iModifier = pMyUnit:GetOutsideCapitalLandAttackMod();
			  if pMyPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pMyPlayer:GetCapitalCity():GetX(),pMyPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = pMyUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea ~= pCapitalArea) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_DIFFERENT_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end

			------新增剩余移动力加成
			iModifier = pMyUnit:MoveLfetAttackMod();
			if (iModifier ~= 0 and pMyUnit:MovesLeft()>0) then
			    iModifier = pMyUnit:MoveLfetAttackMod()* pMyUnit:MovesLeft() / GameDefines["MOVE_DENOMINATOR"]
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_MOVES_LEFT_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


		------新增已用移动力加成
			iModifier = pMyUnit:MoveUsedAttackMod();
			if (iModifier ~= 0 and  (pMyUnit:MaxMoves() > pMyUnit:MovesLeft())) then
			    iModifier = pMyUnit:MoveUsedAttackMod()* (pMyUnit:MaxMoves() - pMyUnit:MovesLeft())/ GameDefines["MOVE_DENOMINATOR"]
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_MOVES_USED_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增杰作数量加成
			iModifier = pMyUnit:GetNumWorkAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumGreatWorks()>0) then
			    iModifier =pMyUnit:GetNumWorkAttackMod()*pMyPlayer:GetNumGreatWorks()
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GREATWORK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增临近敌军数量加成
			iModifier = pMyUnit:GetNearNumEnemyAttackMod();
			local bonus = pMyUnit:GetNumEnemyAdjacent()
			iModifier =iModifier*bonus
			if (iModifier ~= 0 ) then			    	
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NUM_ENARBYENEMY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,true, true) );
			end
				
			------新增损失血量加成
			iModifier = pMyUnit:GetCurrentHitPointAttackMod();
			local Hitbonus = pMyUnit:GetMaxHitPoints()-pMyUnit:GetCurrHitPoints()
			if pMyUnit:GetMaxHitPoints()-pMyUnit:GetCurrHitPoints()>100 then
			Hitbonus =100
			end
			if (iModifier ~= 0 and Hitbonus~=0 ) then
			    iModifier =pMyUnit:GetCurrentHitPointAttackMod()*Hitbonus	
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_LEFT_HITPOINT_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,true, true) );
			end

			------新增世界奇观数量加成
			iModifier = pMyUnit:GetNumWonderAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumWorldWonders()>0) then
			    iModifier =pMyUnit:GetNumWonderAttackMod()*pMyPlayer:GetNumWorldWonders()
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_WORLDWONDER_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增间谍数量加成
			iModifier = pMyUnit:GetNumSpyAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumSpies()>0) then
			    iModifier =pMyUnit:GetNumSpyAttackMod()*pMyPlayer:GetNumSpies()
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_SPY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			iModifier = pMyUnit:GetOutsideFriendlyLandsModifier();
			if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_OUTSIDE_HOME_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end

			--Bonus from Death Unit
			iModifier = pMyUnit:GetAttackBonusFromDeathUnit();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DEATH_ATTACK_MODIFIER" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			-- City Attack bonus
			local iModifier = pMyUnit:CityAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				
				local textKey;
				if(iModifier >= 0) then
					textKey = "TXT_KEY_EUPANEL_ATTACK_CITIES";
				else
					textKey = "TXT_KEY_EUPANEL_ATTACK_CITIES_PENALTY";
				end
				
				controlTable.Text:LocalizeAndSetText( textKey );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			-- Extra Combat Percent
			iModifier = pMyUnit:GetExtraCombatPercent();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_EXTRA_PERCENT");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end
			-- Extra Combat Percent From Building
			iModifier = pMyUnit:GetCombatModifierFromBuilding();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_STRATEGIC_ENVIRONMENT_COMBAT_MOD");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end
			
			iModifier = pMyPlayer:GetFoundedReligionEnemyCityCombatMod(pPlot);
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ENEMY_CITY_BELIEF_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			-- Sapper unit modifier
			if (pMyUnit:IsNearSapper(pCity)) then
				iModifier = GameDefines["SAPPED_CITY_ATTACK_MODIFIER"];
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CITY_SAPPED" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			iModifier = pMyPlayer:GetTraitCityStateCombatModifier();
			if (iModifier ~= 0 and pTheirPlayer:IsMinorCiv()) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_CITY_STATE" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			-- 重复攻击加成
			iModifier = pMyUnit:GetMultiAttackBonusCity(pCity);
			if (iModifier ~= 0 ) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_MULTI_ATTACK_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			-- END
			
			if (not bRanged) then
				
				-- Crossing a River
				if (not pMyUnit:IsRiverCrossingNoPenalty()) then
					if (pMyUnit:GetPlot():IsRiverCrossingToPlot(pToPlot)) then
						iModifier = GameDefines["RIVER_ATTACK_MODIFIER"];

						if (iModifier ~= 0) then
							controlTable = g_MyCombatDataIM:GetInstance();
							controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_OVER_RIVER" );
							controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
						end
					end
				end
				

				-- Amphibious landing
				if (not pMyUnit:IsAmphib()) then
					if (not pToPlot:IsWater() and pMyUnit:GetPlot():IsWater() and pMyUnit:GetDomainType() == DomainTypes.DOMAIN_LAND) then
						iModifier = GameDefines["AMPHIB_ATTACK_MODIFIER"];

						if (iModifier ~= 0) then
							controlTable = g_MyCombatDataIM:GetInstance();
							controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_AMPHIBIOUS_ATTACK" );
							controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
						end
					end
				end
				
			else
				iModifier = pMyUnit:GetRangedAttackModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RANGED_ATTACK_MODIFIER" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end
			
			-- Great General bonus
			if (pMyUnit:IsNearGreatGeneral()) then
				iModifier = GetBonusEffect(pMyUnit) ---dll新增的光环效果
				controlTable = g_MyCombatDataIM:GetInstance();
				if (pMyUnit:GetDomainType() == DomainTypes.DOMAIN_LAND) then
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GG_NEAR" );
				else
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GA_NEAR" );
				end
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				
				-- Ignores Great General penalty
				if (pMyUnit:IsIgnoreGreatGeneralBenefit()) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_IGG");
					controlTable.Value:SetText(GetFormattedText(strText, -iModifier, true, true));
				end
			end
			
			-- Great General stacking bonus
			if (pMyUnit:GetGreatGeneralCombatModifier() ~= 0 and pMyUnit:IsStackedGreatGeneral()) then
				iModifier = pMyUnit:GetGreatGeneralCombatModifier();
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GG_STACKED" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			-- Reverse Great General modifier
			if (pMyUnit:GetReverseGreatGeneralModifier() ~= 0) then
				iModifier = pMyUnit:GetReverseGreatGeneralModifier();
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_REVERSE_GG_NEAR" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			-- Nearby improvement modifier
			if (pMyUnit:GetNearbyImprovementModifier() ~= 0) then
				iModifier = pMyUnit:GetNearbyImprovementModifier();
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_IMPROVEMENT_NEAR" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
-----------------------------------------------------额外buff--------------------------------------------------

			-- Damaged unit (cannot combine with other modifiers as it is multiplicative with them)
			iModifier = pMyUnit:GetDamageCombatModifier();
			if (iModifier ~= 0 ) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_UNITCOMBAT_DAMAGE_MODIFIER" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
--------------------------------------------------------------------------------------------------------------V
			-- Empire Unhappy
			iModifier = pMyUnit:GetUnhappinessCombatPenalty();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				
				if(pMyPlayer:IsEmpireVeryUnhappy()) then
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_VERY_UNHAPPY_PENALTY" );
				else
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_UNHAPPY_PENALTY" );
				
				end
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			-- Lack Strategic Resources
			iModifier = pMyUnit:GetStrategicResourceCombatPenalty();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_STRATEGIC_RESOURCE" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			-- Adjacent Modifier
			iModifier = pMyUnit:GetAdjacentModifier();
			if (iModifier ~= 0) then
				local bCombatUnit = true;
				if (pMyUnit:IsFriendlyUnitAdjacent(bCombatUnit)) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ADJACENT_FRIEND_UNIT_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end


			-- PerAdjacentUnitCombatModifier
			iModifier = pMyUnit:PerAdjacentUnitCombatModifier() + pMyUnit:PerAdjacentUnitCombatAttackMod();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				--local unitClassType = Locale.ConvertTextKey(GameInfo.UnitClasses[pTheirUnit:GetUnitClassType()].Description);
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_PER_ADJACENT_UNIT_COMBAT" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			
			-- Policy Attack bonus
			local iTurns = pMyPlayer:GetAttackBonusTurns();
			if (iTurns > 0) then
				iModifier = GameDefines["POLICY_ATTACK_BONUS_MOD"];
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_POLICY_ATTACK_BONUS", iTurns );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			---------------------------
			-- AIR INTERCEPT PREVIEW --
			---------------------------


			if (bInterceptPossible) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_AIR_INTERCEPT_WARNING1");
				controlTable.Value:SetText("");
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_AIR_INTERCEPT_WARNING2");
				controlTable.Value:SetText("");
			end
			if (iNumVisibleAAUnits > 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_VISIBLE_AA_UNITS", iNumVisibleAAUnits);
				controlTable.Value:SetText("");
			end
			-- Away From Capital Combat Modifier
			if (pMyPlayer:GetAwayFromCapitalCombatModifier() >0) then
				iModifier = pMyPlayer:GetAwayFromCapitalCombatModifier();
				local AFCmax = pMyPlayer:GetAwayFromCapitalCombatModifierMax();
				local pCapital = pMyPlayer:GetCapitalCity();
				local plotDistance = Map.PlotDistance(pMyUnit:GetX(), pMyUnit:GetY(), pCapital:GetX(), pCapital:GetY())
				iModifier = iModifier * plotDistance
				if (iModifier > AFCmax) then
					iModifier = AFCmax
				end
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_AFC_COMBAT_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
				end
			end
		end
	end
	
	
    Controls.MyCombatResultsStack:CalculateSize();
    Controls.TheirCombatResultsStack:CalculateSize();
    
    local sizeX = Controls.DetailsGrid:GetSizeX();
    Controls.DetailsGrid:DoAutoSize();
    Controls.DetailsGrid:SetSizeX( sizeX );
    Controls.DetailsSeperator:SetSizeY( Controls.DetailsGrid:GetSizeY() );
    Controls.DetailsGrid:ReprocessAnchoring();
end

function AddAttackStrengthBonusEntries(pAttacker, pDefender, pTargetPlot, pCombatDataIM, bForMe, bRanged)

	local iAttackerPlayer = pAttacker:GetOwner();
	local iDefenderPlayer = pDefender:GetOwner();
	local pAttackerPlayer = Players[iAttackerPlayer];
	local pDefenderPlayer = Players[iDefenderPlayer];
	local strText;
	local controlTable;
	local iModifier;

			if (not bRanged) then

				-- Crossing a River
				if (not pAttacker:IsRiverCrossingNoPenalty()) then
					if (pAttacker:GetPlot():IsRiverCrossingToPlot(pTargetPlot)) then
						iModifier = GameDefines["RIVER_ATTACK_MODIFIER"];

						if (iModifier ~= 0) then
							controlTable = pCombatDataIM:GetInstance();
							controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ATTACK_OVER_RIVER");
							controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
						end
					end
				end

				-- Amphibious landing
				if (not pAttacker:IsAmphib()) then
					if (not pTargetPlot:IsWater() and pAttacker:GetPlot():IsWater() and pAttacker:GetDomainType() == DomainTypes.DOMAIN_LAND) then
						iModifier = GameDefines["AMPHIB_ATTACK_MODIFIER"];

						if (iModifier ~= 0) then
							controlTable = pCombatDataIM:GetInstance();
							controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_AMPHIBIOUS_ATTACK");
							controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
						end
					end
				end

			end

			-- Great General bonus
			if (pAttacker:IsNearGreatGeneral()) then
				iModifier = pAttackerPlayer:GetGreatGeneralCombatBonus();
				iModifier = iModifier + pAttackerPlayer:GetTraitGreatGeneralExtraBonus();
				controlTable = pCombatDataIM:GetInstance();
				if (pAttacker:GetDomainType() == DomainTypes.DOMAIN_LAND) then
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_GG_NEAR");
				else
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_GA_NEAR");
				end
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));

				-- Ignores Great General penalty
				if (pAttacker:IsIgnoreGreatGeneralBenefit()) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_IGG");
					controlTable.Value:SetText(GetFormattedText(strText, -iModifier, bForMe, true));
				end
			end

			-- Great General stacked bonus
			if (pAttacker:GetGreatGeneralCombatModifier() ~= 0 and pAttacker:IsStackedGreatGeneral()) then
				iModifier = pAttacker:GetGreatGeneralCombatModifier();
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_GG_STACKED");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- Reverse Great General modifier
			if (pAttacker:GetReverseGreatGeneralModifier() ~= 0) then
				iModifier = pAttacker:GetReverseGreatGeneralModifier();
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_REVERSE_GG_NEAR");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- Nearby improvement modifier
			if (pAttacker:GetNearbyImprovementModifier() ~= 0) then
				iModifier = pAttacker:GetNearbyImprovementModifier();
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_IMPROVEMENT_NEAR");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- Damaged unit
			iModifier = pAttacker:GetDamageCombatModifier();
			if (iModifier ~= 0 ) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_UNITCOMBAT_DAMAGE_MODIFIER_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			-- Policy Attack bonus
			local iTurns = pAttackerPlayer:GetAttackBonusTurns();
			if (iTurns > 0) then
				iModifier = GameDefines["POLICY_ATTACK_BONUS_MOD"];
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_POLICY_ATTACK_BONUS", iTurns);
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- Flanking bonus
			if (not bRanged) then
				local iNumAdjacentFriends = pDefender:GetNumEnemyUnitsAdjacent(pAttacker);
				if (iNumAdjacentFriends > 0) then
					iModifier = iNumAdjacentFriends * GameDefines["BONUS_PER_ADJACENT_FRIEND"];

					local iFlankModifier = pAttacker:FlankAttackModifier();
					if (iFlankModifier ~= 0) then
						iModifier = iModifier * (100 + iFlankModifier) / 100;
					end

					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_FLANKING_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- Extra Combat Percent
			iModifier = pAttacker:GetExtraCombatPercent();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_EXTRA_PERCENT");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end
			-- Extra Combat Percent From Building
			iModifier = pAttacker:GetCombatModifierFromBuilding();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_STRATEGIC_ENVIRONMENT_COMBAT_MOD");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- City-State ally bonus: every CSUA combat strength modifier (tech difference + inside-borders)
			iModifier = pAttacker:GetCSUACombatModifier(pDefender, pTargetPlot);
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_CSUA_ALLY");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- Bonus for fighting in one's lands
			if (pTargetPlot:IsFriendlyTerritory(iAttackerPlayer)) then

				-- General combat mod
				iModifier = pAttacker:GetFriendlyLandsModifier();
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_FIGHT_AT_HOME_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end

				-- Attack mod
				iModifier = pAttacker:GetFriendlyLandsAttackModifier();
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ATTACK_IN_FRIEND_LANDS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end

				iModifier = pAttackerPlayer:GetFoundedReligionFriendlyCityCombatMod(pTargetPlot);
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_FRIENDLY_CITY_BELIEF_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- CombatBonusVsHigherTech
			if (pTargetPlot:GetOwner() == iAttackerPlayer) then
				iModifier = pAttackerPlayer:GetCombatBonusVsHigherTech();

				if (iModifier ~= 0 and pDefender:IsHigherTechThan(pAttacker:GetUnitType())) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_TRAIT_LOW_TECH_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- Away From Capital Combat Modifier
			if (pAttackerPlayer:GetAwayFromCapitalCombatModifier() >0) then
				iModifier = pAttackerPlayer:GetAwayFromCapitalCombatModifier();
				local AFCmax = pAttackerPlayer:GetAwayFromCapitalCombatModifierMax();
				local pCapital = pAttackerPlayer:GetCapitalCity();
				if (pCapital ~= nil) then
					local plotDistance = Map.PlotDistance(pAttacker:GetX(), pAttacker:GetY(), pCapital:GetX(), pCapital:GetY())
					iModifier = iModifier * plotDistance
					if (iModifier > AFCmax) then
						iModifier = AFCmax
					end
					if (iModifier ~= 0) then
						controlTable = pCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_AFC_COMBAT_BONUS");
						controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
					end
				end
			end

			-- CombatBonusVsLargerCiv
			iModifier = pAttackerPlayer:GetCombatBonusVsLargerCiv();
			if (iModifier ~= 0 and pDefender:IsLargerCivThan(pAttacker)) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_TRAIT_SMALL_SIZE_BONUS");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- CapitalDefenseModifier
			iModifier = pAttacker:CapitalDefenseModifier();
			if (iModifier > 0) then

				-- Compute distance to capital
				local pCapital = pAttackerPlayer:GetCapitalCity();

				if (pCapital ~= nil) then

					local plotDistance = Map.PlotDistance(pCapital:GetX(), pCapital:GetY(), pTargetPlot:GetX(), pTargetPlot:GetY());
					iModifier = iModifier + (plotDistance * pAttacker:CapitalDefenseFalloff());

					if (iModifier > 0) then
						controlTable = pCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_CAPITAL_DEFENSE_BONUS");
						controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
					end
				end
			end

			-- Bonus for fighting outside one's lands
			if (not pTargetPlot:IsFriendlyTerritory(iAttackerPlayer)) then

				-- General combat mod
				iModifier = pAttacker:GetOutsideFriendlyLandsModifier();
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_OUTSIDE_HOME_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end

				iModifier = pAttackerPlayer:GetFoundedReligionEnemyCityCombatMod(pTargetPlot);
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ENEMY_CITY_BELIEF_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			--Bonus from Death Unit
			iModifier = pAttacker:GetAttackBonusFromDeathUnit();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DEATH_ATTACK_MODIFIER" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Bonus from World Congress
			iModifier = pAttacker:GetAttackModifierFromWorldCongress();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_WORLD_CONGRESS_MODIFIER" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			-- Empire Unhappy
			iModifier = pAttacker:GetUnhappinessCombatPenalty();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				if (pAttackerPlayer:IsEmpireVeryUnhappy()) then
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_EMPIRE_VERY_UNHAPPY_PENALTY");
				else
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_EMPIRE_UNHAPPY_PENALTY");
				end
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- Lack Strategic Resources
			iModifier = pAttacker:GetStrategicResourceCombatPenalty();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_STRATEGIC_RESOURCE");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- Adjacent Modifier
			iModifier = pAttacker:GetAdjacentModifier();
			if (iModifier ~= 0) then
				local bCombatUnit = true;
				if (pAttacker:IsFriendlyUnitAdjacent(bCombatUnit)) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ADJACENT_FRIEND_UNIT_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- Attack Modifier
			iModifier = pAttacker:GetAttackModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ATTACK_MOD_BONUS");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end
			--Melee Attack Bouns
			if (not bRanged) then
				iModifier = pAttacker:GetMeleeAttackModifier();
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_MELEE");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			iModifier = pAttackerPlayer:GetTraitCityStateFriendshipModifier() + pAttacker:GetAllyCityStateCombatModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_CITY_STATE_FRENDSHIP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end
			--Extra Resouce and Happiness Bonus
			iModifier = pAttacker:GetResourceCombatModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_RESOURCE_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end
			iModifier = pAttacker:GetHappinessCombatModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_EXCESS_HAPINESS_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end
			--Different Religion Bonus (Attack)
			iModifier = pAttacker:GetDifferentReligionAttackModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DIFFERENT_RELIGION_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			--Golden Age Turn Bonus (Attack)
			iModifier = pAttacker:GetGoldenAgeTurnAttackModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLDEN_AGE_TURN_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			--Follower Count Bonus
			iModifier = pAttacker:GetFollowerCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWER_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			--Following City Count Bonus
			iModifier = pAttacker:GetFollowingCityCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWING_CITY_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			-- Nearby Unit Promotion modifier
			iModifier = pAttacker:GetNearbyUnitPromotionBonus()
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_UNIT_PROMOTION_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			-- Area-effect promotion: nearby friendly unit gives combat modifier
			iModifier = pAttacker:GetGiveCombatModToUnit();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GIVE_COMBAT_MOD_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			-- Nearby city combat modifier (NearbyCity / FriendlyCity / EnemyCity)
			iModifier = pAttacker:GetNearbyCityBonusCombatMod();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NEARBY_CITY_COMBAT_MOD_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			--Gold/Culture/Faith Bonus
			iModifier = pAttacker:GetGoldAttackBonus();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLD_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			iModifier = pAttacker:GetCultureAttackBonus();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CULTURE_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
			iModifier = pAttacker:GetFaithAttackBonus();
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FAITH_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			-- Multiple Attack Bonus
			iModifier = pAttacker:GetMultiAttackBonus(pDefender);
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_MULTI_ATTACK_BONUS_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Num Of Origin City
			iModifier = pAttacker:GetNumOriginalCapitalAttackMod();
			if (iModifier ~= 0 and pAttackerPlayer:GetNumOriginalCapital() > 1) then
				local inum = pAttackerPlayer:GetNumOriginalCapital() - 1
				if inum > GameDefines["ORIGINAL_CAPITAL_MODMAX"] then
					inum = GameDefines["ORIGINAL_CAPITAL_MODMAX"]
				end
				iModifier = pAttacker:GetNumOriginalCapitalAttackMod() * inum
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_PLAYER_ORIGINAL_CAPITAL_BONUS_SP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			--Height Bonus
			iModifier = pAttacker:GetTotalHeightMod(pTargetPlot);
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_HEIGHT");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			--Ranged Suppression
			iModifier = pAttacker:GetUnitRangeSuppressModifier(pDefender);
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_RANGE_SUPPRESS");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			--Same Continent Bonus
			iModifier = pAttacker:GetOnCapitalLandAttackMod();
			if pAttackerPlayer:GetCapitalCity()~=nil then
				local pCapitalPlot = Map.GetPlot(pAttackerPlayer:GetCapitalCity():GetX(),pAttackerPlayer:GetCapitalCity():GetY())
				local pCapitalArea = pCapitalPlot:GetArea() 
				local pArea = pAttacker:GetPlot():GetArea()	
				if (iModifier ~= 0 and  pArea == pCapitalArea) then
					controlTable = pCombatDataIM:GetInstance();		
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_SAME_CONTINENT_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
		  	end
		  	--Other Continent Bonus
			iModifier = pAttacker:GetOutsideCapitalLandAttackMod();
			if pAttackerPlayer:GetCapitalCity()~=nil then
				local pCapitalPlot = Map.GetPlot(pAttackerPlayer:GetCapitalCity():GetX(),pAttackerPlayer:GetCapitalCity():GetY())
				local pCapitalArea = pCapitalPlot:GetArea() 
				local pArea = pAttacker:GetPlot():GetArea()	
				if (iModifier ~= 0 and  pArea ~= pCapitalArea) then
					controlTable = pCombatDataIM:GetInstance();		
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_OTHER_CONTINENT_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
		  	end

			--Residual Movement Bonus
			iModifier = pAttacker:MoveLfetAttackMod();
			if (iModifier ~= 0 and pAttacker:MovesLeft()>0) then
				iModifier = pAttacker:MoveLfetAttackMod()* pAttacker:MovesLeft() / GameDefines["MOVE_DENOMINATOR"]
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_MOVES_LEFT_BONUS_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Used Movement Bonus
			iModifier = pAttacker:MoveUsedAttackMod();
			if (iModifier ~= 0 and  (pAttacker:MaxMoves() > pAttacker:MovesLeft())) then
				iModifier = pAttacker:MoveUsedAttackMod()* (pAttacker:MaxMoves() - pAttacker:MovesLeft())/ GameDefines["MOVE_DENOMINATOR"]
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_MOVES_USED_BONUS_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Num of GreatWorks Bonus
			iModifier = pAttacker:GetNumWorkAttackMod();
			if (iModifier ~= 0 and  pAttackerPlayer:GetNumGreatWorks()>0) then
				iModifier =pAttacker:GetNumWorkAttackMod()*pAttackerPlayer:GetNumGreatWorks()
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GREATWORK_BONUS_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Near num of Enemy Bonus
			iModifier = pAttacker:GetNearNumEnemyAttackMod();
			local bonus = pAttacker:GetNumEnemyAdjacent()
			iModifier =iModifier*bonus
			if (iModifier ~= 0 ) then		    	
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NUM_ENARBYENEMY_BONUS_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end
							
			--Current HitPoint Bonus
			iModifier = pAttacker:GetCurrentHitPointAttackMod();
			local Hitbonus = pAttacker:GetMaxHitPoints()-pAttacker:GetCurrHitPoints()
			if pAttacker:GetMaxHitPoints()-pAttacker:GetCurrHitPoints()>100 then
				Hitbonus =100
			end
			if (iModifier ~= 0 and Hitbonus~=0 ) then
				iModifier =pAttacker:GetCurrentHitPointAttackMod()*Hitbonus	
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_LEFT_HITPOINT_BONUS_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Num of Wonder Bonus
			iModifier = pAttacker:GetNumWonderAttackMod();
			if (iModifier ~= 0 and  pAttackerPlayer:GetNumWorldWonders()>0) then
				iModifier =pAttacker:GetNumWonderAttackMod()*pAttackerPlayer:GetNumWorldWonders()
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_WORLDWONDER_BONUS_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Num of Spy Bonus
			iModifier = pAttacker:GetNumSpyAttackMod();
			if (iModifier ~= 0 and  pAttackerPlayer:GetNumSpies()>0) then
				iModifier =pAttacker:GetNumSpyAttackMod()*pAttackerPlayer:GetNumSpies()
				controlTable = pCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_SPY_BONUS_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			--Num Spy Bonus
			iModifier = pAttacker:GetNumSpyStayAttackMod();
			if (iModifier ~= 0 and Teams[pAttacker:GetTeam()]:HasSpyAtTeam(pDefender:GetTeam()) ) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_BUFF_SPY_SP");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
			end

			-- UnitClassModifier
			iModifier = pAttacker:GetUnitClassModifier(pDefender:GetUnitClassType());
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				local unitClassType = Locale.ConvertTextKey(GameInfo.UnitClasses[pDefender:GetUnitClassType()].Description);
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_VS_CLASS", unitClassType);
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- UnitClassAttackModifier
			iModifier = pAttacker:UnitClassAttackModifier(pDefender:GetUnitClassType());
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				local unitClassType = Locale.ConvertTextKey(GameInfo.UnitClasses[pDefender:GetUnitClassType()].Description);
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_VS_CLASS", unitClassType);
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- UnitCombatModifier
			if (pDefender:GetUnitCombatType() ~= -1) then
				iModifier = pAttacker:UnitCombatModifier(pDefender:GetUnitCombatType());

				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					local unitClassType = Locale.ConvertTextKey(GameInfo.UnitCombatInfos[pDefender:GetUnitCombatType()].Description);
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_VS_CLASS", unitClassType);
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- DomainModifier
			iModifier = pAttacker:DomainModifier(pDefender:GetDomainType());
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_VS_DOMAIN");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- DomainAttack
			iModifier = pAttacker:DomainAttack(pDefender:GetDomainType());
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ATTACK_VS_DOMAIN_SP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			-- attackFortifiedMod
			if (pDefender:GetFortifyTurns() > 0) then
				iModifier = pAttacker:AttackFortifiedModifier();

				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_VS_FORT_UNITS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- AttackWoundedMod
			if (pDefender:GetDamage() > 0) then
				iModifier = pAttacker:AttackWoundedModifier();
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_ATTACK_WOUND_UNITS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end

				iModifier = pAttacker:GetExtraWoundedMod();
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_VS_WOUND_UNITS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			else
				iModifier = pAttacker:AttackFullyHealedModifier();

				if (iModifier ~= 0)  then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_FULLY_HEALED_UNITS_SP" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
				end
			end
			--Above or Below 50% HP Bonus
			if (pDefender:GetDamage() < (pDefender:GetMaxHitPoints() / 2)) then
				iModifier = pAttacker:AttackAbove50Modifier();

				if (iModifier ~= 0 ) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_MORE_50_HP_UNITS_SP" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );	
				end
			else
				iModifier = pAttacker:AttackBelow50Modifier();

				if (iModifier ~= 0 ) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_LESS_50_HP_UNITS_SP" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, bForMe, true) );
				end
			end

			-- HillsAttackModifier
			if (pTargetPlot:IsHills()) then
				iModifier = pAttacker:HillsAttackModifier();

				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_HILL_ATTACK_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			if (pTargetPlot:IsOpenGround()) then

				-- OpenAttackModifier
				iModifier = pAttacker:OpenAttackModifier();

				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_OPEN_TERRAIN_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end

				-- OpenRangedAttackModifier
				iModifier = pAttacker:OpenRangedAttackModifier();

				if (iModifier ~= 0 and bRanged) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_OPEN_TERRAIN_RANGE_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			if (pTargetPlot:IsRoughGround()) then

				-- RoughAttackModifier
				iModifier = pAttacker:RoughAttackModifier();

				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ROUGH_TERRAIN_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end

				-- RoughRangedAttackModifier
				iModifier = pAttacker:RoughRangedAttackModifier();

				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ROUGH_TERRAIN_RANGED_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			if (bRanged) then
				iModifier = pAttacker:GetRangedAttackModifier();
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_RANGED_ATTACK_MODIFIER");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end

				-- Ranged Flanking bonus
				local iNumEnemy = pDefender:GetNumEnemyUnitsAdjacent(pAttacker);
				if (iNumEnemy > 0) then
					iModifier = iNumEnemy * (GameDefines["BONUS_PER_ADJACENT_FRIEND_RANGED"] + pAttacker:RangedFlankAttackModifier());
					local iFlankModifierRanged = pAttacker:RangedFlankAttackModifierPercent();
					if (iModifier ~= 0 and iFlankModifierRanged >= 0) then
						iModifier = iModifier * (100 + iFlankModifierRanged) / 100;
						controlTable = pCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_RANGED_ATTACK_FLANK_MODIFIER_SP");
						controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
					end
				end
			end

			if (pTargetPlot:GetFeatureType() ~= -1) then

				-- FeatureAttackModifier
				iModifier = pAttacker:FeatureAttackModifier(pTargetPlot:GetFeatureType());
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					local featureTypeBonus = Locale.ConvertTextKey(GameInfo.Features[pTargetPlot:GetFeatureType()].Description);
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ATTACK_INTO_BONUS", featureTypeBonus);
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- TerrainAttackModifier
			iModifier = pAttacker:TerrainAttackModifier(pTargetPlot:GetTerrainType());
			if (iModifier ~= 0) then
				controlTable = pCombatDataIM:GetInstance();
				local terrainTypeBonus = Locale.ConvertTextKey(GameInfo.Terrains[pTargetPlot:GetTerrainType()].Description);
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ATTACK_INTO_BONUS", terrainTypeBonus);
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			if (pTargetPlot:IsHills()) then
				iModifier = pAttacker:TerrainAttackModifier(GameInfo.Terrains["TERRAIN_HILL"].ID);
				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					local terrainTypeBonus = Locale.ConvertTextKey(GameInfo.Terrains["TERRAIN_HILL"].Description);
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_ATTACK_INTO_BONUS", terrainTypeBonus);
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			-- BarbarianBonuses
			if (pDefender:IsBarbarian()) then
				iModifier = pAttacker:GetBarbarianCombatBonusTotal();

				if (iModifier ~= 0) then
					controlTable = pCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_VS_BARBARIANS_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
				end
			end

			--Golden Age Bonus
			iModifier = pAttacker:GoldenAgeModTotal();
			if (iModifier ~= 0 and pAttackerPlayer:IsGoldenAge()) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_GOLDEN_AGE");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end

			iModifier = pAttackerPlayer:GetTraitCityStateCombatModifier();
			if (iModifier ~= 0 and pDefenderPlayer:IsMinorCiv()) then
				controlTable = pCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_CITY_STATE");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, bForMe, true));
			end
end


function UpdateCombatOddsUnitVsUnit(pMyUnit, pTheirUnit)

	g_MyCombatDataIM:ResetInstances();
	g_TheirCombatDataIM:ResetInstances();
	local melee = false;
	local interfaceMode = UI.GetInterfaceMode();
	if interfaceMode == InterfaceModeTypes.INTERFACEMODE_ATTACK or interfaceMode == InterfaceModeTypes.INTERFACEMODE_MOVE_TO then
	   melee = true;
	end
	if (pMyUnit ~= nil) then
		
		local iMyPlayer = pMyUnit:GetOwner();
		local iTheirPlayer = pTheirUnit:GetOwner();
		local pMyPlayer = Players[iMyPlayer];
		local pTheirPlayer = Players[iTheirPlayer];
		
		local iMyStrength = 0;
		local iTheirStrength = 0;
		local bRanged = false;
		local iNumVisibleAAUnits = 0;
		local bInterceptPossible = false;
		
		local pFromPlot = pMyUnit:GetPlot();
		local pToPlot = pTheirUnit:GetPlot();
		
		-- Air sweep: the interceptor is chosen by the DLL, and the exchange uses the sweep /
		-- interception strengths instead of the ranged attack ones, so that an interceptor
		-- without any ranged combat strength (e.g. a destroyer) is still priced correctly.
		local bAirSweep = (interfaceMode == InterfaceModeTypes.INTERFACEMODE_AIR_SWEEP and pMyUnit:GetDomainType() == DomainTypes.DOMAIN_AIR);
		
		-- Air Sweep
		if (bAirSweep) then
			iMyStrength = pMyUnit:GetAirSweepCombatStrength(pTheirUnit);
			iTheirStrength = pTheirUnit:GetInterceptionCombatStrength(pMyUnit);
			bRanged = true;
			bInterceptPossible = true;
			iNumVisibleAAUnits = pMyUnit:GetInterceptorCount(pToPlot, pTheirUnit, true, true);
			
		-- Ranged Unit
		elseif (pMyUnit:Range() > 0 and pMyUnit:GetBaseRangedCombatStrength() > 0 and melee == false) then
			iMyStrength = pMyUnit:GetMaxRangedCombatStrength(pTheirUnit, nil, true, true);
			bRanged = true;
			
		-- Melee Unit
		else
			iMyStrength = pMyUnit:GetMaxAttackStrength(pFromPlot, pToPlot, pTheirUnit);
		end

	
		if (iMyStrength > 0) then
			
			-- Start with logic of combat estimation
			local iMyDamageInflicted = 0;
			local iMyRangedSupportDamageInflicted = 0; --新增
			local iTheirDamageInflicted = 0;
			local iTheirFireSupportCombatDamage = 0;

			
			-- Air Sweep Strike (both directions; mirrors GenerateAirSweepCombatInfo)
			if (bAirSweep) then

				iMyDamageInflicted = pMyUnit:GetAirSweepDamageToInterceptor(pTheirUnit, false);
				iTheirDamageInflicted = pMyUnit:GetAirSweepDamageFromInterceptor(pTheirUnit, false);

			-- Ranged Strike
			elseif (bRanged) then
				
				iMyDamageInflicted = pMyUnit:GetRangeCombatDamage(pTheirUnit, nil, false);
				
				if (pTheirUnit:IsEmbarked()) then
					iTheirStrength = pTheirUnit:GetEmbarkedUnitDefense();
				else
					--iTheirStrength = pTheirUnit:GetMaxRangedCombatStrength(pMyUnit, nil, false, true);
					----修复防御方预览战斗力错误
					iTheirStrength = pTheirUnit:GetMaxRangedCombatStrength(pMyUnit, nil, false, false);
				end
				
				if (iTheirStrength == 0 or pTheirUnit:GetDomainType() == DomainTypes.DOMAIN_SEA or pTheirUnit:IsRangedSupportFire()) then
					iTheirStrength = pTheirUnit:GetMaxDefenseStrength(pToPlot, pMyUnit, true);
				end
				
				if (pMyUnit:GetDomainType() == DomainTypes.DOMAIN_AIR) then
					
		--------------------------SP Bug Fix ------------Air unit attack infantry unit wrong damage---------
		            iTheirDamageInflicted = pTheirUnit:GetAirStrikeDefenseDamage(pMyUnit, false);				
					iNumVisibleAAUnits = pMyUnit:GetInterceptorCount(pToPlot, pTheirUnit, true, true);		
					bInterceptPossible = true;

	--------------------------SP Bug Fix END ------------Air unit attack infantry unit wrong damage---------
					
				end
				
			-- Normal Melee Combat
			else

			-- checks for embarkation ...
			iTheirStrength = pTheirUnit:GetMaxDefenseStrength(pToPlot, pMyUnit);
			
				-- deal with extra Ranged Support Fire attack
				if (pMyUnit:IsRangedSupportFire() == true) then
					local iTheirDamage = pTheirUnit:GetDamage();
					local iMyRangedSupportDamageInflicted = pMyUnit:GetRangeCombatDamage(pTheirUnit, nil, false);
					local iTheirDamageModifier = pTheirUnit:GetDamageCombatModifier(false, iTheirDamage + iMyRangedSupportDamageInflicted);
					iTheirStrength = iTheirStrength * (100 + iTheirDamageModifier) / 100;
				end
				-------end
							
				local pFireSupportUnit = pMyUnit:GetFireSupportUnit(pTheirUnit:GetOwner(), pToPlot:GetX(), pToPlot:GetY());
				if (pFireSupportUnit ~= nil) then
					--local iTheirDamage = pTheirUnit:GetDamage(); ----他们的单位已经受到的伤害
					--local iTheirDamageModifier = pTheirUnit:GetDamageCombatModifier(false, iTheirDamage + pMyUnit:GetRangeCombatDamage(pTheirUnit, nil, false));
					--iTheirStrength = iTheirStrength * (100 + iTheirDamageModifier) / 100;
					iTheirFireSupportCombatDamage = pFireSupportUnit:GetRangeCombatDamage(pMyUnit, nil, false);
				end
				
				iMyDamageInflicted = pMyUnit:GetCombatDamage(iMyStrength, iTheirStrength, pMyUnit:GetDamage() + iTheirFireSupportCombatDamage, false, false, false);  --我对ai的伤害
				iMyDamageInflicted = iMyDamageInflicted + iMyRangedSupportDamageInflicted;  ---先手远程打击一并计算

				if (pTheirUnit:IsEmbarked()) then
				    iTheirDamageInflicted = 0
				else
    				iTheirDamageInflicted = pTheirUnit:GetCombatDamage(iTheirStrength, iMyStrength, pTheirUnit:GetDamage(), false, false, false);  --ai对我的伤害
    		    end
				iTheirDamageInflicted = iTheirDamageInflicted + iTheirFireSupportCombatDamage;


				--iTheirDamageInflicted = pTheirUnit:GetCombatDamage(iTheirStrength, iMyStrength, pTheirUnit:GetDamage(), false, false, false); --ai对我的伤害
				---iTheirDamageInflicted = iTheirDamageInflicted + iTheirFireSupportCombatDamage;
				
			end

			-- CSUA flat damage and damage-taken scaling play no part in an air sweep exchange
			local iMyScale = 100;
			local iTheirScale = 100;
			if (not bAirSweep) then

			--Fixed damage increase
			iMyDamageInflicted = iMyDamageInflicted + GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetDamageFixValueToUnit(pTheirUnit))
			iTheirDamageInflicted = iTheirDamageInflicted + GetCSUAScaledFixedDamage(pTheirUnit, pToPlot, pTheirUnit:GetDamageFixValueToUnit(pMyUnit, false))

			--------------------------------------------------新增抵扣的最终伤害--------------------------------------------------
			-- Budapest CS UA: the ally's units deal extra flat damage against an already-wounded target
			if pTheirUnit:GetDamage() > 0 then
				iMyDamageInflicted = iMyDamageInflicted + GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyPlayer:GetCSUAWoundedFixedDamage())
			end
			if pMyUnit:GetDamage() > 0 then
				iTheirDamageInflicted = iTheirDamageInflicted + GetCSUAScaledFixedDamage(pTheirUnit, pToPlot, pTheirPlayer:GetCSUAWoundedFixedDamage())
			end

			local iTheirForcedDamage = GetCSUAScaledFixedDamage(pTheirUnit, pToPlot, pTheirUnit:GetForcedDamageValue())
			if  iTheirForcedDamage ~= 0 then
			    if iTheirForcedDamage > 0 then
			    iMyDamageInflicted= iTheirForcedDamage
				   end
				end

			local iTheirChangeDamage = GetCSUAScaledFixedDamage(pTheirUnit, pToPlot, pTheirUnit:GetChangeDamageValue())
			if  iTheirChangeDamage ~= 0 then
				iMyDamageInflicted= iMyDamageInflicted + iTheirChangeDamage
				if iMyDamageInflicted < 0 then
				iMyDamageInflicted=0
				end
            end

			local iMyForcedDamage = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetForcedDamageValue())
				if iMyForcedDamage ~= 0 then
			    if iMyForcedDamage > 0 then
			    iTheirDamageInflicted= iMyForcedDamage
				   end
				end

			local iMyChangeDamage = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetChangeDamageValue())
			if  iMyChangeDamage ~= 0 then
				iTheirDamageInflicted= iTheirDamageInflicted + iMyChangeDamage
				if iTheirDamageInflicted < 0 then
				iTheirDamageInflicted=0
				end
            end
			--------------------------------------------------新增抵扣的最终伤害--------------------------------------------------

			-- Milan CS UA: mirror the DLL's damage-taken scale so the preview matches the real result
			iTheirScale = pTheirUnit:GetCSUADamageTakenScale(pMyUnit, nil)
			if iTheirScale ~= 100 then
				iMyDamageInflicted = math.floor(iMyDamageInflicted * iTheirScale / 100)
			end
			iMyScale = pMyUnit:GetCSUADamageTakenScale(pTheirUnit, nil)
			if iMyScale ~= 100 then
				iTheirDamageInflicted = math.floor(iTheirDamageInflicted * iMyScale / 100)
			end

			end -- not bAirSweep

			local iMyDie = false;  --Modified
			local iTheydie = false;

			-- Don't give numbers greater than a Unit's max HP
			local myMaxUnitHitPoints =  pTheirUnit:GetMaxHitPoints(); 
			local theirMaxUnitHitPoints = pMyUnit:GetMaxHitPoints();
			if (iMyDamageInflicted > myMaxUnitHitPoints) then
				iMyDamageInflicted = myMaxUnitHitPoints;
				iMyDie = true;
			end
			if (iTheirDamageInflicted > theirMaxUnitHitPoints) then
				iTheirDamageInflicted = theirMaxUnitHitPoints;
				iTheydie = true;
			end
			


			-- now do the health bars

			
			
			DoUpdateHealthBars(theirMaxUnitHitPoints, myMaxUnitHitPoints , pMyUnit:GetDamage(), pTheirUnit:GetDamage(), iMyDamageInflicted, iTheirDamageInflicted)

			-- Now do text stuff
			
			local controlTable;
			local strText;
			

			
			
			Controls.RangedAttackIndicator:SetHide(true);
			Controls.SafeAttackIndicator:SetHide(true);
			Controls.RiskyAttackIndicator:SetHide(true);
			Controls.TotalVictoryIndicator:SetHide(true);
			Controls.MajorVictoryIndicator:SetHide(true);
			Controls.SmallVictoryIndicator:SetHide(true);
			Controls.SmallDefeatIndicator:SetHide(true);
			Controls.MajorDefeatIndicator:SetHide(true);
			Controls.TotalDefeatIndicator:SetHide(true);
			Controls.StalemateIndicator:SetHide(true);
			
			--print("iMyDamageInflicted: " .. tostring(iMyDamageInflicted));
			--print("iTheirDamageInflicted: " .. tostring(iTheirDamageInflicted));
			
			local strMyDamageTextColor = "White_Black";
			local strTheirDamageTextColor = "White_Black";

			local eCombatPrediction = CombatPredictionTypes.NO_COMBAT_PREDICTION;
			if bRanged then
			    eCombatPrediction = CombatPredictionTypes.COMBAT_PREDICTION_RANGED;
			elseif iMyDie and iTheyDie then
			    eCombatPrediction = CombatPredictionTypes.COMBAT_PREDICTION_STALAMATE;
			elseif iMyDamageInflicted - iTheirDamageInflicted > 30 then
			    eCombatPrediction = CombatPredictionTypes.COMBAT_PREDICTION_MAJOR_VICTORY;
			elseif iMyDamageInflicted > iTheirDamageInflicted then
			    eCombatPrediction = CombatPredictionTypes.COMBAT_PREDICTION_SMALL_VICTORY;
			elseif iMyDamageInflicted - iTheirDamageInflicted < -30 then
			    eCombatPrediction = CombatPredictionTypes.COMBAT_PREDICTION_MAJOR_DEFEAT;
			elseif iMyDamageInflicted < iTheirDamageInflicted then
			    eCombatPrediction = CombatPredictionTypes.COMBAT_PREDICTION_SMALL_DEFEAT;
			elseif iMyDamageInflicted == 0 or iTheirDamageInflicted == 0 then
			    eCombatPrediction = CombatPredictionTypes.NO_COMBAT_PREDICTION;
			else
			    eCombatPrediction = CombatPredictionTypes.COMBAT_PREDICTION_STALAMATE;
			end
			    
			if (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_RANGED) then
				Controls.RangedAttackIndicator:SetHide(false);
				if (bAirSweep) then
					Controls.RangedAttackButtonLabel:SetText(Locale.ToUpper(Locale.ConvertTextKey("TXT_KEY_INTERFACEMODE_AIR_SWEEP")));
				else
					Controls.RangedAttackButtonLabel:SetText(Locale.ToUpper(Locale.ConvertTextKey("TXT_KEY_INTERFACEMODE_RANGE_ATTACK")));
				end
			elseif (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_STALEMATE) then
				Controls.StalemateIndicator:SetHide(false);
			elseif (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_TOTAL_DEFEAT) then
				Controls.TotalDefeatIndicator:SetHide(false);
			elseif (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_TOTAL_VICTORY) then
				Controls.TotalVictoryIndicator:SetHide(false);
			elseif (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_MAJOR_VICTORY) then
				Controls.MajorVictoryIndicator:SetHide(false);
			elseif (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_SMALL_VICTORY) then
				Controls.SmallVictoryIndicator:SetHide(false);
			elseif (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_MAJOR_DEFEAT) then
				Controls.MajorDefeatIndicator:SetHide(false);
			elseif (eCombatPrediction == CombatPredictionTypes.COMBAT_PREDICTION_SMALL_DEFEAT) then
				Controls.SmallDefeatIndicator:SetHide(false);
			else
				Controls.StalemateIndicator:SetHide(false);
			end

			-- Ranged fire support
			if (iTheirFireSupportCombatDamage > 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_SUPPORT_DMG");
				controlTable.Value:SetText( GetFormattedText(strText, iTheirFireSupportCombatDamage, true, false) );

				-- Also add an entry in their stack, so that the gaps match up
				controlTable = g_TheirCombatDataIM:GetInstance();
			end
			
	
			Controls.MyDamageValue:SetText("[COLOR_GREEN]" .. iMyDamageInflicted .. "[ENDCOLOR]");
			
		
			Controls.MyStrengthValue:SetText( Locale.ToNumber(iMyStrength / 100, "#.##"));
			
			----------------------------------------------------------------------------
			-- BONUSES MY UNIT GETS
			----------------------------------------------------------------------------
			----------------------------------------------------------------------------
			-- AIR SWEEP / INTERCEPTION STRENGTH MODIFIERS
			-- These two never appear in the promotion table above, so without them a
			-- sweeping aircraft carrying PROMOTION_AIR_SWEEP (+400%) shows a strength
			-- several times larger than its listed bonuses can explain.
			----------------------------------------------------------------------------
			if (bAirSweep) then

				local iSweepCombatMod = pMyUnit:AirSweepCombatMod();
				if (iSweepCombatMod ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_AIR_SWEEP_STRENGTH");
					controlTable.Value:SetText(GetFormattedText(strText, iSweepCombatMod, true, true));
				end

				local iInterceptionCombatMod = pTheirUnit:InterceptionCombatMod();
				if (iInterceptionCombatMod ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_INTERCEPTION_STRENGTH");
					controlTable.Value:SetText(GetFormattedText(strText, iInterceptionCombatMod, false, true));
				end

			end

			local movementRules;
			-------------------------
			-- force damage --
			-------------------------
			local UnitFixDamageValue = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetDamageFixValueToUnit(pTheirUnit))
			-- Budapest CS UA: extra flat damage against an already-wounded target
			if pTheirUnit:GetDamage() > 0 then
				UnitFixDamageValue = UnitFixDamageValue + GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyPlayer:GetCSUAWoundedFixedDamage())
			end
			if (not bAirSweep and UnitFixDamageValue ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_FIXVALUE_SP");
				controlTable.Value:SetText(": [COLOR_CYAN]".. UnitFixDamageValue .. "[ENDCOLOR]");
			end

			local MyChangeDamageValue = GetCSUAScaledFixedDamage(pMyUnit, pToPlot, pMyUnit:GetChangeDamageValue())
			if(not bAirSweep and MyChangeDamageValue < 0 and pMyUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR) then
				local ChangeDamageValue=MyChangeDamageValue
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CHANGE_DAMAGEVALUE_SUPPORT_SP");
				controlTable.Value:SetText(": [COLOR_CYAN]".. ChangeDamageValue .. "[ENDCOLOR]");
			end
			-------------------------
			-- Ranged Support Fire --
			-------------------------
			if(pMyUnit:IsRangedSupportFire() == true) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RANGED_SUPPORT" );
				controlTable.Value:SetText("");
			end
			-------------------------
			--NoResourcePunishment--
			-------------------------
			if(pMyUnit:IsNoResourcePunishment() == true) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NO_RS_PSH" );
				controlTable.Value:SetText("");
			end

			-------------------------
			--不可被俘--
			-------------------------
			if(pMyUnit:IsCannotBeCapturedUnit() == true) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NO_CAPTURE" );
				controlTable.Value:SetText("");
			end


	

			-------------------------
			-- Movement Immunity ----
			-------------------------
			movementRules = pMyUnit:GetZOCStatus();
			if(movementRules ~= "") then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(movementRules);
				controlTable.Value:SetText("");
			end

			-------------------------
			-- PRIZE SHIPS PREVIEW --
			-------------------------
			if (not bRanged) then
				local iChance;
				iChance = pMyUnit:GetCaptureChance(pTheirUnit);
				if (iChance > 0) then
						controlTable = g_MyCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_CAPTURE_CHANCE", iChance);
						controlTable.Value:SetText("");
				end
			end
		
			----------------------------------------------------------------------------
			-- 结束
			----------------------------------------------------------------------------



			local iModifier;
			
			if (not bRanged) then
				
				-- Crossing a River
				if (not pMyUnit:IsRiverCrossingNoPenalty()) then
					if (pMyUnit:GetPlot():IsRiverCrossingToPlot(pToPlot)) then
						iModifier = GameDefines["RIVER_ATTACK_MODIFIER"];

						if (iModifier ~= 0) then
							controlTable = g_MyCombatDataIM:GetInstance();
							controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_OVER_RIVER" );
							controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
						end
					end
				end
				
				-- Amphibious landing
				if (not pMyUnit:IsAmphib()) then
					if (not pToPlot:IsWater() and pMyUnit:GetPlot():IsWater() and pMyUnit:GetDomainType() == DomainTypes.DOMAIN_LAND) then
						iModifier = GameDefines["AMPHIB_ATTACK_MODIFIER"];

						if (iModifier ~= 0) then
							controlTable = g_MyCombatDataIM:GetInstance();
							controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_AMPHIBIOUS_ATTACK" );
							controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
						end
					end
				end
				
			end
			
			-- Great General bonus
			if (pMyUnit:IsNearGreatGeneral()) then
				iModifier = GetBonusEffect(pMyUnit)  ---dll新增的光环效果
				controlTable = g_MyCombatDataIM:GetInstance();
				if (pMyUnit:GetDomainType() == DomainTypes.DOMAIN_LAND) then
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GG_NEAR" );
				else
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GA_NEAR" );
				end
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				
				-- Ignores Great General penalty
				if (pMyUnit:IsIgnoreGreatGeneralBenefit()) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_IGG");
					controlTable.Value:SetText(GetFormattedText(strText, -iModifier, true, true));
				end
			end
			
			-- Great General stacked bonus
			if (pMyUnit:GetGreatGeneralCombatModifier() ~= 0 and pMyUnit:IsStackedGreatGeneral()) then
				iModifier = pMyUnit:GetGreatGeneralCombatModifier();
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GG_STACKED" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
				
			-- Reverse Great General modifier
			if (pMyUnit:GetReverseGreatGeneralModifier() ~= 0) then
				iModifier = pMyUnit:GetReverseGreatGeneralModifier();
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_REVERSE_GG_NEAR" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			-- Nearby improvement modifier
			if (pMyUnit:GetNearbyImprovementModifier() ~= 0) then
				iModifier = pMyUnit:GetNearbyImprovementModifier();
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_IMPROVEMENT_NEAR" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			-- Policy Attack bonus
			local iTurns = pMyPlayer:GetAttackBonusTurns();
			if (iTurns > 0) then
				iModifier = GameDefines["POLICY_ATTACK_BONUS_MOD"];
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_POLICY_ATTACK_BONUS", iTurns );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			-- Flanking bonus
			if (not bRanged) then
				local iNumAdjacentFriends = pTheirUnit:GetNumEnemyUnitsAdjacent(pMyUnit);
				if (iNumAdjacentFriends > 0) then
					iModifier = iNumAdjacentFriends * GameDefines["BONUS_PER_ADJACENT_FRIEND"];
						
					local iFlankModifier = pMyUnit:FlankAttackModifier();
					if (iFlankModifier ~= 0) then
						iModifier = iModifier * (100 + iFlankModifier) / 100;
					end

					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FLANKING_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end
			
			-- Extra Combat Percent
			iModifier = pMyUnit:GetExtraCombatPercent();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EXTRA_PERCENT" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			-- Extra Combat Percent From Building
			iModifier = pMyUnit:GetCombatModifierFromBuilding();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_STRATEGIC_ENVIRONMENT_COMBAT_MOD");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end

			-- Bonus for fighting in one's lands
			if (pToPlot:IsFriendlyTerritory(c)) then
				
				-- General combat mod
				iModifier = pMyUnit:GetFriendlyLandsModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FIGHT_AT_HOME_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
				
				-- Attack mod
				iModifier = pMyUnit:GetFriendlyLandsAttackModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_IN_FRIEND_LANDS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
				
				iModifier = pMyPlayer:GetFoundedReligionFriendlyCityCombatMod(pToPlot);
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FRIENDLY_CITY_BELIEF_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end
			
			-- CombatBonusVsHigherTech
			if (pToPlot:GetOwner() == iMyPlayer) then
				iModifier = pMyPlayer:GetCombatBonusVsHigherTech();

				if (iModifier ~= 0 and pTheirUnit:IsHigherTechThan(pMyUnit:GetUnitType())) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TRAIT_LOW_TECH_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end
					
			-- CombatBonusVsLargerCiv
			iModifier = pMyPlayer:GetCombatBonusVsLargerCiv();
			if (iModifier ~= 0 and pTheirUnit:IsLargerCivThan(pMyUnit)) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TRAIT_SMALL_SIZE_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			-- 对高人口数量加成
			iModifier = pMyUnit:GetAntiHigherPopMod();
			if (iModifier ~= 0 and pTheirUnit:IsHigherPopThan(pMyUnit)) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TRAIT_LOW_POP_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


					
			-- CapitalDefenseModifier
			iModifier = pMyUnit:CapitalDefenseModifier();
			if (iModifier > 0) then
				
				-- Compute distance to capital
				local pCapital = pMyPlayer:GetCapitalCity();
					
				if (pCapital ~= nil) then

					local plotDistance = Map.PlotDistance(pCapital:GetX(), pCapital:GetY(), pToPlot:GetX(), pToPlot:GetY());
					iModifier = iModifier + (plotDistance * pMyUnit:CapitalDefenseFalloff());

					if (iModifier > 0) then
						controlTable = g_MyCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_CAPITAL_DEFENSE_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
					end
				end
			end

			
			-- Bonus for fighting outside one's lands
			if (not pToPlot:IsFriendlyTerritory(iMyPlayer)) then
				
				-- General combat mod
				iModifier = pMyUnit:GetOutsideFriendlyLandsModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_OUTSIDE_HOME_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
				
				iModifier = pMyPlayer:GetFoundedReligionEnemyCityCombatMod(pToPlot);
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ENEMY_CITY_BELIEF_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end

			--Bonus from Death Unit
			iModifier = pMyUnit:GetAttackBonusFromDeathUnit();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DEATH_ATTACK_MODIFIER" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			--受伤加成
			iModifier = pMyUnit:GetDamageCombatModifier();
			if (iModifier ~= 0 ) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_UNITCOMBAT_DAMAGE_MODIFIER" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			-- Empire Unhappy
			iModifier = pMyUnit:GetUnhappinessCombatPenalty();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				if(pMyPlayer:IsEmpireVeryUnhappy()) then
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_VERY_UNHAPPY_PENALTY" );
				else
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_UNHAPPY_PENALTY" );
				end
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			-- Lack Strategic Resources
			iModifier = pMyUnit:GetStrategicResourceCombatPenalty();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_STRATEGIC_RESOURCE" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			
			-- Adjacent Modifier
			iModifier = pMyUnit:GetAdjacentModifier();
			if (iModifier ~= 0) then
				local bCombatUnit = true;
				if (pMyUnit:IsFriendlyUnitAdjacent(bCombatUnit)) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ADJACENT_FRIEND_UNIT_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end
				
	--临近战斗类型加成
			iModifier = pMyUnit:PerAdjacentUnitCombatModifier() + pMyUnit:PerAdjacentUnitCombatAttackMod();
			if (iModifier ~= 0 ) then
				controlTable = g_MyCombatDataIM:GetInstance();
				--local unitClassType = Locale.ConvertTextKey(GameInfo.UnitClasses[pTheirUnit:GetUnitClassType()].Description);
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_PER_ADJACENT_UNIT_COMBAT" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			-- Attack Modifier
			iModifier = pMyUnit:GetAttackModifier();
			if (iModifier ~= 0) then

				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_MOD_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Melee Attack Bouns
			if (not bRanged) then
				iModifier = pMyUnit:GetMeleeAttackModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_MELEE");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
				end
			end

			iModifier = pMyUnit:GetNumTimesDoFallBackThisTurn() * pMyUnit:GetDoFallBackAttackMod()
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_CAUSE_FALLBACK_MOD");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end



			iModifier = pMyUnit:GetNumAttacksMadeThisTurnAttackMod()*pMyUnit:GetNumAttacksMadeThisTurn();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_NUM_MOD");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			iModifier = pMyPlayer:GetTraitCityStateFriendshipModifier() + pMyUnit:GetAllyCityStateCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_CITY_STATE_FRENDSHIP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end
			--Extra Resouce and Happiness Bonus
			iModifier = pMyUnit:GetResourceCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_RESOURCE_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end
			iModifier = pMyUnit:GetHappinessCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_EXCESS_HAPINESS_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end
			--Different Religion Bonus (Attack)
			iModifier = pMyUnit:GetDifferentReligionAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DIFFERENT_RELIGION_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Golden Age Turn Bonus (Attack)
			iModifier = pMyUnit:GetGoldenAgeTurnAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLDEN_AGE_TURN_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Follower Count Bonus
			iModifier = pMyUnit:GetFollowerCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWER_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Following City Count Bonus
			iModifier = pMyUnit:GetFollowingCityCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWING_CITY_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			-- Nearby Unit Promotion modifier
			iModifier = pMyUnit:GetNearbyUnitPromotionBonus()
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_UNIT_PROMOTION_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			-- Area-effect promotion: nearby friendly unit gives combat modifier
			iModifier = pMyUnit:GetGiveCombatModToUnit();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GIVE_COMBAT_MOD_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			-- Nearby city combat modifier (NearbyCity / FriendlyCity / EnemyCity)
			iModifier = pMyUnit:GetNearbyCityBonusCombatMod();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NEARBY_CITY_COMBAT_MOD_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			--Gold/Culture/Faith Bonus
			iModifier = pMyUnit:GetGoldAttackBonus();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLD_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			iModifier = pMyUnit:GetCultureAttackBonus();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CULTURE_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
			iModifier = pMyUnit:GetFaithAttackBonus();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FAITH_ATTACK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			-- 多重攻击加成
			iModifier = pMyUnit:GetMultiAttackBonus(pTheirUnit);
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_MULTI_ATTACK_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			------新增原始首都数量加成
			iModifier = pMyUnit:GetNumOriginalCapitalAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumOriginalCapital()>1 ) then
			 local inum =pMyPlayer:GetNumOriginalCapital()-1
			 if inum>GameDefines["ORIGINAL_CAPITAL_MODMAX"]   then
			 inum =GameDefines["ORIGINAL_CAPITAL_MODMAX"]
			 end 
			 iModifier = pMyUnit:GetNumOriginalCapitalAttackMod()* inum
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ORIGINAL_CAPITAL_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			------新增与首都同大陆加成
			  iModifier = pMyUnit:GetOnCapitalLandAttackMod();
			  if pMyPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pMyPlayer:GetCapitalCity():GetX(),pMyPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = pMyUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea == pCapitalArea) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_SAME_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			    end
			end
			------新增与首都不同大陆加成
			  iModifier = pMyUnit:GetOutsideCapitalLandAttackMod();
			  if pMyPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pMyPlayer:GetCapitalCity():GetX(),pMyPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = pMyUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea ~= pCapitalArea) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_DIFFERENT_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			    end
            end


			
			------新增高度坐标加成
			iModifier = pMyUnit:GetTotalHeightMod(pToPlot);
			if (iModifier ~= 0 ) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_HEIGHT_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			------新增黄金时代加成
			iModifier = pMyUnit:GoldenAgeModTotal();
			if (iModifier ~= 0 and  pMyPlayer:IsGoldenAge()) then
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GOLDENAGE_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end




			------新增剩余移动力加成
			iModifier = pMyUnit:MoveLfetAttackMod();
			if (iModifier ~= 0 and pMyUnit:MovesLeft()>0) then
			    iModifier = pMyUnit:MoveLfetAttackMod()* pMyUnit:MovesLeft() / GameDefines["MOVE_DENOMINATOR"]
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_MOVES_LEFT_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增已用移动力加成
			iModifier = pMyUnit:MoveUsedAttackMod();
			if (iModifier ~= 0 and  (pMyUnit:MaxMoves() > pMyUnit:MovesLeft())) then
			    iModifier = pMyUnit:MoveUsedAttackMod()* (pMyUnit:MaxMoves() - pMyUnit:MovesLeft())/ GameDefines["MOVE_DENOMINATOR"]
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_MOVES_USED_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			------新增杰作数量加成
			iModifier = pMyUnit:GetNumWorkAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumGreatWorks()>0) then
			    iModifier =pMyUnit:GetNumWorkAttackMod()*pMyPlayer:GetNumGreatWorks()
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GREATWORK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


			------新增临近敌军数量加成
			iModifier = pMyUnit:GetNearNumEnemyAttackMod();
			local bonus = pMyUnit:GetNumEnemyAdjacent()
			iModifier =iModifier*bonus
			if (iModifier ~= 0 ) then		    	
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NUM_ENARBYENEMY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,true, true) );
			end
							
			------新增损失血量加成
			iModifier = pMyUnit:GetCurrentHitPointAttackMod();
			local Hitbonus = pMyUnit:GetMaxHitPoints()-pMyUnit:GetCurrHitPoints()
			if pMyUnit:GetMaxHitPoints()-pMyUnit:GetCurrHitPoints()>100 then
			Hitbonus =100
			end
			if (iModifier ~= 0 and Hitbonus~=0 ) then
			    iModifier =pMyUnit:GetCurrentHitPointAttackMod()*Hitbonus	
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_LEFT_HITPOINT_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,true, true) );
			end

			------新增世界奇观数量加成
			iModifier = pMyUnit:GetNumWonderAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumWorldWonders()>0) then
			    iModifier =pMyUnit:GetNumWonderAttackMod()*pMyPlayer:GetNumWorldWonders()
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_WORLDWONDER_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			------新增间谍数量加成
			iModifier = pMyUnit:GetNumSpyAttackMod();
			if (iModifier ~= 0 and  pMyPlayer:GetNumSpies()>0) then
			    iModifier =pMyUnit:GetNumSpyAttackMod()*pMyPlayer:GetNumSpies()
				controlTable = g_MyCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_SPY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


				-- UnitClassModifier
			iModifier = pMyUnit:GetUnitClassModifier(pTheirUnit:GetUnitClassType());
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				local unitClassType = Locale.ConvertTextKey(GameInfo.UnitClasses[pTheirUnit:GetUnitClassType()].Description);
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_CLASS", unitClassType );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end


				-- 新增间谍对领域攻击加成
				
			iModifier = pMyUnit:GetNumSpyStayAttackMod();
			if (iModifier ~= 0 and Teams[pMyUnit:GetTeam()]:HasSpyAtTeam(pTheirUnit:GetTeam()) ) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_BUFF_SPY");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

----------------------------------------------------------------晋升对晋升的显示效果----------------------------------------------------------------
		
		
		----------------------------------------------------------------------------
			-- BONUSES FROM UnitPromotions_PromotionModifiers
			----------------------------------------------------------------------------
			for row in GameInfo.UnitPromotions() do
				if pTheirUnit:IsHasPromotion(row.ID) then
					local mod = pMyUnit:OtherPromotionModifier(row.ID);
					local attackMod = pMyUnit:OtherPromotionAttackModifier(row.ID);

					if (mod ~= 0) then
						controlTable = g_MyCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_PROMOTION_PROMOTION_GENERIC", Locale.ConvertTextKey(row.Description));
						controlTable.Value:SetText(GetFormattedText(strText, mod, true, true));
					end

					if (attackMod ~= 0) then
						controlTable = g_MyCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_PROMOTION_PROMOTION_ATTACK", Locale.ConvertTextKey(row.Description));
						controlTable.Value:SetText(GetFormattedText(strText, attackMod, true, true));
					end
				end

				if pMyUnit:IsHasPromotion(row.ID) then
					local mod = pTheirUnit:OtherPromotionModifier(row.ID);
					local defenseMod = pTheirUnit:OtherPromotionDefenseModifier(row.ID);

					if (mod ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_PROMOTION_PROMOTION_GENERIC", Locale.ConvertTextKey(row.Description));
						controlTable.Value:SetText(GetFormattedText(strText, mod, false, true));
					end

					if (defenseMod ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_PROMOTION_PROMOTION_DEFENSE", Locale.ConvertTextKey(row.Description));
						controlTable.Value:SetText(GetFormattedText(strText, defenseMod, false, true));
					end
				end
			end


    		
   ----------------------------------------------------------------晋升对晋升的显示效果end----------------------------------------------------------------

			-- Away From Capital Combat Modifier
			if (pMyPlayer:GetAwayFromCapitalCombatModifier() >0) then
				iModifier = pMyPlayer:GetAwayFromCapitalCombatModifier();
				local AFCmax = pMyPlayer:GetAwayFromCapitalCombatModifierMax();
				local pCapital = pMyPlayer:GetCapitalCity();
				local plotDistance = Map.PlotDistance(pMyUnit:GetX(), pMyUnit:GetY(), pCapital:GetX(), pCapital:GetY())
				iModifier = iModifier * plotDistance
				if (iModifier > AFCmax) then
					iModifier = AFCmax
				end
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_AFC_COMBAT_BONUS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
				end
			end
			-- UnitClassAttackModifier
			iModifier = pMyUnit:UnitClassAttackModifier(pTheirUnit:GetUnitClassType());
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				local unitClassType = Locale.ConvertTextKey(GameInfo.UnitClasses[pTheirUnit:GetUnitClassType()].Description);
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_CLASS" , unitClassType );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end



			-- 新增对领域攻击加成
			iModifier = pMyUnit:DomainAttack(pTheirUnit:GetDomainType());
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_VS_DOMAIN");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			-- UnitCombatModifier
			if (pTheirUnit:GetUnitCombatType() ~= -1) then
				iModifier = pMyUnit:UnitCombatModifier(pTheirUnit:GetUnitCombatType());

				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					local unitClassType = Locale.ConvertTextKey(GameInfo.UnitCombatInfos[pTheirUnit:GetUnitCombatType()].Description);
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_CLASS", unitClassType );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end

			-- DomainModifier
			iModifier = pMyUnit:DomainModifier(pTheirUnit:GetDomainType());
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_DOMAIN" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );


			end
			
			-- attackFortifiedMod
			if (pTheirUnit:GetFortifyTurns() > 0) then
				iModifier = pMyUnit:AttackFortifiedModifier();

				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_FORT_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end
			
			-- AttackWoundedMod
			if (pTheirUnit:GetDamage() > 0) then

				iModifier = pMyUnit:AttackWoundedModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_ATTACK_WOUND_UNITS");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
				end

				iModifier = pMyUnit:GetExtraWoundedMod();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_WOUND_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
             ------------------------------------对满血单位加成-------------------------------------
			else
				iModifier = pMyUnit:AttackFullyHealedModifier();

				if (iModifier ~= 0)  then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_FULLY_HEALED_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end

			end
			  -------------------------对不同血量单位加成------------------------------------
			if (pTheirUnit:GetDamage() < (pTheirUnit:GetMaxHitPoints() / 2)) then
				iModifier = pMyUnit:AttackAbove50Modifier();

				if (iModifier ~= 0 ) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_MORE_50_HP_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );	
				end
			else
				iModifier = pMyUnit:AttackBelow50Modifier();

				if (iModifier ~= 0 ) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_LESS_50_HP_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end

			end

			-- HillsAttackModifier
			if (pToPlot:IsHills()) then
				iModifier = pMyUnit:HillsAttackModifier();

				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_HILL_ATTACK_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end
			------------------------------------------------------------------------------------	
	if (pToPlot:IsOpenGround()) then
		
				-- OpenAttackModifier
				iModifier = pMyUnit:OpenAttackModifier();

				if iModifier ~= 0  
				--and (not bRanged)  
				then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_OPEN_TERRAIN_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				   end
			

			
				-- OpenRangedAttackModifier
				iModifier = pMyUnit:OpenRangedAttackModifier();

				if (iModifier ~= 0  and ( bRanged) ) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_OPEN_TERRAIN_RANGE_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
					end
				end
	
		
	
			
			if (pToPlot:IsRoughGround()) then
			
				-- RoughAttackModifier
				iModifier = pMyUnit:RoughAttackModifier();

				if iModifier ~= 0 
				--and (not bRanged)
				 then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ROUGH_TERRAIN_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
		
				-- RoughRangedAttackModifier
			
				iModifier = pMyUnit:RoughRangedAttackModifier();

				if (iModifier ~= 0  and bRanged) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ROUGH_TERRAIN_RANGED_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
					end
				end
		

			------------------------------------------------------------------------------------
			
			if(bRanged) then
				iModifier = pMyUnit:GetRangedAttackModifier();
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RANGED_ATTACK_MODIFIER" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end


			   -- Ranged Flanking bonus
			   	local iNumEnemy = pTheirUnit:GetNumEnemyUnitsAdjacent(pMyUnit);
				if (iNumEnemy>0) then
					iModifier=iNumEnemy* (GameDefines["BONUS_PER_ADJACENT_FRIEND_RANGED"]+pMyUnit:RangedFlankAttackModifier()) ;
					local iFlankModifierRanged = pMyUnit:RangedFlankAttackModifierPercent();
					if (iModifier ~= 0 and iFlankModifierRanged>=0 ) then
					iModifier = iModifier * (100 + iFlankModifierRanged) / 100;
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RANGED_ATTACK_FLANK_MODIFIER" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
					end
				end
				--------------------------------------------------------------------------------
			end
			
			if (pToPlot:GetFeatureType() ~= -1) then
			
				-- FeatureAttackModifier
				iModifier = pMyUnit:FeatureAttackModifier(pToPlot:GetFeatureType());
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					local featureTypeBonus = Locale.ConvertTextKey(GameInfo.Features[pToPlot:GetFeatureType()].Description);
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_INTO_BONUS", featureTypeBonus );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				    end
				end
			--else
	

				-- TerrainAttackModifier	地形加成	

				--if not (bRanged) then

				iModifier = pMyUnit:TerrainAttackModifier(pToPlot:GetTerrainType());
				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					local terrainTypeBonus = Locale.ConvertTextKey( GameInfo.Terrains[pToPlot:GetTerrainType()].Description );
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_INTO_BONUS", terrainTypeBonus  );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
				
				if (pToPlot:IsHills()) then
					iModifier = pMyUnit:TerrainAttackModifier(GameInfo.Terrains["TERRAIN_HILL"].ID);
					if (iModifier ~= 0) then
						controlTable = g_MyCombatDataIM:GetInstance();
						local terrainTypeBonus = Locale.ConvertTextKey( GameInfo.Terrains["TERRAIN_HILL"].Description );
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_INTO_BONUS", terrainTypeBonus  );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
					end
				end
			--end
			--end



			
			-- BarbarianBonuses
			if (pTheirUnit:IsBarbarian()) then

			iModifier=pMyUnit:GetBarbarianCombatBonusTotal()		
			---iModifier = iModifier + Players[pMyUnit:GetOwner()]:GetBarbarianCombatBonus();

				if (iModifier ~= 0) then
					controlTable = g_MyCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_VS_BARBARIANS_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			end

			iModifier = pMyPlayer:GetTraitCityStateCombatModifier();
			if (iModifier ~= 0 and pTheirPlayer:IsMinorCiv()) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_CITY_STATE" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

			----------------------------------------------------------------------------
			-- BONUSES THEIR UNIT GETS
			----------------------------------------------------------------------------
			local movementTheir;
			-------------------------
			-- force damage --
			-------------------------
			--local ForcedDamageValue=pTheirUnit:GetForcedDamageValue()
			--local ChangeDamageValue=pTheirUnit:GetChangeDamageValue()
			--local finalDamageValueReset=ForcedDamageValue+ChangeDamageValue

			local UnitFixDamageValue = GetCSUAScaledFixedDamage(pTheirUnit, pToPlot, pTheirUnit:GetDamageFixValueToUnit(pMyUnit, false))
			-- Budapest CS UA: extra flat damage against an already-wounded target
			if pMyUnit:GetDamage() > 0 then
				UnitFixDamageValue = UnitFixDamageValue + GetCSUAScaledFixedDamage(pTheirUnit, pToPlot, pTheirPlayer:GetCSUAWoundedFixedDamage())
			end
			if UnitFixDamageValue ~= 0 then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_FIXVALUE_SP");
				controlTable.Value:SetText("[COLOR_CYAN]" .. UnitFixDamageValue .. "[ENDCOLOR] :");
			end
			local TheirChangeDamageValue = GetCSUAScaledFixedDamage(pTheirUnit, pToPlot, pTheirUnit:GetChangeDamageValue())
			if(TheirChangeDamageValue < 0 and pTheirUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR) then
				local ChangeDamageValue=TheirChangeDamageValue
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CHANGE_DAMAGEVALUE_SUPPORT_SP");
				controlTable.Value:SetText("[COLOR_CYAN]" .. ChangeDamageValue .. "[ENDCOLOR] :");
			end
			--end
			-------------------------
			-- Ranged Support Fire --
			-------------------------
			if(pTheirUnit:IsRangedSupportFire() == true) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RANGED_SUPPORT" );
				controlTable.Value:SetText("");
			end

	

			-------------------------
			--NoResourcePunishment--
			-------------------------
			if(pTheirUnit:IsNoResourcePunishment() == true) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NO_RS_PSH" );
				controlTable.Value:SetText("");
			end

			-------------------------
			--Nocapture--
			-------------------------
			if(pTheirUnit:IsCannotBeCapturedUnit() == true) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NO_CAPTURE" );
				controlTable.Value:SetText("");
			end

			---------------------
			-- 撤退几率 --
			---------------------
			if (not bRanged) then
				iChance = pTheirUnit:GetWithdrawChance(pMyUnit,true);
				if (iChance >= 0) then
				  controlTable = g_TheirCombatDataIM:GetInstance();
				  controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_WITHDRAW_CHANCE", iChance);
				  controlTable.Value:SetText("");
				  --controlTable.Value:SetText( GetFormattedText(strText, iChance, false, true, "[COLOR_CYAN]") );
				end		
			end		

			-------------------------
			-- Movement Immunity ----
			-------------------------
			movementTheir = pTheirUnit:GetZOCStatus();
			if(movementTheir ~= "") then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(movementTheir);
				controlTable.Value:SetText("");
			end
			----------------------------------------------------------------------------
			-- 结束
			----------------------------------------------------------------------------

			Controls.TheirDamageValue:SetText("[COLOR_RED]" .. iTheirDamageInflicted .. "[ENDCOLOR]");
			
			Controls.TheirStrengthValue:SetText( Locale.ToNumber(iTheirStrength / 100, "#.##"));
			


			if (pTheirUnit:IsCombatUnit()) then

				-- Air sweep: the interceptor fights with its ranged ATTACK stack, so show the
				-- modifiers the DLL folds into GetInterceptionCombatStrength instead of defense.
				if (bAirSweep) then
					AddAttackStrengthBonusEntries(pTheirUnit, pMyUnit, pFromPlot, g_TheirCombatDataIM, false, true);
				else

				------------------------------------------------------------------------------------
				--sql中有两种方式表示不等于，一种是"<>"(不含引号)，另一种是"!="(不含引号)，用法是一样的。
				----------------------------修复远程防御力不显示并拆分--------------
  
				iModifierFinal = pTheirUnit:GetDefenseModifier()+pTheirUnit:GetRangedDefenseModifier()

				if iModifierFinal ~= 0 then
				if pMyUnit:GetBaseRangedCombatStrength() >0  then
				if UI.GetInterfaceMode()~=InterfaceModeTypes.INTERFACEMODE_ATTACK and UI.GetInterfaceMode() ~= InterfaceModeTypes.INTERFACEMODE_MOVE_TO then
					    controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_SP_ENEMY_COVER_PENALTY" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifierFinal, false, true) );
						   end	
						end	
					end						
				----------------------------近战防御力加成显示--------------
				-- Defense Modifier
				local iModifier = pTheirUnit:GetDefenseModifier()+pTheirUnit:GetMeleeDefenseModifier();
				--local iMeleeModifier = 0
				if (iModifier ~= 0) then
				if (not bRanged) then
				--if UI.GetInterfaceMode()==InterfaceModeTypes.INTERFACEMODE_ATTACK or UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_MOVE_TO then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_DEFENSE_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				   end
		        end

              
			  
			-- 新增 Defense Modifier
		    local iModifier = pTheirUnit:GetNumTimesBeFallBackThisTurn() * pTheirUnit:GetBeFallBackDefenseMod()
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DEFENSE_BE_FALLBACK_MOD");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end



			iModifier = pTheirPlayer:GetTraitCityStateFriendshipModifier() + pTheirUnit:GetAllyCityStateCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_CITY_STATE_FRENDSHIP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			--Extra Resouce and Happiness Bonus
			iModifier = pTheirUnit:GetResourceCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();	
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RESOURCE_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			iModifier = pTheirUnit:GetHappinessCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EXCESS_HAPINESS_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			--Different Religion Bonus (Attack)
			iModifier = pTheirUnit:GetDifferentReligionAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DIFFERENT_RELIGION_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Golden Age Turn Bonus (Attack)
			iModifier = pTheirUnit:GetGoldenAgeTurnAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLDEN_AGE_TURN_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Follower Count Bonus
			iModifier = pTheirUnit:GetFollowerCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWER_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Following City Count Bonus
			iModifier = pTheirUnit:GetFollowingCityCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWING_CITY_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			-- Nearby Unit Promotion modifier
			iModifier = pTheirUnit:GetNearbyUnitPromotionBonus();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_UNIT_PROMOTION_NEAR_SP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			-- Area-effect promotion: nearby friendly unit gives combat modifier
			iModifier = pTheirUnit:GetGiveCombatModToUnit();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GIVE_COMBAT_MOD_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			-- Nearby city combat modifier (NearbyCity / FriendlyCity / EnemyCity)
			iModifier = pTheirUnit:GetNearbyCityBonusCombatMod();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NEARBY_CITY_COMBAT_MOD_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Gold/Culture/Faith Bonus
				iModifier = pTheirUnit:GetGoldDefenseBonus();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();		
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLD_DEFENSE_BONUS");
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
				iModifier = pTheirUnit:GetCultureDefenseBonus();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();		
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CULTURE_DEFENSE_BONUS");
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
				iModifier = pTheirUnit:GetFaithDefenseBonus();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();		
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FAITH_DEFENSE_BONUS");
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
				end
			

			------新增原始首都数量加成
			iModifier = pTheirUnit:GetNumOriginalCapitalAttackMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumOriginalCapital()>1 ) then
			 local inum =pTheirPlayer:GetNumOriginalCapital()-1
			 if inum>GameDefines["ORIGINAL_CAPITAL_MODMAX"]   then
			 inum =GameDefines["ORIGINAL_CAPITAL_MODMAX"]
			 end 
			 iModifier = pTheirUnit:GetNumOriginalCapitalDefenseMod()* inum
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ORIGINAL_CAPITAL_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end


	

        	------新增高度坐标加成
			--iModifier = pTheirUnit:GetTotalHeightMod(pFromPlot);
			--if (iModifier ~= 0 ) then
				--controlTable = g_TheirCombatDataIM:GetInstance();		
				--controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_HEIGHT_BONUS");
				--controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			--end

			------新增黄金时代加成
			iModifier = pTheirUnit:GoldenAgeModTotal();
			if (iModifier ~= 0 and  pTheirPlayer:IsGoldenAge()) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GOLDENAGE_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end

		------新增与首都同大陆加成
			  iModifier = pTheirUnit:GetOnCapitalLandDefenseMod();
			  if pTheirPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pTheirPlayer:GetCapitalCity():GetX(),pTheirPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = pTheirUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea == pCapitalArea) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_SAME_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
			end

			------新增与首都不同大陆加成
			  iModifier = pTheirUnit:GetOutsideCapitalLandDefenseMod();
			  if pTheirPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pTheirPlayer:GetCapitalCity():GetX(),pTheirPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = pTheirUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea ~= pCapitalArea) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_DIFFERENT_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
			end

			
			------新增杰作数量加成
			iModifier = pTheirUnit:GetNumWorkDefenseMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumGreatWorks()>0) then
			    iModifier =pTheirUnit:GetNumWorkDefenseMod()*pTheirPlayer:GetNumGreatWorks()
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GREATWORK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end

			------新增世界奇观数量加成
			iModifier = pTheirUnit:GetNumWonderDefenseMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumWorldWonders()>0) then
			    iModifier =pTheirUnit:GetNumWonderDefenseMod()*pTheirPlayer:GetNumWorldWonders()
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_WORLDWONDER_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end

			------新增间谍数量加成
			iModifier = pTheirUnit:GetNumSpyDefenseMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumSpies()>0) then
			    iModifier =pTheirUnit:GetNumSpyDefenseMod()*pTheirPlayer:GetNumSpies()
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_SPY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end


			-- 新增间谍对领域防御加成
				
			iModifier = pTheirUnit:GetNumSpyStayAttackMod();
			if (iModifier ~= 0 and Teams[pTheirUnit:GetTeam()]:HasSpyAtTeam(pMyUnit:GetTeam()) ) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ATTACK_BUFF_SPY");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end

			------新增临近敌军数量加成
			iModifier = pTheirUnit:GetNearNumEnemyDefenseMod();
			local bonus = pTheirUnit:GetNumEnemyAdjacent()
			iModifier =iModifier*bonus
			if (iModifier ~= 0 ) then			    	
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NUM_ENARBYENEMY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end

			------新增损失血量加成
			iModifier = pTheirUnit:GetCurrentHitPointDefenseMod();
			local Hitbonus = pTheirUnit:GetMaxHitPoints()-pTheirUnit:GetCurrHitPoints()
			if pTheirUnit:GetMaxHitPoints()-pTheirUnit:GetCurrHitPoints()>100 then
			Hitbonus =100
			end
			if (iModifier ~= 0 and Hitbonus~=0 ) then
			    iModifier =pTheirUnit:GetCurrentHitPointDefenseMod()*Hitbonus	
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_LEFT_HITPOINT_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end

			-- WoundedMod
            if (pMyUnit:GetDamage() > 0) then
                iModifier = pTheirUnit:GetExtraWoundedMod();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_WOUND_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
             ------------------------------------对满血单位加成-------------------------------------
			else
				iModifier = pTheirUnit:AttackFullyHealedModifier();

				if (iModifier ~= 0)  then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_FULLY_HEALED_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end

			end
			  -------------------------对不同血量单位加成------------------------------------
			if (pMyUnit:GetDamage() < (pMyUnit:GetMaxHitPoints() / 2)) then
				iModifier = pTheirUnit:AttackAbove50Modifier();

				if (iModifier ~= 0 ) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_MORE_50_HP_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );	
				end
			else
				iModifier = pTheirUnit:AttackBelow50Modifier();

				if (iModifier ~= 0 ) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_VS_LESS_50_HP_UNITS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end

			end
	


			-- 新增伤
				-- Damaged unit (cannot combine with other modifiers as it is multiplicative with them)
				iModifier = pTheirUnit:GetDamageCombatModifier(bRanged);
				if (iModifier ~= 0 ) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_UNITCOMBAT_DAMAGE_MODIFIER" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end

				-- Empire Unhappy
				iModifier = pTheirUnit:GetUnhappinessCombatPenalty();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					if(pTheirPlayer:IsEmpireVeryUnhappy()) then
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_VERY_UNHAPPY_PENALTY" );
					else
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_UNHAPPY_PENALTY" );
					end
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end

				-- Lack Strategic Resources
				iModifier = pTheirUnit:GetStrategicResourceCombatPenalty();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_STRATEGIC_RESOURCE" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
				
				-- Adjacent Modifier
				iModifier = pTheirUnit:GetAdjacentModifier();
				if (iModifier ~= 0) then
					local bCombatUnit = true;
					if (pTheirUnit:IsFriendlyUnitAdjacent(bCombatUnit)) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_ADJACENT_FRIEND_UNIT_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end

				-- Plot Defense
				iModifier = pToPlot:DefenseModifier(pTheirUnit:GetTeam(), false, false);
				if (iModifier < 0 or not pTheirUnit:NoDefensiveBonus()) then

					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TERRAIN_MODIFIER" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
	--					strString.append(GetLocalizedText("TXT_KEY_COMBAT_PLOT_TILE_MOD", iModifier));
					end
				end

				-- FortifyModifier
				iModifier = pTheirUnit:FortifyModifier();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_FORTIFICATION_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
	--				strString.append(GetLocalizedText("TXT_KEY_COMBAT_PLOT_FORTIFY_MOD", iModifier));
				end
				
				-- Great General bonus
				if (pTheirUnit:IsNearGreatGeneral()) then
					iModifier = GetBonusEffect(pTheirUnit) ---dll新增的光环效果
					controlTable = g_TheirCombatDataIM:GetInstance();
					if (pTheirUnit:GetDomainType() == DomainTypes.DOMAIN_LAND) then
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GG_NEAR" );
					else
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GA_NEAR" );
					end
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					
					-- Ignores Great General penalty
					if (pTheirUnit:IsIgnoreGreatGeneralBenefit()) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_IGG");
						controlTable.Value:SetText(GetFormattedText(strText, -iModifier, false, true));
					end
				end
				
				-- Great General stack bonus
				if (pTheirUnit:GetGreatGeneralCombatModifier() ~= 0 and pTheirUnit:IsStackedGreatGeneral()) then
					iModifier = pTheirUnit:GetGreatGeneralCombatModifier();
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_GG_STACKED" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
				
				-- Reverse Great General bonus
				if (pTheirUnit:GetReverseGreatGeneralModifier() ~= 0) then
					iModifier = pTheirUnit:GetReverseGreatGeneralModifier();
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_REVERSE_GG_NEAR" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end 
				
				-- Nearby improvement modifier
				if (pTheirUnit:GetNearbyImprovementModifier() ~= 0) then
					iModifier = pTheirUnit:GetNearbyImprovementModifier();
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_IMPROVEMENT_NEAR" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end

				-- Flanking bonus
				if (not bRanged) then
					iNumAdjacentFriends = pMyUnit:GetNumEnemyUnitsAdjacent(pTheirUnit);
					if (iNumAdjacentFriends > 0) then
						iModifier = iNumAdjacentFriends * GameDefines["BONUS_PER_ADJACENT_FRIEND"];
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_FLANKING_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end
				
				-- ExtraCombatPercent
				iModifier = pTheirUnit:GetExtraCombatPercent();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_EXTRA_PERCENT" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
	--				strString.append(GetLocalizedText("TXT_KEY_COMBAT_PLOT_EXTRA_STRENGTH", iModifier));
				end


				-- Extra Combat Percent From Building
				iModifier = pTheirUnit:GetCombatModifierFromBuilding();
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText("TXT_KEY_STRATEGIC_ENVIRONMENT_COMBAT_MOD");
					controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
				end

				-- Bonus for fighting in one's lands
				if (pToPlot:IsFriendlyTerritory(iTheirPlayer)) then
					iModifier = pTheirUnit:GetFriendlyLandsModifier();
					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FIGHT_AT_HOME_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
					
					iModifier = pTheirPlayer:GetFoundedReligionFriendlyCityCombatMod(pToPlot);
					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FRIENDLY_CITY_BELIEF_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end
				
				-- Bonus for fighting outside one's lands
				if (not pToPlot:IsFriendlyTerritory(iTheirPlayer)) then
					
					-- General combat mod
					iModifier = pTheirUnit:GetOutsideFriendlyLandsModifier();
					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_OUTSIDE_HOME_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
					
					iModifier = pTheirPlayer:GetFoundedReligionEnemyCityCombatMod(pToPlot);
					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ENEMY_CITY_BELIEF_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end
				

				-- UnitClassDefenseModifier
				iModifier = pTheirUnit:UnitClassDefenseModifier(pMyUnit:GetUnitClassType());
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					local unitClassBonus = Locale.ConvertTextKey(GameInfo.UnitClasses[pMyUnit:GetUnitClassType()].Description);
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_VS_CLASS", unitClassBonus );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end


			-- 新增对领域防御加成
			iModifier = pTheirUnit:DomainDefense(pMyUnit:GetDomainType());
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DEFENSE_VS_DOMAIN");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end


				-- UnitCombatModifier
				if (pMyUnit:GetUnitCombatType() ~= -1) then
					iModifier = pTheirUnit:UnitCombatModifier(pMyUnit:GetUnitCombatType());

					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						local unitClassType = Locale.ConvertTextKey(GameInfo.UnitCombatInfos[pMyUnit:GetUnitCombatType()].Description);
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_VS_CLASS", unitClassType );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end


				-- 临近战斗类型
				iModifier = pTheirUnit:PerAdjacentUnitCombatModifier() + pTheirUnit:PerAdjacentUnitCombatDefenseMod();
				if (iModifier ~= 0 ) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					--local unitClassType = Locale.ConvertTextKey(GameInfo.UnitClasses[pTheirUnit:GetUnitClassType()].Description);
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_PER_ADJACENT_UNIT_COMBAT" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end

				-- DomainModifier
				iModifier = pTheirUnit:DomainModifier(pMyUnit:GetDomainType());
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_VS_DOMAIN" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );

				end
				
				-- HillsDefenseModifier
				if (pToPlot:IsHills()) then
					iModifier = pTheirUnit:HillsDefenseModifier();

					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_HILL_DEFENSE_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end
				
				-- OpenDefenseModifier
				if (pToPlot:IsOpenGround()) then
					iModifier = pTheirUnit:OpenDefenseModifier();

					--if (iModifier ~= 0 and (not bRanged)) then  ----对远程无效
					  if (iModifier ~= 0 ) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_OPEN_TERRAIN_DEF_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end
				
				-- RoughDefenseModifier
				if (pToPlot:IsRoughGround()) then
					iModifier = pTheirUnit:RoughDefenseModifier();

					---if (iModifier ~= 0  and (not bRanged) ) then   ----对远程无效
					if (iModifier ~= 0 ) then   ----对远程无效
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_ROUGH_TERRAIN_DEF_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end
	
				-- CombatBonusVsHigherTech
				if (pToPlot:GetOwner() == iTheirPlayer) then
					iModifier = pTheirPlayer:GetCombatBonusVsHigherTech();

					if (iModifier ~= 0 and pMyUnit:IsHigherTechThan(pTheirUnit:GetUnitType())) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TRAIT_LOW_TECH_BONUS" );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				end

				-- Away From Capital Combat Modifier
				if (pTheirPlayer:GetAwayFromCapitalCombatModifier() >0) then
					iModifier = pTheirPlayer:GetAwayFromCapitalCombatModifier();
					local AFCmax = pTheirPlayer:GetAwayFromCapitalCombatModifierMax();
					local pCapital = pTheirPlayer:GetCapitalCity();
					local plotDistance = Map.PlotDistance(pTheirUnit:GetX(), pTheirUnit:GetY(), pCapital:GetX(), pCapital:GetY())
					iModifier = iModifier * plotDistance
					if (iModifier > AFCmax) then
						iModifier = AFCmax
					end
					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						controlTable.Text:LocalizeAndSetText("TXT_KEY_AFC_COMBAT_BONUS");
						controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
					end
				end
				
				-- CombatBonusVsLargerCiv
				iModifier = pTheirPlayer:GetCombatBonusVsLargerCiv();
				if (iModifier ~= 0 and pMyUnit:IsLargerCivThan(pTheirUnit)) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TRAIT_SMALL_SIZE_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
				
				-- 对高人口数量加成
			iModifier = pTheirUnit:GetAntiHigherPopMod();
			if (iModifier ~= 0 and pMyUnit:IsHigherPopThan(pTheirUnit)) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TRAIT_LOW_POP_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end

							
				-- CapitalDefenseModifier
				iModifier = pTheirUnit:CapitalDefenseModifier();
				if (iModifier > 0) then
				
					-- Compute distance to capital
					local pCapital = pTheirPlayer:GetCapitalCity();
					
					if (pCapital ~= nil) then

						local plotDistance = Map.PlotDistance(pCapital:GetX(), pCapital:GetY(), pTheirUnit:GetX(), pTheirUnit:GetY());
						iModifier = iModifier + (plotDistance * pTheirUnit:CapitalDefenseFalloff());

						if (iModifier > 0) then
							controlTable = g_TheirCombatDataIM:GetInstance();
							controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_CAPITAL_DEFENSE_BONUS" );
							controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
						end
					end
				end
		
				if (pToPlot:GetFeatureType() ~= -1) then
				
					-- FeatureDefenseModifier
					iModifier = pTheirUnit:FeatureDefenseModifier(pToPlot:GetFeatureType());
					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						local typeBonus = Locale.ConvertTextKey(GameInfo.Features[pToPlot:GetFeatureType()].Description);
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_DEFENSE_TERRAIN", typeBonus );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
				else
				
					-- TerrainDefenseModifier		
					iModifier = pTheirUnit:TerrainDefenseModifier(pToPlot:GetTerrainType());
					if (iModifier ~= 0) then
						controlTable = g_TheirCombatDataIM:GetInstance();
						local typeBonus = Locale.ConvertTextKey(GameInfo.Terrains[pToPlot:GetTerrainType()].Description);
						controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_DEFENSE_TERRAIN", typeBonus );
						controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
					end
					
					if (pToPlot:IsHills()) then
						iModifier = pTheirUnit:TerrainDefenseModifier(GameInfo.Terrains["TERRAIN_HILL"].ID);
						if (iModifier ~= 0) then
							controlTable = g_TheirCombatDataIM:GetInstance();
							local terrainTypeBonus = Locale.ConvertTextKey( GameInfo.Terrains["TERRAIN_HILL"].Description );
							controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_DEFENSE_TERRAIN", terrainTypeBonus  );
							controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
						end
					end
				end
				end

			end
			
			--------------------------
			-- AIR INTERCEPT PREVIEW --
			--------------------------
			if (bInterceptPossible) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_AIR_INTERCEPT_WARNING1");
				controlTable.Value:SetText("");
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_AIR_INTERCEPT_WARNING2");
				controlTable.Value:SetText("");
			end
			if (iNumVisibleAAUnits > 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_VISIBLE_AA_UNITS", iNumVisibleAAUnits);
				controlTable.Value:SetText("");
			end
			
			
		end
	end
	
    Controls.MyCombatResultsStack:CalculateSize();
    Controls.TheirCombatResultsStack:CalculateSize();
    
    local sizeX = Controls.DetailsGrid:GetSizeX();
    Controls.DetailsGrid:DoAutoSize();
    Controls.DetailsGrid:SetSizeX( sizeX );
    Controls.DetailsSeperator:SetSizeY( Controls.DetailsGrid:GetSizeY() );
    Controls.DetailsGrid:ReprocessAnchoring();
end





function UpdateCombatOddsCityVsUnit(myCity, theirUnit)
	
	-- Reset bonuses
	g_MyCombatDataIM:ResetInstances();
	g_TheirCombatDataIM:ResetInstances();
	
	--Set Initial Values
	local myCityMaxHP = myCity:GetMaxHitPoints();
	local myCityCurHP = myCity:GetDamage();
	local myCityDamageInflicted = myCity:RangeCombatDamage(theirUnit, nil);
	local myCityStrength = myCity:GetStrengthValue(true);
	
	local theirUnitMaxHP = theirUnit:GetMaxHitPoints();
	local theirUnitCurHP = theirUnit:GetDamage();
	local theirUnitDamageInflicted = 0;
	local theirUnitStrength = myCity:RangeCombatUnitDefense(theirUnit);
	local iTheirPlayer = theirUnit:GetOwner();
	local pTheirPlayer = Players[iTheirPlayer];



	--------------------------------------------------新增抵扣的最终伤害--------------------------------------------------
	local pCSUABattlePlot = theirUnit:GetPlot()
	local iTheirForcedDamage = GetCSUAScaledFixedDamage(theirUnit, pCSUABattlePlot, theirUnit:GetForcedDamageValue())
	if iTheirForcedDamage ~= 0 then
			    if iTheirForcedDamage > 0 then
			    myCityDamageInflicted = iTheirForcedDamage
				   end
				end

	local iTheirChangeDamage = GetCSUAScaledFixedDamage(theirUnit, pCSUABattlePlot, theirUnit:GetChangeDamageValue())
	if  iTheirChangeDamage ~= 0 then
				myCityDamageInflicted = myCityDamageInflicted + iTheirChangeDamage
				if myCityDamageInflicted < 0 then
				myCityDamageInflicted=0
				end
            end
--------------------------------------------------end--------------------------------------------------

	-- Milan CS UA: the attacking unit may take reduced damage from the city. Mirrors the DLL's
	-- damage-taken scale (the city itself is never protected by this effect).
	local iMilanCityAttackerScale = theirUnit:GetCSUADamageTakenScale(nil, myCity)
	if iMilanCityAttackerScale ~= 100 then
		myCityDamageInflicted = math.floor(myCityDamageInflicted * iMilanCityAttackerScale / 100)
	end

	if (myCityDamageInflicted > theirUnitMaxHP) then
		myCityDamageInflicted = theirUnitMaxHP;
	end
	
	-- City vs Unit is ranged attack
	Controls.RangedAttackIndicator:SetHide(false);
	Controls.RangedAttackButtonLabel:SetText(Locale.ToUpper(Locale.ConvertTextKey("TXT_KEY_INTERFACEMODE_RANGE_ATTACK")));
	
	-- Their Damage
	Controls.TheirDamageValue:SetText("[COLOR_RED]" .. theirUnitDamageInflicted .. "[ENDCOLOR]");
	
	-- Their Strength
	Controls.TheirStrengthValue:SetText( Locale.ToNumber(theirUnitStrength / 100, "#.##"));

	-- My Damage
	Controls.MyDamageValue:SetText("[COLOR_GREEN]" .. myCityDamageInflicted .. "[ENDCOLOR]");
	
	-- My Strength
	Controls.MyStrengthValue:SetText( Locale.ToNumber(myCityStrength / 100, "#.##"));
	
	DoUpdateHealthBars(myCityMaxHP, theirUnitMaxHP, myCityCurHP, theirUnitCurHP, myCityDamageInflicted, theirUnitDamageInflicted);
	
	Controls.RangedAttackIndicator:SetHide(false);
	Controls.SafeAttackIndicator:SetHide(true);
	Controls.RiskyAttackIndicator:SetHide(true);
	Controls.TotalVictoryIndicator:SetHide(true);
	Controls.MajorVictoryIndicator:SetHide(true);
	Controls.SmallVictoryIndicator:SetHide(true);
	Controls.SmallDefeatIndicator:SetHide(true);
	Controls.MajorDefeatIndicator:SetHide(true);
	Controls.TotalDefeatIndicator:SetHide(true);
	Controls.StalemateIndicator:SetHide(true);



	----------------------------------------------------------------------------
	-- BONUSES THEIR UNIT GETS
			-------------------------
			-- force damage --
			-------------------------
			if theirUnit:GetChangeDamageValue() < 0 and theirUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR  then
			    local ChangeDamageValue=theirUnit:GetChangeDamageValue()
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CHANGE_DAMAGEVALUE_SUPPORT",ChangeDamageValue);
				controlTable.Value:SetText("");
			end

	
	-- Show some bonuses
	if (theirUnit:IsCombatUnit()) then

		local myPlayerID = myCity:GetOwner();
		local myPlayer = Players[myPlayerID];
		
		local theirPlayerID = theirUnit:GetOwner();
		local theirPlayer = Players[theirPlayerID];
		
		local theirPlot = theirUnit:GetPlot();
		

	-- 新增伤
		-- Away From Capital Combat Modifier
		if (pTheirPlayer:GetAwayFromCapitalCombatModifier() >0) then
			iModifier = pTheirPlayer:GetAwayFromCapitalCombatModifier();
			local AFCmax = pTheirPlayer:GetAwayFromCapitalCombatModifierMax();
			local pCapital = pTheirPlayer:GetCapitalCity();
			local plotDistance = Map.PlotDistance(theirUnit:GetX(), theirUnit:GetY(), pCapital:GetX(), pCapital:GetY())
			iModifier = iModifier * plotDistance
			if (iModifier > AFCmax) then
				iModifier = AFCmax
			end
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_AFC_COMBAT_BONUS");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, true, true));
			end
		end
		iModifier = theirUnit:GetDamageCombatModifier(true);
		if (iModifier ~= 0 ) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText( "TXT_KEY_UNITCOMBAT_DAMAGE_MODIFIER" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
		end


		-- Empire Unhappy
		iModifier = theirUnit:GetUnhappinessCombatPenalty();
		if (iModifier ~= 0) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			if(theirPlayer:IsEmpireVeryUnhappy()) then
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_VERY_UNHAPPY_PENALTY" );
			else
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EMPIRE_UNHAPPY_PENALTY" );
			end
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
		end

		-- Lack Strategic Resources
		iModifier = theirUnit:GetStrategicResourceCombatPenalty();
		if (iModifier ~= 0) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_STRATEGIC_RESOURCE" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
		end
		
		-- Adjacent Modifier
		iModifier = theirUnit:GetAdjacentModifier();
		if (iModifier ~= 0) then
			local bCombatUnit = true;
			if (theirUnit:IsFriendlyUnitAdjacent(bCombatUnit)) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_ADJACENT_FRIEND_UNIT_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		end


		-- 临近战斗类型
		iModifier = theirUnit:PerAdjacentUnitCombatModifier() + theirUnit:PerAdjacentUnitCombatDefenseMod();
		if (iModifier ~= 0 ) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_PER_ADJACENT_UNIT_COMBAT" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
		end
		
		-- Plot Defense
		iModifier = theirPlot:DefenseModifier(theirUnit:GetTeam(), false, false);
		if (iModifier < 0 or not theirUnit:NoDefensiveBonus()) then
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_TERRAIN_MODIFIER" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		end

		-- FortifyModifier
		iModifier = theirUnit:FortifyModifier();
		if (iModifier ~= 0) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_FORTIFICATION_BONUS" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
--				strString.append(GetLocalizedText("TXT_KEY_COMBAT_PLOT_FORTIFY_MOD", iModifier));
		end
		
		-- Great General bonus
		if (theirUnit:IsNearGreatGeneral()) then
			iModifier =GetBonusEffect(theirUnit)
			controlTable = g_TheirCombatDataIM:GetInstance();
			if (theirUnit:GetDomainType() == DomainTypes.DOMAIN_LAND) then
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GG_NEAR" );
			else
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GA_NEAR" );
			end
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			
			-- Ignores Great General penalty
			if (theirUnit:IsIgnoreGreatGeneralBenefit()) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_IGG");
				controlTable.Value:SetText(GetFormattedText(strText, -iModifier, false, true));
			end
		end
		
		-- Great General stacked bonus
		if (theirUnit:GetGreatGeneralCombatModifier() ~= 0 and theirUnit:IsStackedGreatGeneral()) then
			iModifier = theirUnit:GetGreatGeneralCombatModifier();
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_GG_STACKED" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
		end
		
		-- ExtraCombatPercent
		iModifier = theirUnit:GetExtraCombatPercent();
		if (iModifier ~= 0) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_EXTRA_PERCENT" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
--				strString.append(GetLocalizedText("TXT_KEY_COMBAT_PLOT_EXTRA_STRENGTH", iModifier));
		end

		-- Extra Combat Percent From Building
		iModifier = theirUnit:GetCombatModifierFromBuilding();
		if (iModifier ~= 0) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText("TXT_KEY_STRATEGIC_ENVIRONMENT_COMBAT_MOD");
			controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
		end

		-- Bonus for fighting in one's lands
		if (theirPlot:IsFriendlyTerritory(iTheirPlayer)) then
			iModifier = theirUnit:GetFriendlyLandsModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FIGHT_AT_HOME_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
	
			iModifier = pTheirPlayer:GetFoundedReligionFriendlyCityCombatMod(theirPlot);
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FRIENDLY_CITY_BELIEF_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		end
		
		-- Bonus for fighting outside one's lands
		if (not theirPlot:IsFriendlyTerritory(iTheirPlayer)) then
			
			-- General combat mod
			iModifier = theirUnit:GetOutsideFriendlyLandsModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_OUTSIDE_HOME_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			
			iModifier = pTheirPlayer:GetFoundedReligionEnemyCityCombatMod(theirPlot);
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_ENEMY_CITY_BELIEF_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		end
		
		-- Defense Modifier
		local iModifier = theirUnit:GetDefenseModifier();
		if (iModifier ~= 0) then
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_DEFENSE_BONUS" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
		end


			-- 新增 Defense Modifier
		    local iModifier = theirUnit:GetNumTimesBeFallBackThisTurn() * theirUnit:GetBeFallBackDefenseMod()
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DEFENSE_BE_FALLBACK_MOD");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end


			local iModifier = theirPlayer:GetTraitCityStateFriendshipModifier() + theirUnit:GetAllyCityStateCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_BONUS_CITY_STATE_FRENDSHIP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			--Extra Resouce and Happiness Bonus
			local iModifier = theirUnit:GetResourceCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();	
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_RESOURCE_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			iModifier = theirUnit:GetHappinessCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_EXCESS_HAPINESS_MODIFIER");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			--Different Religion Bonus (Attack)
			iModifier = theirUnit:GetDifferentReligionAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_DIFFERENT_RELIGION_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Golden Age Turn Bonus (Attack)
			iModifier = theirUnit:GetGoldenAgeTurnAttackModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLDEN_AGE_TURN_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Follower Count Bonus
			iModifier = theirUnit:GetFollowerCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWER_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Following City Count Bonus
			iModifier = theirUnit:GetFollowingCityCountCombatModifier();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FOLLOWING_CITY_COUNT_MODIFIER");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			-- Nearby Unit Promotion modifier
			iModifier = theirUnit:GetNearbyUnitPromotionBonus();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText("TXT_KEY_EUPANEL_UNIT_PROMOTION_NEAR_SP");
				controlTable.Value:SetText(GetFormattedText(strText, iModifier, false, true));
			end
			-- Area-effect promotion: nearby friendly unit gives combat modifier
			iModifier = theirUnit:GetGiveCombatModToUnit();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GIVE_COMBAT_MOD_NEAR_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			-- Nearby city combat modifier (NearbyCity / FriendlyCity / EnemyCity)
			iModifier = theirUnit:GetNearbyCityBonusCombatMod();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NEARBY_CITY_COMBAT_MOD_SP" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			--Gold/Culture/Faith Bonus
			iModifier = theirUnit:GetGoldDefenseBonus();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GOLD_DEFENSE_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			iModifier = theirUnit:GetCultureDefenseBonus();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CULTURE_DEFENSE_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			iModifier = theirUnit:GetFaithDefenseBonus();
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_FAITH_DEFENSE_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		
			------新增原始首都数量加成
			iModifier = theirUnit:GetNumOriginalCapitalDefenseMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumOriginalCapital()>1 ) then
			 local inum =pTheirPlayer:GetNumOriginalCapital()-1
			 if inum>GameDefines["ORIGINAL_CAPITAL_MODMAX"]   then
			 inum =GameDefines["ORIGINAL_CAPITAL_MODMAX"]
			 end 
			 iModifier = theirUnit:GetNumOriginalCapitalDefenseMod()* inum
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ORIGINAL_CAPITAL_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		
			------新增黄金时代加成
			iModifier = theirUnit:GoldenAgeModTotal();
			if (iModifier ~= 0 and  pTheirPlayer:IsGoldenAge()) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GOLDENAGE_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end


			------新增与首都同大陆加成
			  iModifier = theirUnit:GetOnCapitalLandDefenseMod();
			  if pTheirPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pTheirPlayer:GetCapitalCity():GetX(),pTheirPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = theirUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea == pCapitalArea) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_SAME_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
			end

			------新增与首都不同大陆加成
			  iModifier = theirUnit:GetOutsideCapitalLandDefenseMod();
			  if pTheirPlayer:GetCapitalCity()~=nil then
			  local pCapitalPlot = Map.GetPlot(pTheirPlayer:GetCapitalCity():GetX(),pTheirPlayer:GetCapitalCity():GetY())
	          local pCapitalArea = pCapitalPlot:GetArea() 
	          local pArea = theirUnit:GetPlot():GetArea()	
			  if (iModifier ~= 0 and  pArea ~= pCapitalArea) then
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_ON_DIFFERENT_CAPITAL_LAND_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
			end



			
			------新增杰作数量加成
			iModifier = theirUnit:GetNumWorkDefenseMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumGreatWorks()>0) then
			    iModifier =theirUnit()*pTheirPlayer:GetNumGreatWorks()
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_GREATWORK_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end
			------新增世界奇观数量加成
			iModifier = theirUnit:GetNumWonderDefenseMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumWorldWonders()>0) then
			    iModifier =theirUnit:GetNumWonderDefenseMod()*pTheirPlayer:GetNumWorldWonders()
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_WORLDWONDER_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end

			------新增间谍数量加成
			iModifier = theirUnit:GetNumSpyDefenseMod();
			if (iModifier ~= 0 and  pTheirPlayer:GetNumSpies()>0) then
			    iModifier =theirUnit:GetNumSpyDefenseMod()*pTheirPlayer:GetNumSpies()
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_PLAYER_SPY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end


			------新增损失血量加成
			iModifier = theirUnit:GetCurrentHitPointDefenseMod();
			local Hitbonus = theirUnit:GetMaxHitPoints()-theirUnit:GetCurrHitPoints()
			if theirUnit:GetMaxHitPoints()-theirUnit:GetCurrHitPoints()>100 then
			Hitbonus =100
			end
			if (iModifier ~= 0 and Hitbonus~=0 ) then
			    iModifier =theirUnit:GetCurrentHitPointDefenseMod()*Hitbonus	
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_LEFT_HITPOINT_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end


			------新增临近敌军数量加成
			iModifier = theirUnit:GetNearNumEnemyDefenseMod();
			local bonus = theirUnit:GetNumEnemyAdjacent()
			iModifier =iModifier*bonus	
			if (iModifier ~= 0 ) then		    
				controlTable = g_TheirCombatDataIM:GetInstance();		
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_NUM_ENARBYENEMY_BONUS");
				controlTable.Value:SetText( GetFormattedText(strText, iModifier,false, true) );
			end
		
		-- HillsDefenseModifier
		if (theirPlot:IsHills()) then
			iModifier = theirUnit:HillsDefenseModifier();

			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_HILL_DEFENSE_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		end
		
		-- OpenDefenseModifier
		if (theirPlot:IsOpenGround()) then
			iModifier = theirUnit:OpenDefenseModifier();

			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_OPEN_TERRAIN_DEF_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		end
		
		-- RoughDefenseModifier
		if (theirPlot:IsRoughGround()) then
			iModifier = theirUnit:RoughDefenseModifier();

			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_ROUGH_TERRAIN_DEF_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		end

		

		-- CapitalDefenseModifier
		iModifier = theirUnit:CapitalDefenseModifier();
		if (iModifier > 0) then

			-- Compute distance to capital
			local pCapital = theirPlayer:GetCapitalCity();
			
			if (pCapital ~= nil) then
				local plotDistance = Map.PlotDistance(pCapital:GetX(), pCapital:GetY(), theirUnit:GetX(), theirUnit:GetY());
				iModifier = iModifier + (plotDistance * theirUnit:CapitalDefenseFalloff());
						
				if (iModifier > 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_CAPITAL_DEFENSE_BONUS" );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
			end
		end
		
		if (theirPlot:GetFeatureType() ~= -1) then
		
			-- FeatureDefenseModifier
			iModifier = theirUnit:FeatureDefenseModifier(theirPlot:GetFeatureType());
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				local typeBonus = Locale.ConvertTextKey(GameInfo.Features[theirPlot:GetFeatureType()].Description);
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_DEFENSE_TERRAIN", typeBonus );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
		else
		
			-- TerrainDefenseModifier		
			iModifier = theirUnit:TerrainDefenseModifier(theirPlot:GetTerrainType());
			if (iModifier ~= 0) then
				controlTable = g_TheirCombatDataIM:GetInstance();
				local typeBonus = Locale.ConvertTextKey(GameInfo.Terrains[theirPlot:GetTerrainType()].Description);
				controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_DEFENSE_TERRAIN", typeBonus );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
			end
			
			if (theirPlot:IsHills()) then
				iModifier = theirUnit:TerrainDefenseModifier(GameInfo.Terrains["TERRAIN_HILL"].ID);
				if (iModifier ~= 0) then
					controlTable = g_TheirCombatDataIM:GetInstance();
					local terrainTypeBonus = Locale.ConvertTextKey( GameInfo.Terrains["TERRAIN_HILL"].Description );
					controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_DEFENSE_TERRAIN", terrainTypeBonus  );
					controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
				end
			end
		end

		
		-- 多重攻击加成
			--iModifier = myCity:GetMultiAttackBonusCity(theirUnit);
	---	if (iModifier ~= 0) then
			--controlTable = g_MyCombatDataIM:GetInstance();
			--controlTable.Text:LocalizeAndSetText(  "TXT_KEY_EUPANEL_BONUS_MULTI_ATTACK_BONUS" );
			---controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			---end		

		
		if (myCity:GetGarrisonedUnit() ~= nil) then		
			iModifier = myPlayer:GetGarrisonedCityRangeStrikeModifier();
			if (iModifier ~= 0) then
				controlTable = g_MyCombatDataIM:GetInstance();
				controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_GARRISONED_CITY_RANGE_BONUS" );
				controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
			end
		end
		
		-- Religion Bonus
		iModifier = myCity:GetReligionCityRangeStrikeModifier();
		if (iModifier ~= 0) then
			controlTable = g_MyCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_BONUS_RELIGIOUS_BELIEF" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, true, true) );
		end
		
		-- Sapper unit modifier
		if (theirUnit:IsNearSapper(myCity)) then
			iModifier = GameDefines["SAPPED_CITY_ATTACK_MODIFIER"];
			controlTable = g_TheirCombatDataIM:GetInstance();
			controlTable.Text:LocalizeAndSetText( "TXT_KEY_EUPANEL_CITY_SAPPED" );
			controlTable.Value:SetText( GetFormattedText(strText, iModifier, false, true) );
		end
	end
	
	-- Some UI processing.
	Controls.MyCombatResultsStack:CalculateSize();
    Controls.TheirCombatResultsStack:CalculateSize();
    
    local sizeX = Controls.DetailsGrid:GetSizeX();
    Controls.DetailsGrid:DoAutoSize();
    Controls.DetailsGrid:SetSizeX( sizeX );
    Controls.DetailsSeperator:SetSizeY( Controls.DetailsGrid:GetSizeY() );
    Controls.DetailsGrid:ReprocessAnchoring();
end

--------------------------------------------------------------------------------
-- Update Health Bar combat preview
--------------------------------------------------------------------------------

function DoUpdateHealthBars(iMaxMyHP, iTheirMaxHP, myCurrentDamage, theirCurrentDamage, iMyDamageInflicted, iTheirDamageInflicted)

	local myDamageTaken = iTheirDamageInflicted;
	if (myDamageTaken > iMaxMyHP - myCurrentDamage) then
		myDamageTaken = iMaxMyHP - myCurrentDamage;
	end
	myCurrentDamage = myCurrentDamage + myDamageTaken;
	
	-- show the remaining health bar
	local healthPercent = (iMaxMyHP - myCurrentDamage) / iMaxMyHP;
	local healthTimes100 =  math.floor(100 * healthPercent + 0.5);
	local healthBarSize = { x = 8, y = math.floor(115 * healthPercent) };
	if healthTimes100 <= 30 then
		Controls.MyRedBar:SetSize(healthBarSize);
		Controls.MyGreenBar:SetHide(true);
		Controls.MyYellowBar:SetHide(true);
		Controls.MyRedBar:SetHide(false);
	elseif healthTimes100 <= 50 then
		Controls.MyYellowBar:SetSize(healthBarSize);
		Controls.MyGreenBar:SetHide(true);
		Controls.MyYellowBar:SetHide(false);
		Controls.MyRedBar:SetHide(true);
	else
		Controls.MyGreenBar:SetSize(healthBarSize);
		Controls.MyGreenBar:SetHide(false);
		Controls.MyYellowBar:SetHide(true);
		Controls.MyRedBar:SetHide(true);
	end

	-- show the flashing damage bar for my unit
	if myDamageTaken > 0 then
		local damagePercent = myDamageTaken / iMaxMyHP;
		local damageBarSize = { x = 8, y = math.floor(115 * damagePercent) };
		Controls.MyDeltaBar:SetHide(false);
		if healthBarSize.y > 0 then
			Controls.MyDeltaBar:SetOffsetVal( 0, healthBarSize.y + 4 );
		else
			Controls.MyDeltaBar:SetOffsetVal( 0, 2 );
		end
		Controls.MyDeltaBar:SetSize(damageBarSize);
		Controls.MyDeltaBarFlash:SetSize(damageBarSize);
	else
		Controls.MyDeltaBar:SetHide(true);
	end

	-- Now do their health bar
	
	local theirDamageTaken = iMyDamageInflicted;
	if (theirDamageTaken > iTheirMaxHP - theirCurrentDamage) then
		theirDamageTaken = iTheirMaxHP - theirCurrentDamage;
	end
	theirCurrentDamage = theirCurrentDamage + theirDamageTaken;

	-- show the remaining health bar
	healthPercent = (iTheirMaxHP - theirCurrentDamage) / iTheirMaxHP;
	healthTimes100 =  math.floor(100 * healthPercent + 0.5);
	healthBarSize = { x = 8, y = math.floor(115 * healthPercent) };
	if healthTimes100 <= 30 then
		Controls.TheirRedBar:SetSize(healthBarSize);
		Controls.TheirGreenBar:SetHide(true);
		Controls.TheirYellowBar:SetHide(true);
		Controls.TheirRedBar:SetHide(false);
	elseif healthTimes100 <= 50 then
		Controls.TheirYellowBar:SetSize(healthBarSize);
		Controls.TheirGreenBar:SetHide(true);
		Controls.TheirYellowBar:SetHide(false);
		Controls.TheirRedBar:SetHide(true);
	else
		Controls.TheirGreenBar:SetSize(healthBarSize);
		Controls.TheirGreenBar:SetHide(false);
		Controls.TheirYellowBar:SetHide(true);
		Controls.TheirRedBar:SetHide(true);
	end

	-- show the flashing damage bar for my unit
	if theirDamageTaken > 0 then
		local damagePercent = theirDamageTaken / iTheirMaxHP;
		local damageBarSize = { x = 8, y = math.floor(115 * damagePercent) };
		Controls.TheirDeltaBar:SetHide(false);
		if healthBarSize.y > 0 then
			Controls.TheirDeltaBar:SetOffsetVal( 0, healthBarSize.y + 4 );
		else
			Controls.TheirDeltaBar:SetOffsetVal( 0, 2 );
		end
		Controls.TheirDeltaBar:SetSize(damageBarSize);
		Controls.TheirDeltaBarFlash:SetSize(damageBarSize);
	else
		Controls.TheirDeltaBar:SetHide(true);
	end
	
end


--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
function OnWorldMouseOver( bWorldHasMouseOver )
    g_bWorldMouseOver = bWorldHasMouseOver;
    
	if( g_bShowPanel and g_bWorldMouseOver ) then
		ContextPtr:SetHide( false );
	else
		ContextPtr:SetHide( true );
    end
end
Events.WorldMouseOver.Add( OnWorldMouseOver );



--------------------------------------------------------------------------------
-- Hex has been moused over
--------------------------------------------------------------------------------
function OnMouseOverHex( hexX, hexY )

	g_bShowPanel = false;
	
	Controls.MyCombatResultsStack:SetHide(true);
	Controls.TheirCombatResultsStack:SetHide(true);
	--Events.ClearHexHighlightStyle("ValidFireTargetBorder") --rog

	local pPlot = Map.GetPlot( hexX, hexY );
	
	if (pPlot ~= nil) then
		local pHeadUnit = UI.GetHeadSelectedUnit();
		local pHeadCity = UI.GetHeadSelectedCity();
				
		if (pHeadUnit ~= nil) then

			-- Air sweep: the sweep only aims at a plot, and the DLL then picks the best interceptor
			-- in range, which is usually NOT the unit standing on the hovered plot. Preview the
			-- exchange that would really happen.
			if (UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_AIR_SWEEP and
				pHeadUnit:GetDomainType() == DomainTypes.DOMAIN_AIR) then

				local iTeam = Game.GetActiveTeam()
				local pTeam = Teams[iTeam]

				-- Don't show info for stuff we can't see
				if (pPlot:IsRevealed(iTeam, false) and pPlot:IsVisible(iTeam, false)) then

					local pInterceptor = pHeadUnit:GetBestInterceptor(pPlot, nil, false, false);

					if (pInterceptor ~= nil and not pInterceptor:IsInvisible(iTeam, false) and
						(pTeam:IsAtWar(pInterceptor:GetTeam()) or (UIManager:GetAlt() and pInterceptor:GetOwner() ~= iTeam))) then

						UpdateUnitPortrait(pInterceptor);
						UpdateUnitPromotions(pInterceptor);
						UpdateUnitStats(pInterceptor);
						UpdateCombatOddsUnitVsUnit(pHeadUnit, pInterceptor);

						Controls.MyCombatResultsStack:SetHide(false);
						Controls.TheirCombatResultsStack:SetHide(false);

						g_bShowPanel = true;
					end
				end

			elseif (pHeadUnit:IsCombatUnit() and (pHeadUnit:IsRanged() and pHeadUnit:IsEmbarked()) == false) and ((pHeadUnit:IsRanged() and pHeadUnit:IsRangeAttackOnlyInDomain() and not pPlot:IsWater()) == false) then
				
				local iTeam = Game.GetActiveTeam()
				local pTeam = Teams[iTeam]
				
				-- Don't show info for stuff we can't see
				if (pPlot:IsRevealed(iTeam, false)) then
					
					-- City
					if (pPlot:IsCity()) then
						
						local pCity = pPlot:GetPlotCity();
						
						if (pTeam:IsAtWar(pCity:GetTeam()) or (UIManager:GetAlt() and pCity:GetOwner() ~= iTeam)) then
							UpdateCityStats(pCity);
							UpdateCombatOddsUnitVsCity(pHeadUnit, pCity);
							UpdateUnitPromotions(nil);
							UpdateCityPortrait(pCity);
							
							Controls.MyCombatResultsStack:SetHide(false);
							Controls.TheirCombatResultsStack:SetHide(false);
							g_bShowPanel = true;
						end
						
					-- No City Here
					else
						
						-- Can see this plot right now
						if (pPlot:IsVisible(iTeam, false) and not pHeadUnit:IsCityAttackOnly()) then
							
							local iNumUnits = pPlot:GetNumUnits();
							local iMaxDefenseStrength = 0;
							local pEUnit;
							-- Loop through all Units
							for i = 0, iNumUnits do
								pUnit = pPlot:GetUnit(i);
								if (pUnit ~= nil and not pUnit:IsInvisible(iTeam, false)) then
									
									-- No air units
									--if (pUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR) then
										
										-- Other guy must be same domain, OR we must be ranged OR we must be naval and he is embarked
										if (pHeadUnit:GetDomainType() == pUnit:GetDomainType() or pHeadUnit:IsRanged() or (pHeadUnit:GetDomainType() == DomainTypes.DOMAIN_SEA and pUnit:IsEmbarked())) then
										
											if (pUnit:GetBaseCombatStrength() > 0 or pHeadUnit:IsRanged()) and pUnit:GetMaxDefenseStrength(pPlot,pHeadUnit) > iMaxDefenseStrength then
												iMaxDefenseStrength = pUnit:GetMaxDefenseStrength(pPlot,pHeadUnit);
												pEUnit = pUnit;
											end
										end
									--end
								end
							end
							
							if pEUnit ~= nil then
								UpdateUnitPortrait(pEUnit);
								UpdateUnitPromotions(pEUnit);
								UpdateUnitStats(pEUnit);
								
								if (pTeam:IsAtWar(pEUnit:GetTeam()) or (UIManager:GetAlt() and pEUnit:GetOwner() ~= iTeam)) then
									UpdateCombatOddsUnitVsUnit(pHeadUnit, pEUnit);
									Controls.MyCombatResultsStack:SetHide(false);
									Controls.TheirCombatResultsStack:SetHide(false);
									
									g_bShowPanel = true;
								end
							end
						end
					end
				end
			elseif(pHeadUnit:IsRanged() == true and pHeadUnit:IsEmbarked() == false) then
				
				local iTeam = Game.GetActiveTeam()
				local pTeam = Teams[iTeam]
				
				-- Don't show info for stuff we can't see
				if (pPlot:IsRevealed(iTeam, false)) then
					
					-- City
					if (pPlot:IsCity()) then
						
						local pCity = pPlot:GetPlotCity();
						
						if (pTeam:IsAtWar(pCity:GetTeam()) or (UIManager:GetAlt() and pCity:GetOwner() ~= iTeam)) then
							UpdateCityStats(pCity);
							UpdateCombatOddsUnitVsCity(pHeadUnit, pCity);
							UpdateUnitPromotions(nil);
							UpdateCityPortrait(pCity);
							
							Controls.MyCombatResultsStack:SetHide(false);
							Controls.TheirCombatResultsStack:SetHide(false);
							g_bShowPanel = true;
						end
						
					-- No City Here
					else
						
						-- Can see this plot right now
						if (pPlot:IsVisible(iTeam, false)) then
							
							local iNumUnits = pPlot:GetNumUnits();
							local iMaxDefenseStrength = 0;
							local pEUnit;
							
							-- Loop through all Units
							for i = 0, iNumUnits do
								pUnit = pPlot:GetUnit(i);
								if (pUnit ~= nil and not pUnit:IsInvisible(iTeam, false)) then
									 if (pUnit:GetBaseCombatStrength() > 0 or pHeadUnit:IsRanged()) and pUnit:GetMaxDefenseStrength(pPlot,pHeadUnit) > iMaxDefenseStrength then
										iMaxDefenseStrength = pUnit:GetMaxDefenseStrength(pPlot,pHeadUnit);
										pEUnit = pUnit;
									end
								end
							end
							
							if pEUnit ~= nil then
								UpdateUnitPortrait(pEUnit);
								UpdateUnitPromotions(pEUnit);
								UpdateUnitStats(pEUnit);
								
								if (pTeam:IsAtWar(pEUnit:GetTeam()) or (UIManager:GetAlt() and pEUnit:GetOwner() ~= iTeam)) then
									UpdateCombatOddsUnitVsUnit(pHeadUnit, pEUnit);
									Controls.MyCombatResultsStack:SetHide(false);
									Controls.TheirCombatResultsStack:SetHide(false);
									
									g_bShowPanel = true;
								end
							end
						end
					end
				end
				
			end
		
		elseif(pHeadCity ~= nil and pHeadCity:CanRangeStrikeNow()) then	-- no unit selected, what about a city?
			
			local myTeamID = Game.GetActiveTeam();
			
			-- Don't show info for stuff we can't see
			if (pPlot:IsVisible(myTeamID, false)) then
							
				local numUnitsOnPlot = pPlot:GetNumUnits();
				
				local myTeam = Teams[myTeamID];
				
				-- Loop through all Units
				for i = 0, numUnitsOnPlot - 1 do
					local theirUnit = pPlot:GetUnit(i);
					
					
					if (theirUnit ~= nil and not theirUnit:IsInvisible(myTeamID, false)) then
														
						-- No air units
						if (theirUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR) then
							
							if (myTeam:IsAtWar(theirUnit:GetTeam()) or (UIManager:GetAlt() and theirUnit:GetOwner() ~= myTeamID)) then
								
								-- Enemy Unit info
								UpdateUnitPortrait(theirUnit);
								UpdateUnitPromotions(theirUnit);
								UpdateUnitStats(theirUnit);
							
								UpdateCombatOddsCityVsUnit(pHeadCity, theirUnit);
								
								Controls.MyCombatResultsStack:SetHide(false);
								Controls.TheirCombatResultsStack:SetHide(false);
								
								g_bShowPanel = true;
								
								break;
							end
						end
					end
				end
			end
		end
	end
	
	if( g_bShowPanel and g_bWorldMouseOver ) then
		ContextPtr:SetHide( false );
	else
		ContextPtr:SetHide( true );
	end
end
Events.SerialEventMouseOverHex.Add( OnMouseOverHex );


--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
function ShowHideHandler( bIsHide, bIsInit )
    if( not bIsInit ) then
        LuaEvents.EnemyPanelHide( bIsHide );
    end
end
ContextPtr:SetShowHideHandler( ShowHideHandler );
