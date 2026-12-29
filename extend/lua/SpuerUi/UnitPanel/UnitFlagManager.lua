
print("This is the 'UI - Super Unit Manager' replacment for UnitFlagManager.lua")
-------------------------------------------------
-- UnitFlagManager  
-------------------------------------------------
include("IconSupport");
include("SupportFunctions");
include("InstanceManager");
local g_MilitaryManager = InstanceManager:new("NewUnitFlag", "Anchor", Controls.MilitaryFlags);
local g_ReconUniManager = InstanceManager:new("NewUnitFlag", "Anchor", Controls.ReconUniFlags); -- SP Recon Units
local g_CivilianManager = InstanceManager:new("NewUnitFlag", "Anchor", Controls.CivilianFlags);
local g_AirCraftManager = InstanceManager:new("NewUnitFlag", "Anchor", Controls.AirCraftFlags);

local g_MasterList = {};
local g_LastPlayerID;
local g_LastUnitID;
local g_ListPlot;
local g_PrintDebug = false;
local g_GarrisonedUnitFlagsInStrategicView = true;
local g_DeleteALLStrategicUnitFlag = GameInfo.SPNewEffectControler.SP_DELETE_ALL_STRATEGIC_UNIT_FLAG.Enabled

local g_UnitList = {};
ContextPtr:BuildInstanceForControl("UnitList", g_UnitList, Controls.CityContainer);
local g_HasMove               = false;

local BlackFog                = 0; -- invisible
local GreyFog                 = 1; -- once seen
local WhiteFog                = 2; -- eyes on
local g_DimAlpha              = 0.45;
local g_DimAirAlpha           = 0.6;

local GarrisonOffset          = Vector2( -43, -39);
local GarrisonOtherOffset     = Vector2( -55, -34);
-- local CityNonGarrisonOffset = Vector2( 45, -45 );
-- local CityCivilianOffset = Vector2( 45, -65 );
-- local CityTradeOffset = Vector2( 80, -45 );

local g_CityFlags             = {};
local g_SelectedContainer     = ContextPtr:LookUpControl("../SelectedUnitContainer");
local g_SelectedFlag          = nil;
local CityWorldPositionOffset = { x = 0, y = 0, z = 35 };



--==========================================================
-- rog
--==========================================================

local UnitFlagToolTipCall = LuaEvents.UnitFlagToolTip.Call
local function UnitFlagToolTip( button )
	button:SetToolTipCallback( UnitFlagToolTipCall )
	button:SetToolTipType( "EUI_UnitTooltip" )
end



local g_UnitFlagClass         =
{
    ------------------------------------------------------------------
    -- default values
    ------------------------------------------------------------------
    m_Instance              = {},
    m_FlagType              = 0,
    m_UnitType              = 0,
    m_IsSelected            = false,
    m_IsCurrentlyVisible    = true,
    m_IsInvisible           = false,
    m_IsGarrisoned          = false,
    m_IsDimmed              = false,
    m_IsForceHide           = false,
    m_OverrideDimedFlag     = false,
    m_HasCivilianSelectFlag = false,
    m_Health                = 1,
    m_Player                = nil,
    m_PlayerID              = -1,
    m_CivID                 = -1,
    m_UnitID                = -1,
    m_IsAirCraft            = false,
    m_IsTrade               = false,
    m_IsCivilian            = false,
    m_CarrierFlag           = nil,
    m_CargoCount            = 0,
    m_StackOrders           = { 0, 0, 0, 0 }, -- Unit Stack Orders { UnitCount, SameUnitCount, UnitOrder, HasCombat } - by CaptainCWB
    m_GroupControls         = nil, -- Unit Group Controls                                                  - by CaptainCWB
    m_SPUnitType            = -1, -- 0 - Militia, 1 - Citadel -- SP Unit                                  - by CaptainCWB
    m_Escort                = nil, -- m_Plot = nil; - for Compatibility                                    - by CaptainCWB
    ------------------------------------------------------------------
    -- constructor
    ------------------------------------------------------------------
    new = function(self, playerID, unitID, fogState, invisible)
        local o = {};
        setmetatable(o, self);
        self.__index = self;
        o.m_Instance = {};

        if (playerID ~= -1)
        then
            local pUnit = Players[playerID]:GetUnitByID(unitID);

            if (pUnit:IsCombatUnit() and not pUnit:IsEmbarked()) then
                -- SP Recon Units- Begin
                if (pUnit:GetUnitCombatType() == GameInfoTypes.UNITCOMBAT_RECON) then
                    o.m_InstanceManager = g_ReconUniManager;
                else
                    o.m_InstanceManager = g_MilitaryManager;
                end
                -- SP6 ReconUnit - End
            else
                if (pUnit:GetDomainType() == DomainTypes.DOMAIN_AIR) then
                    o.m_InstanceManager = g_AirCraftManager;
                    o.m_IsAirCraft = true;
                else
                    o.m_InstanceManager = g_CivilianManager;
                end
            end

            o.m_Instance = o.m_InstanceManager:GetInstance();
            o:Initialize(playerID, unitID, fogState, invisible);

            ---------------------------------------------------------
            if ((pUnit:GetDomainType() ~= DomainTypes.DOMAIN_AIR and not pUnit:IsTrade() and playerID == Game.GetActivePlayer())
                or (pUnit:CargoSpace() > 0 and playerID ~= Game.GetActivePlayer())) and pUnit:GetPlot() ~= nil
            then
                o.m_GroupControls = {};
                ContextPtr:BuildInstanceForControl("GroupButtons", o.m_GroupControls, o.m_Instance.UnitGroupAnchor);
                o.m_GroupControls.AirButton:SetVoid1(pUnit:GetPlot():GetX());
                o.m_GroupControls.AirButton:SetVoid2(pUnit:GetPlot():GetY());
                o.m_GroupControls.AirButton:RegisterCallback(Mouse.eLClick, OnCargoClicked);
            end

            ---------------------------------------------------------
            -- build the table for this player and store the flag
            local playerTable = g_MasterList[playerID];
            if playerTable == nil
            then
                playerTable = {};
                g_MasterList[playerID] = playerTable
            end
            g_MasterList[playerID][unitID] = o;

            -- Threatening? (Disabled)
            --if (pUnit:IsThreateningAnyMinorCiv()) then
            --OnMarkThreateningEvent( playerID, unitID, true )
            --else
            --o:SetFlash( false );
            --end

            local pAirCraftState = CheckPlot(o.m_Escort);
            if o.m_IsAirCraft and o.m_Escort and o.m_Escort:IsCity() then
                UpdateCityCargo(o.m_Escort, pAirCraftState);
            end
        end
        return o;
    end,
    ------------------------------------------------------------------
    -- constructor
    ------------------------------------------------------------------
    Initialize = function(o, playerID, unitID, fogState, invisible)
        o.m_Player = Players[playerID];
        o.m_PlayerID = playerID;
        o.m_UnitID = unitID;

        if (g_PrintDebug) then print(string.format("Creating UnitFlag for: Player[%i] Unit[%i]", playerID, unitID)); end

        local pUnit = Players[playerID]:GetUnitByID(unitID);
        if (pUnit == nil)
        then
            print(string.format("Unit not found for UnitFlag: Player[%i] Unit[%i]", playerID, unitID));
            return nil;
        end

        o.m_Escort = pUnit:GetPlot();
        o.m_IsTrade = pUnit:IsTrade();
        if pUnit:GetUnitCombatType() == GameInfoTypes.UNITCOMBAT_RECON then
            o.m_SPUnitType = 0;
        elseif pUnit:GetBaseCombatStrength() > 0 and not pUnit:IsCargo() and pUnit:IsImmobile() then
            o.m_SPUnitType = 1;
        else
            o.m_SPUnitType = -1;
        end
        o.m_IsCivilian = not pUnit:IsCombatUnit() or pUnit:IsEmbarked();
        o.m_IsInvisible = invisible;

        -- Technically, we should get a UnitGarrisoned event after the creation event if
        -- the unit is garrisoned.  So IsGarrisoned should always be false at creation.
        -- In the interest of preserving behavior I'm allowing m_IsGarrisoned to be set
        -- using IsGarrisoned() on creation.  However, in the strategic view this causes
        -- a visibility error in some odd cases so there it always starts as false.
        if (InStrategicView())
        then
            o.m_IsGarrisoned = false;
        else
            o.m_IsGarrisoned = pUnit:IsGarrisoned();
        end

        ---------------------------------------------------------
        -- Hook up the button
        local active_team = Game.GetActiveTeam();
        local team = o.m_Player:GetTeam();

        o.m_Instance.NormalButton:SetVoid1(playerID);
        o.m_Instance.NormalButton:SetVoid2(unitID);
        o.m_Instance.HealthBarButton:SetVoid1(playerID);
        o.m_Instance.HealthBarButton:SetVoid2(unitID);
        if (o.m_Player:IsHuman()) then
            o.m_Instance.NormalButton:RegisterCallback(Mouse.eLClick, UnitFlagClicked);
            o.m_Instance.NormalButton:RegisterCallback(Mouse.eMouseEnter, UnitFlagEnter);
            o.m_Instance.NormalButton:RegisterCallback(Mouse.eMouseExit, UnitFlagExit);

            o.m_Instance.HealthBarButton:RegisterCallback(Mouse.eLClick, UnitFlagClicked);
            o.m_Instance.HealthBarButton:RegisterCallback(Mouse.eMouseEnter, UnitFlagEnter);
            o.m_Instance.HealthBarButton:RegisterCallback(Mouse.eMouseExit, UnitFlagExit);
        end

        if (active_team == team) then
            o.m_Instance.NormalButton:SetDisabled(false);
            o.m_Instance.NormalButton:SetConsumeMouseOver(true);

            o.m_Instance.HealthBarButton:SetDisabled(false);
            o.m_Instance.HealthBarButton:SetConsumeMouseOver(true);
        else
            o.m_Instance.NormalButton:SetDisabled(true);
            o.m_Instance.NormalButton:SetConsumeMouseOver(false);
            o.m_Instance.NormalButton:RegisterCallback(Mouse.eMouseEnter, function()
                local pMouseOverUnit = Players[playerID]:GetUnitByID(unitID);
                if (pMouseOverUnit ~= nil) then
                    Game.MouseoverUnit(pMouseOverUnit, true);
                end
            end);
            o.m_Instance.NormalButton:RegisterCallback(Mouse.eMouseExit, function()
                local pMouseOverUnit = Players[playerID]:GetUnitByID(unitID);
                if (pMouseOverUnit ~= nil) then
                    Game.MouseoverUnit(pMouseOverUnit, false);
                end
            end);
            o.m_Instance.HealthBarButton:SetDisabled(true);
            o.m_Instance.HealthBarButton:SetConsumeMouseOver(false);
        end


        ---------------------------------------------------------
        -- update all the info
        o:UpdateName();
        o:SetUnitColor();
        o:SetUnitType();
        o:UpdateFlagType();
        o:UpdateHealth();
        o:UpdateSelected();
        o:SetFogState(fogState);
        o:UpdateFlagOffset();
        o:UpdateVisibility();


        ---------------------------------------------------------
        -- Set the world position
        local worldPosX, worldPosY, worldPosZ = GridToWorld(pUnit:GetX(), pUnit:GetY());
        worldPosZ = worldPosZ + 35;

        o:UnitMove(worldPosX, worldPosY, worldPosZ);
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    destroy = function(self)
        if (self.m_InstanceManager ~= nil)
        then
            self.m_Instance.UnitGroupAnchor:DestroyAllChildren();
            if (self.m_GroupControls ~= nil) then
                self.m_GroupControls = nil;
            end

            self:UpdateSelected(false);

            -- tell the same plot units we're dead
            if (self.m_StackOrders[1] > 1 or self.m_IsAirCraft) and self.m_Escort ~= nil then
                local pAirCraftState = CheckPlot(self.m_Escort);
                if (self.m_IsAirCraft and self.m_Escort:IsCity()) then
                    UpdateCityCargo(self.m_Escort, pAirCraftState);
                end
                g_ListPlot = nil;
            end

            self.m_Escort = nil;
            self.m_InstanceManager:ReleaseInstance(self.m_Instance);
            g_MasterList[self.m_PlayerID][self.m_UnitID] = nil;
        end
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    SetUnitColor = function(self)
        local iconColor, flagColor = self.m_Player:GetPlayerColors();

        if (self.m_Player:IsMinorCiv())
        then
            flagColor, iconColor = iconColor, flagColor;
        end

        self.m_Instance.FlagBase:SetColor(flagColor);
        self.m_Instance.UnitIcon:SetColor(iconColor);
        self.m_Instance.FlagBaseOutline:SetColor(iconColor);
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    SetUnitType = function(self)
        local unit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if unit == nil then
            return;
        end

        local thisUnitInfo = GameInfo.Units[unit:GetUnitType()];

        local textureOffset, textureSheet = IconLookup(thisUnitInfo.UnitFlagIconOffset, 32, thisUnitInfo.UnitFlagAtlas);
        self.m_Instance.UnitIcon:SetTexture(textureSheet);
        self.m_Instance.UnitIconShadow:SetTexture(textureSheet);
        self.m_Instance.UnitIcon:SetTextureOffset(textureOffset);
        self.m_Instance.UnitIconShadow:SetTextureOffset(textureOffset);
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    SetFogState = function(self, fogState)
        if (fogState ~= WhiteFog) then
            self:SetHide(true);
        else
            self:SetHide(false);
        end
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    SetHide = function(self, bHide)
        self.m_IsCurrentlyVisible = not bHide;
        self:UpdateVisibility();
    end,
    ------------------------------------------------------------
    ------------------------------------------------------------
    UpdateVisibility = function(self)
        local bVisible = self.m_IsCurrentlyVisible and not self.m_IsInvisible and not self.m_IsForceHide;
        local bIsCargo = false;
        local pOwner = Players[self.m_PlayerID];
        if (pOwner ~= nil) then
            local pFlagUnit = pOwner:GetUnitByID(self.m_UnitID);
            if (pFlagUnit ~= nil and pFlagUnit:IsCargo()) then
                bIsCargo = true;
                -- Unselected cargo flags stay hidden; when selected the cargo flag is shown under its transport flag.
                if (not self.m_IsSelected) then
                    bVisible = false;
                end
            end
        end
        self.m_Instance.Anchor:SetHide(not bVisible);
        if InStrategicView() and not g_DeleteALLStrategicUnitFlag then
            local bShowInStrategicView = bVisible and g_GarrisonedUnitFlagsInStrategicView and self.m_IsGarrisoned;
            self.m_Instance.FlagShadow:SetHide(not bShowInStrategicView);
        else
            self.m_Instance.FlagShadow:SetHide(not bVisible);
            -- Set the same plot units too.
            -- Do not change this in relation to the 'invisible' flag, that is a state of only that unit.  i.e. A sub does not hide the same plot units
            if (self.m_StackOrders[1] > 1 and not self.m_IsAirCraft and not bIsCargo) then
                local bPlotVisible = self.m_IsCurrentlyVisible and not self.m_IsForceHide;
                self.m_Instance.Anchor:SetHide(not bPlotVisible);
            end
        end
    end,
    ------------------------------------------------------------
    ------------------------------------------------------------
    GarrisonComplete = function(self, bGarrisoned)
        self.m_IsGarrisoned = bGarrisoned;
        self:UpdateVisibility();
        self:UpdateFlagOffset();
        self:UpdateFlagType();
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateHealth = function(self)
        local pUnit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if pUnit == nil then
            return;
        end

        local healthPercent = math.max(math.min(pUnit:GetCurrHitPoints() / pUnit:GetMaxHitPoints(), 1), 0);
        if (g_PrintDebug) then print("Setting health: " .. tostring(healthPercent) .. " " .. tostring(self.m_PlayerID) .. " " .. tostring(self.m_UnitID)); end

        -- going to damaged state
        if (healthPercent < 1)
        then
            -- show the bar and the button anim
            self.m_Instance.HealthBarBG:SetHide(false);
            self.m_Instance.HealthBar:SetHide(false);
            self.m_Instance.HealthBarButton:SetHide(false);

            -- hide the normal button
            self.m_Instance.NormalButton:SetHide(true);

            -- handle the selection indicator
            if (self.m_IsSelected)
            then
                self.m_Instance.NormalSelect:SetHide(true);
                self.m_Instance.HealthBarSelect:SetHide(false);
            end

            if (healthPercent > 0.66)
            then
                self.m_Instance.HealthBar:SetFGColor(Vector4(0, 1, 0, 1));
            elseif (healthPercent > 0.33)
            then
                self.m_Instance.HealthBar:SetFGColor(Vector4(1, 1, 0, 1));
            else
                self.m_Instance.HealthBar:SetFGColor(Vector4(1, 0, 0, 1));
            end

            --------------------------------------------------------------------
            -- going to full health
        else
            self.m_Instance.HealthBar:SetFGColor(Vector4(0, 1, 0, 1));

            -- hide the bar and the button anim
            self.m_Instance.HealthBarBG:SetHide(true);
            self.m_Instance.HealthBar:SetHide(true);
            self.m_Instance.HealthBarButton:SetHide(true);

            -- show the normal button
            self.m_Instance.NormalButton:SetHide(false);

            -- handle the selection indicator
            if (self.m_IsSelected)
            then
                self.m_Instance.NormalSelect:SetHide(false);
                self.m_Instance.HealthBarSelect:SetHide(true);
            end
        end

        self.m_Instance.HealthBar:SetPercent(healthPercent);
        self.m_Health = healthPercent;
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateSelected = function(self, isSelected)
        self.m_IsSelected = isSelected; --self.m_Unit:IsSelected();
        if (g_PrintDebug) then print("Setting selected: " .. tostring(self.m_IsSelected) .. " " .. tostring(self.m_PlayerID) .. " " .. tostring(self.m_UnitID)); end

        if (self.m_Health >= 1)
        then
            self.m_Instance.NormalSelect:SetHide(not self.m_IsSelected);
            self.m_Instance.HealthBarSelect:SetHide(true);
        else
            self.m_Instance.HealthBarSelect:SetHide(not self.m_IsSelected);
            self.m_Instance.NormalSelect:SetHide(true);
        end

        local pUnit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if (self.m_IsSelected) then
            self.m_Instance.Anchor:ChangeParent(g_SelectedContainer);
            g_SelectedFlag = self;

            if not g_UnitList.LisAnchor:IsHidden() then
                if self.m_Escort ~= g_ListPlot then
                    g_UnitList.LisAnchor:ChangeParent(Controls.CityContainer);
                    g_UnitList.LisAnchor:ChangeParent(g_SelectedContainer);
                    g_UnitList.LisAnchor:SetHide(true);
                else
                    UpdateCargoList();
                end
            end
        else
            if (self.m_IsAirCraft) then
                self.m_Instance.Anchor:ChangeParent(Controls.AirCraftFlags);
            elseif (self.m_IsCivilian) then
                self.m_Instance.Anchor:ChangeParent(Controls.CivilianFlags);
            elseif (self.m_IsGarrisoned) then
                self.m_Instance.Anchor:ChangeParent(Controls.GarrisonFlags);
                -- SP Recon Units
            elseif (self.m_SPUnitType == 0) then
                self.m_Instance.Anchor:ChangeParent(Controls.ReconUniFlags);
            else
                self.m_Instance.Anchor:ChangeParent(Controls.MilitaryFlags);
            end
        end

        self:OverrideDimmedFlag(self.m_IsSelected);
        self:UpdateVisibility();
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateUnitType = function(self)
        local pUnit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if pUnit == nil then
            return;
        end
        if pUnit:GetUnitCombatType() == GameInfoTypes.UNITCOMBAT_RECON then
            self.m_SPUnitType = 0;
        elseif pUnit:GetBaseCombatStrength() > 0 and not pUnit:IsCargo() and pUnit:IsImmobile() then
            self.m_SPUnitType = 1;
        else
            self.m_SPUnitType = -1;
        end
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateFlagType = function(self)
        local textureName;
        local maskName;

        local pUnit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if pUnit == nil then
            return;
        end

        if self.m_IsGarrisoned and not pUnit:IsGarrisoned() then
            self.m_IsGarrisoned = false;
        end

        if (pUnit:IsEmbarked()) then
            textureName = "UnitFlagEmbark.dds";
            maskName = "UnitFlagEmbarkMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal( -1, -2);
        elseif (pUnit:IsGarrisoned() and pUnit:GetTeam() ~= Game.GetActiveTeam()) or (self.m_SPUnitType == 1) then
            textureName = "UnitFlagGarrison.dds";
            maskName = "UnitFlagGarrisonMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal( -1, 1);
            -- SP Ranged Units
        elseif (pUnit:IsSetUpForRangedAttack()) then
            textureName = "UnitFlagRanged.dds";
            maskName = "UnitFlagRangedMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal(0, 0);
        elseif (pUnit:GetFortifyTurns() > 0 and not pUnit:IsGarrisoned()) then
            --[[
            if( pUnit:isRanged() )
            then
                -- need art for this
                textureName = "UnitFlagRanged.dds";
                maskName = "UnitFlagRangedMask.dds";
                self.m_Instance.UnitIconShadow:SetOffsetVal( 0, 0 );
            else
            --]]
            textureName = "UnitFlagFortify.dds";
            maskName = "UnitFlagFortifyMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal( -1, 0);
            --end
        elseif (self.m_IsTrade) then
            textureName = "UnitFlagTrade.dds";
            maskName = "UnitFlagTradeMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal( -1, 0);
            -- SP Recon Units
        elseif (self.m_SPUnitType == 0) then
            textureName = "UnitFlagRecon.dds";
            maskName = "UnitFlagReconMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal( -1, 0);
        elseif (not self.m_IsCivilian) then
            textureName = "UnitFlagBase.dds";
            maskName = "UnitFlagMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal( -1, 0);
        else
            textureName = "UnitFlagCiv.dds";
            maskName = "UnitFlagCivMask.dds";
            self.m_Instance.UnitIconShadow:SetOffsetVal( -1, -3);
        end

        self.m_Instance.UnitIconShadow:ReprocessAnchoring();


        self.m_Instance.FlagShadow:SetTexture(textureName);
        self.m_Instance.FlagBase:SetTexture(textureName);
        self.m_Instance.FlagBaseOutline:SetTexture(textureName);
        self.m_Instance.NormalSelect:SetTexture(textureName);
        self.m_Instance.HealthBarSelect:SetTexture(textureName);
        self.m_Instance.LightEffect:SetTexture(textureName);
        self.m_Instance.HealthBarBG:SetTexture(textureName);
        self.m_Instance.NormalAlphaAnim:SetTexture(textureName);
        self.m_Instance.HealthBarAlphaAnim:SetTexture(textureName);

        self.m_Instance.NormalScrollAnim:SetMask(maskName);
        self.m_Instance.HealthBarScrollAnim:SetMask(maskName);
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateName = function(self)
        local pUnit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if pUnit == nil then
            return;
        end    

		self.m_Instance.NormalButton:SetToolTipCallback(UnitFlagToolTip);   ----简化
        self.m_Instance.HealthBarButton:SetToolTipCallback(UnitFlagToolTip);  ----简化
    end,
    ------------------------------------------------------------------
    -- used by CheckPolt to maintain the same Plot Units -(CaptainCWB)
    ------------------------------------------------------------------
    SetPlot = function(self, UnitCount, SameUnitCount, UnitOrder, HasCombat)
        self.m_StackOrders = { UnitCount, SameUnitCount, UnitOrder, HasCombat };
        self:UpdateVisibility();
        self:UpdateFlagOffset();
        if (self.m_CarrierFlag ~= nil) then
            self:UpdateCargo(self.m_CargoCount);
        end
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateCargo = function(self, CargoCount)
        local pUnit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if (pUnit == nil or pUnit:CargoSpace() <= 0 or self.m_GroupControls == nil or pUnit:GetPlot() == nil) then
            return;
        end

        local pPlot = pUnit:GetPlot();
        if (pPlot:IsCity() or CargoCount == 0 or self.m_CarrierFlag ~= self) then
            self.m_GroupControls.AirButton:SetHide(true);
        else
            self.m_GroupControls.AirButton:SetHide(false);

            self.m_GroupControls.Count:LocalizeAndSetText(CargoCount);
            self.m_GroupControls.Count:SetColorByName("Beige_Black_Alpha");
            if (pUnit:DomainCargo() == DomainTypes.DOMAIN_LAND) then
                self.m_GroupControls.AirButton:LocalizeAndSetToolTip("TXT_KEY_SP_LAND_CARGO_COUNT", CargoCount);
            else
                self.m_GroupControls.AirButton:LocalizeAndSetToolTip("TXT_KEY_STATIONED_AIRCRAFT", CargoCount);
            end
        end
    end,
    -----------------------------------------------------------------
    ------------------------------------------------------------------
    SetFlash = function(self, bFlashOn)
        self.m_Instance.UnitIconAnim:SetToBeginning();

        if (bFlashOn) then
            self.m_Instance.UnitIconAnim:Play();
        end
    end,
    -----------------------------------------------------------------
    ------------------------------------------------------------------
    SetDim = function(self, bDim)
        self.m_IsDimmed = bDim;
        self:UpdateDimmedState();
    end,
    -----------------------------------------------------------------
    ------------------------------------------------------------------
    OverrideDimmedFlag = function(self, bOverride)
        self.m_OverrideDimmedFlag = bOverride;
        self:UpdateDimmedState();
    end,
    -----------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateDimmedState = function(self)
        if (self.m_IsDimmed and not self.m_OverrideDimmedFlag) then
            self.m_Instance.FlagShadow:SetAlpha(g_DimAlpha);
            self.m_Instance.HealthBar:SetAlpha(1.0 / g_DimAlpha); -- Health bar doesn't get dimmed (Hacky I know)
        else
            self.m_Instance.FlagShadow:SetAlpha(1.0);
            self.m_Instance.HealthBar:SetAlpha(1.0);
        end
    end,
    -----------------------------------------------------------------
    ------------------------------------------------------------------
    UnitMove = function(self, posX, posY, posZ)
        ------------------------
        if (g_PrintDebug) then print("Setting flag position"); end
        self.m_Instance.Anchor:SetWorldPositionVal(posX, posY, posZ);

        if (self.m_HasCivilianSelectFlag)
        then
            if (g_PrintDebug) then print("Updating select flag pos"); end
        end
        if g_HasMove then
            g_HasMove = false;
            if self.m_GroupControls ~= nil and self.m_IsSelected then
                self:UpdateSelected(true);
            end
        end
    end,
    ------------------------------------------------------------------
    ------------------------------------------------------------------
    UpdateFlagOffset = function(self)
        local pUnit = Players[self.m_PlayerID]:GetUnitByID(self.m_UnitID);
        if pUnit == nil then
            return;
        end

        local plot = pUnit:GetPlot();
        if plot == nil then
            return;
        end

        local offset = Vector2(0, 0);

        if pUnit:IsGarrisoned() then
            if (Game.GetActiveTeam() == Players[self.m_PlayerID]:GetTeam()) then
                offset = GarrisonOffset;
            else
                offset = GarrisonOtherOffset;
            end

            if not self.m_IsGarrisoned then
                self.m_IsGarrisoned = true;
                if InStrategicView() then
                    self:UpdateVisibility();
                end
            end

            -- When garrisoned, we want to line up the icon with the city banner.  Some units sit at different heights, so repostion the icon world position to match the city banner
            local worldPos = Vector4(GridToWorld(pUnit:GetX(), pUnit:GetY()));
            self.m_Instance.Anchor:SetWorldPosition(VecAdd(worldPos, CityWorldPositionOffset));

            -- MOD by CaptainCWB - Begin <<<<<
            -- Flags positions for multi unit stacking.
        else
            local maxWidth = 105; -- reduce this to prevent overlapping icons when zooming out
            local iconSize = 35; -- ideal icon offset
            local airCargoOffset = 45;
            local civilianOffset = -25;
            local numSimilarUnit = math.max(self.m_StackOrders[2] - 1, 0);
            local ordSimilarUnit = math.max(self.m_StackOrders[3] - 1, 0);
            local cityOffset = 45;
            local cityTradehoriOffset = 80;
            local citycivilianvertOffset = -65;
            local horiOffset = 0;
            local vertOffset = 0;
            local width = 0;
            local MultiUnitOffset = Vector2(0, 0);

            if (numSimilarUnit > 0) then
                width = math.min(iconSize * numSimilarUnit, maxWidth);
                horiOffset = math.floor( -(width / 2) + ((width / numSimilarUnit) * ordSimilarUnit));
            end
            if (plot:IsCity()) then
                if (self.m_IsTrade) then
                    horiOffset = horiOffset + cityTradehoriOffset;
                    vertOffset = cityOffset;
                elseif (self.m_IsCivilian and self.m_StackOrders[4] == 2) then
                    horiOffset = horiOffset + cityOffset + math.floor(width / 2);
                    vertOffset = citycivilianvertOffset;
                else
                    horiOffset = horiOffset + cityOffset + math.floor(width / 2);
                    vertOffset = -cityOffset;
                end
            else
                if (self.m_IsAirCraft) then
                    vertOffset = airCargoOffset;
                elseif (pUnit:IsCargo()) then
                    -- Selected cargo flag is drawn under its transport's flag (same as air cargo).
                    horiOffset = 0;
                    vertOffset = airCargoOffset;
                elseif (self.m_IsTrade and self.m_StackOrders[4] ~= 0) then
                    vertOffset = iconSize;
                elseif (self.m_IsCivilian and self.m_StackOrders[4] ~= 0) then
                    vertOffset = civilianOffset;
                end
            end

            -- Stack Buttons Offset
            if not InStrategicView() then
                self.m_Instance.UnitGroupAnchor:SetOffsetX(36 + math.floor(width / 2));
            else
                self.m_Instance.UnitGroupAnchor:SetOffsetX(36);
            end

            MultiUnitOffset = Vector2(horiOffset, vertOffset);
            offset = VecAdd(offset, MultiUnitOffset);
        end
        -- MOD by CaptainCWB - End   >>>>>

        -- set the ui offset
        self.m_Instance.FlagShadow:SetOffset(offset);
    end,
}

--g_CivilianSelectFlag = g_UnitFlagClass:new( -1 );
--ContextPtr:BuildInstance( "NewUnitFlag", g_CivilianSelectFlag.m_Instance );
--g_CivilianSelectFlag.m_Instance.Anchor:SetHide( true );
-------------------------------------------------
function OnCargoClicked(gridPosX, gridPosY)
    if (Map.GetPlot(gridPosX, gridPosY) == g_ListPlot) then
        g_UnitList.LisAnchor:SetHide(not g_UnitList.LisAnchor:IsHidden());
    else
        g_ListPlot = Map.GetPlot(gridPosX, gridPosY);

        UpdateCargoList();
        g_UnitList.LisAnchor:SetHide(false);
    end
end

function UpdateCargoList()
    local pPlot = g_ListPlot;
    if pPlot == nil then
        g_UnitList.LisAnchor:SetHide(true);
        return;
    end
    g_UnitList.LisAnchor:ChangeParent(Controls.CityContainer);
    g_UnitList.ListStack:DestroyAllChildren();
    local worldPos = Vector4(GridToWorld(pPlot:GetX(), pPlot:GetY()));
    g_UnitList.LisAnchor:SetWorldPosition(VecAdd(worldPos, CityWorldPositionOffset));

    local controlTable;
    local unitCount = 0;
    local carrCount = 0;
    local selecPlot = nil;
    if UI.GetHeadSelectedUnit() ~= nil then
        selecPlot = UI.GetHeadSelectedUnit():GetPlot();
    end

    if (pPlot:IsCity()) then
        -- count the air units
        for i = 0, pPlot:GetNumUnits() - 1 do
            local pAirUnit = pPlot:GetUnit(i);

            if pAirUnit:GetDomainType() == DomainTypes.DOMAIN_AIR and not pAirUnit:IsInvisible(Game.GetActiveTeam()) then
                unitCount = unitCount + 1;
                controlTable = {};
                ContextPtr:BuildInstanceForControl("UnitInstance", controlTable, g_UnitList.ListStack);

                TruncateString(controlTable.CargoName, 130, pAirUnit:GetName());
                controlTable.Button:SetVoid1(pAirUnit:GetOwner());
                controlTable.Button:SetVoid2(pAirUnit:GetID());
                controlTable.Button:RegisterCallback(Mouse.eLClick, UnitFlagClicked);
                controlTable.Button:SetToolTipType("EUI_UnitTooltip");
                controlTable.Button:SetToolTipCallback(UnitFlagToolTipCall);

                if unitCount == 1 and pPlot ~= selecPlot and pAirUnit:GetOwner() == Game.GetActivePlayer() then
                    controlTable.SelectHighlight:SetHide(false);
                    Events.SerialEventUnitFlagSelected(pAirUnit:GetOwner(), pAirUnit:GetID());
                end

                if (pAirUnit == UI.GetHeadSelectedUnit()) then
                    controlTable.SelectHighlight:SetHide(false);
                end
                if (pAirUnit:GetOwner() ~= Game.GetActivePlayer()) then
                    controlTable.Button:SetAlpha(0.6);
                else
                    if (not pAirUnit:CanMove()) then
                        controlTable.Button:SetAlpha(0.6);
                    elseif (pAirUnit:HasMoved()) then
                        controlTable.Button:SetAlpha(0.8);
                    else
                        controlTable.Button:SetAlpha(1.0);
                    end
                end
            end
        end

        if g_CityFlags[pPlot:GetX() .. " " .. pPlot:GetY()] ~= nil then
            g_CityFlags[pPlot:GetX() .. " " .. pPlot:GetY()].Count:SetColorByName("Beige_Black_Alpha");
        end
    else
        local pFirstCarriFlag = nil;
        for i = 0, pPlot:GetNumUnits() - 1, 1 do
            local pCarrierUnit = pPlot:GetUnit(i);
            if (pCarrierUnit:HasCargo() and not pCarrierUnit:IsInvisible(Game.GetActiveTeam())) then
                unitCount = unitCount + 1;
                carrCount = carrCount + 1;

                -----------------------------------------------
                -- button for the carriers having cargo
                controlTable = {};
                ContextPtr:BuildInstanceForControl("UnitInstance", controlTable, g_UnitList.ListStack);

                controlTable.Button:SetVoid1(pCarrierUnit:GetOwner());
                controlTable.Button:SetVoid2(pCarrierUnit:GetID());
                controlTable.Button:RegisterCallback(Mouse.eLClick, UnitFlagClicked);
                controlTable.Button:SetToolTipType("EUI_UnitTooltip");
                controlTable.Button:SetToolTipCallback(UnitFlagToolTipCall);

                if carrCount == 1 and pPlot ~= selecPlot and pCarrierUnit:GetOwner() == Game.GetActivePlayer() then
                    controlTable.SelectHighlight:SetHide(false);
                    Events.SerialEventUnitFlagSelected(pCarrierUnit:GetOwner(), pCarrierUnit:GetID());
                end

                if (pCarrierUnit == UI.GetHeadSelectedUnit()) then
                    controlTable.SelectHighlight:SetHide(false);
                end
                if (pCarrierUnit:GetOwner() ~= Game.GetActivePlayer()) then
                    TruncateString(controlTable.CarriName, 155, Locale.ConvertTextKey("[ICON_BULLET]" .. pCarrierUnit:GetName()));
                    controlTable.Button:SetAlpha(0.6);
                else
                    TruncateString(controlTable.CarriName, 140, Locale.ConvertTextKey("[ICON_BULLET]" .. pCarrierUnit:GetName()));
                    if (not pCarrierUnit:CanMove()) then
                        controlTable.Button:SetAlpha(0.6);
                    elseif (pCarrierUnit:HasMoved()) then
                        controlTable.Button:SetAlpha(0.8);
                    else
                        controlTable.Button:SetAlpha(1.0);
                    end
                end

                local cargoCoTable;

                for j = 0, pPlot:GetNumUnits() - 1 do
                    local pCargoUnit = pPlot:GetUnit(j);

                    if (pCargoUnit:IsCargo() and pCargoUnit:GetTransportUnit():GetID() == pCarrierUnit:GetID()
                        and not pCargoUnit:IsInvisible(Game.GetActiveTeam()))
                    then
                        unitCount = unitCount + 1;

                        -- we're carrying
                        cargoCoTable = {};
                        ContextPtr:BuildInstanceForControl("UnitInstance", cargoCoTable, g_UnitList.ListStack);

                        TruncateString(cargoCoTable.CargoName, 130, pCargoUnit:GetName());
                        cargoCoTable.Button:SetVoid1(pCargoUnit:GetOwner());
                        cargoCoTable.Button:SetVoid2(pCargoUnit:GetID());
                        cargoCoTable.Button:RegisterCallback(Mouse.eLClick, UnitFlagClicked);
                        cargoCoTable.Button:SetToolTipType("EUI_UnitTooltip");
                        cargoCoTable.Button:SetToolTipCallback(UnitFlagToolTipCall);

                        if (pCargoUnit == UI.GetHeadSelectedUnit()) then
                            cargoCoTable.SelectHighlight:SetHide(false);
                        end
                        if (pCargoUnit:GetOwner() ~= Game.GetActivePlayer()) then
                            cargoCoTable.Button:SetAlpha(0.6);
                        else
                            if (not pCargoUnit:CanMove()) then
                                cargoCoTable.Button:SetAlpha(0.6);
                            elseif (pCargoUnit:HasMoved()) then
                                cargoCoTable.Button:SetAlpha(0.8);
                            else
                                cargoCoTable.Button:SetAlpha(1.0);
                            end
                        end
                    end
                end

                if pFirstCarriFlag == nil
                    and g_MasterList[pCarrierUnit:GetOwner()] ~= nil
                    and g_MasterList[pCarrierUnit:GetOwner()][pCarrierUnit:GetID()] ~= nil
                then
                    pFirstCarriFlag = g_MasterList[pCarrierUnit:GetOwner()][pCarrierUnit:GetID()].m_CarrierFlag;
                end
            end
        end

        if pFirstCarriFlag ~= nil and pFirstCarriFlag.m_GroupControls ~= nil then
            pFirstCarriFlag.m_GroupControls.Count:SetColorByName("Beige_Black_Alpha");
        end

        for k = 0, pPlot:GetNumUnits() - 1, 1 do
            local pOtherUnit = pPlot:GetUnit(k);
            if not (pOtherUnit:HasCargo() or pOtherUnit:IsCargo()) then
                unitCount = unitCount + 1;

                -----------------------------------------------
                -- button for the other units
                controlTable = {};
                ContextPtr:BuildInstanceForControl("UnitInstance", controlTable, g_UnitList.ListStack);

                TruncateString(controlTable.CarriName, 155,
                    Locale.ConvertTextKey("[ICON_MOVES]" .. pOtherUnit:GetName()));
                controlTable.Button:SetVoid1(pOtherUnit:GetOwner());
                controlTable.Button:SetVoid2(pOtherUnit:GetID());
                controlTable.Button:RegisterCallback(Mouse.eLClick, UnitFlagClicked);

                if (pOtherUnit == UI.GetHeadSelectedUnit()) then
                    controlTable.SelectHighlight:SetHide(false);
                end
                if (pOtherUnit:GetOwner() ~= Game.GetActivePlayer() or not pOtherUnit:CanMove()) then
                    controlTable.Button:SetAlpha(0.6);
                elseif (pOtherUnit:HasMoved()) then
                    controlTable.Button:SetAlpha(0.8);
                else
                    controlTable.Button:SetAlpha(1.0);
                end
            end
        end
    end

    g_UnitList.ListGrid:SetSizeY(math.min(26 * unitCount + 90, 298));

    g_UnitList.ListStack:CalculateSize();
    g_UnitList.ListStack:ReprocessAnchoring();

    g_UnitList.ScrollPanel:CalculateInternalSize();

    g_UnitList.LisAnchor:ChangeParent(g_SelectedContainer);
end

function OnCloseUnitList()
    g_ListPlot = nil;
    if not g_UnitList.LisAnchor:IsHidden() then
        g_UnitList.LisAnchor:SetHide(true);
    end
end

Events.UnitShouldDimFlag.Add(OnCloseUnitList);

-------------------------------------------------
-- On Unit Created
-------------------------------------------------
function OnUnitCreated(playerID, unitID, hexVec, unitType, cultureType, civID, primaryColor, secondaryColor,
                       unitFlagIndex, fogState, selected, military, notInvisible)
    if (Players[playerID] == nil or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    -- support for debug panel
    g_LastPlayerID = playerID;
    g_LastUnitID   = unitID;

    if (g_PrintDebug) then print("  Unit Created: " .. tostring(playerID) .. " " .. tostring(unitID) .. " " .. fogState); end
    g_UnitFlagClass:new(playerID, unitID, fogState, not notInvisible);
end

Events.SerialEventUnitCreated.Add(OnUnitCreated);



-------------------------------------------------
-- On Unit Position Changed
-- sent by the engine while it walks a unit around
-------------------------------------------------
function OnUnitPositionChanged(playerID, unitID, unitPosition)
    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive())
    --Players[ playerID ]:GetUnitByID( unitID ) == nil or
    --Players[ playerID ]:GetUnitByID( unitID ):IsDead() )
    then
        return;
    end

    if (g_MasterList[playerID] == nil or
        g_MasterList[playerID][unitID] == nil)
    then
        --print( string.format( "Unit not found for OnUnitMove: Player[%i] Unit[%i]", playerID, unitID ) );
    else
        local pUnit = Players[playerID]:GetUnitByID(unitID);
        if (pUnit ~= nil and pUnit:IsGarrisoned()) then
            -- When garrisoned, we want to line up the icon with the city banner.
            -- Some units sit at different heights, so repostion the icon world position to match the city banner
            local worldPosX, worldPosY, worldPosZ = GridToWorld(pUnit:GetX(), pUnit:GetY());
            unitPosition.z = worldPosZ;
        end

        local position = VecAdd(unitPosition, CityWorldPositionOffset);

        g_MasterList[playerID][unitID]:UnitMove(position.x, position.y, position.z);
    end
end

Events.LocalMachineUnitPositionChanged.Add(OnUnitPositionChanged);



--------------------------------------------------------------------------------
--------------------------------------------------------------------------------
function OnFlagTypeChange(playerID, unitID)
    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive() or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    if (g_MasterList[playerID] == nil or
        g_MasterList[playerID][unitID] == nil)
    then
        --print( string.format( "Unit not found for OnFlagTypeChange: Player[%i] Unit[%i]", playerID, unitID ) );
    else
        local unit = g_MasterList[playerID][unitID];
        unit:UpdateFlagType();
        unit:UpdateFlagOffset();
    end
end

Events.UnitActionChanged.Add(OnFlagTypeChange);
Events.UnitEmbark.Add(OnFlagTypeChange);


-------------------------------------------------
-- nukes teleport instead of moving
-------------------------------------------------
function OnUnitTeleported(i, j, playerID, unitID)
    -- spoof out the move queue changed logic.
    OnUnitMoveQueueChanged(playerID, unitID, false);
end

Events.SerialEventUnitTeleportedToHex.Add(OnUnitTeleported);


-------------------------------------------------
-- On Unit Move Queue Changed
-------------------------------------------------
function OnUnitMoveQueueChanged(playerID, unitID, bRemainingMoves)
    if (not bRemainingMoves) then
        if (Players[playerID] ~= nil and Players[playerID]:GetUnitByID(unitID) ~= nil
            and Players[playerID]:GetUnitByID(unitID):GetPlot() ~= nil
            and g_MasterList[playerID] ~= nil and g_MasterList[playerID][unitID] ~= nil
            and g_MasterList[playerID][unitID].m_Escort ~= nil)
        then
            local thisUnit = Players[playerID]:GetUnitByID(unitID);
            local flag = g_MasterList[playerID][unitID];
            local pPlot = thisUnit:GetPlot();
            local pAirCraftState = CheckPlot(flag.m_Escort);

            if flag.m_Escort:IsCity() then
                if flag.m_IsAirCraft then
                    UpdateCityCargo(flag.m_Escort, pAirCraftState);
                else
                    flag:GarrisonComplete(thisUnit:IsGarrisoned());
                end
            end

            if flag.m_Escort ~= pPlot then
                -- Moved Citadel Unit will be destroyed!
                if flag.m_SPUnitType == 1 then
                    --thisUnit:Kill();
                    return;
                end
                flag.m_Escort = pPlot;

                if flag.m_GroupControls then
                    if flag.m_CarrierFlag ~= nil then
                        flag.m_GroupControls.AirButton:SetVoid1(pPlot:GetX());
                        flag.m_GroupControls.AirButton:SetVoid2(pPlot:GetY());
                    end

                    if playerID == Game.GetActivePlayer() then
                        g_HasMove = true;
                    end
                end
                pAirCraftState = CheckPlot(pPlot);

                if pPlot:IsCity() then
                    if flag.m_IsAirCraft then
                        UpdateCityCargo(pPlot, pAirCraftState);
                    else
                        flag:GarrisonComplete(thisUnit:IsGarrisoned());
                    end
                end
            end
        end
    end
end

Events.UnitMoveQueueChanged.Add(OnUnitMoveQueueChanged);

-------------------------------------------------
-------------------------------------------------
function CheckPlot(plot)
    if (plot == nil or not plot:IsVisible(Game.GetActiveTeam())) then
        return;
    end

    local nonAirUnitNum = 0;
    local combatUnitNum = 0;
    local civilianUnitNum = 0;
    local tradeUnitNum = 0;
    local airCraftNum = 0;

    local carrierNum = 0;
    local firstCarrier = nil;
    local carrierFlag = nil;
    local isHasGroupAir = false;

    local combatUnitOrd = 0;
    local civilianUnitOrd = 0;
    local tradeUnitOrd = 0;

    local AllUCou = 0;
    local UnitCou = 0;
    local UnitOrd = 0;
    local HasComb = 0;

    -- check current hex for similar units
    if (plot:GetNumLayerUnits() > 1) then
        for i = 0, plot:GetNumLayerUnits() - 1, 1 do
            local test = plot:GetLayerUnit(i);
            if (g_PrintDebug) then print(string.format("Determining Plot for: Player[%i] Unit[%i] - %i", self.m_PlayerID,
                    self.m_UnitID, i)); end
            if (test ~= nil and not test:IsDead() and not test:IsDelayedDeath() and not test:IsInvisible(Game.GetActiveTeam()) and not test:IsGarrisoned())
            then
                if test:IsCargo() then
                    -- Loaded units are shown via their carrier's cargo count, not as separate ground units.
                    -- Air cargo is still counted for the city aircraft display.
                    if test:GetDomainType() == DomainTypes.DOMAIN_AIR then
                        airCraftNum = airCraftNum + 1;
                    end
                elseif test:IsCombatUnit() and not test:IsEmbarked() then
                    if (g_PrintDebug) then print(string.format("There is a Combat unit on that plot...")); end
                    combatUnitNum = combatUnitNum + 1;
                    nonAirUnitNum = nonAirUnitNum + 1;
                elseif test:IsTrade() then
                    tradeUnitNum = tradeUnitNum + 1;
                elseif test:GetDomainType() == DomainTypes.DOMAIN_AIR then
                    airCraftNum = airCraftNum + 1;
                else
                    civilianUnitNum = civilianUnitNum + 1;
                    nonAirUnitNum = nonAirUnitNum + 1;
                end

                if test:HasCargo() then
                    carrierNum = carrierNum + 1;
                    if carrierNum == 1 then
                        firstCarrier = test;
                    end
                end
            end
        end

        if firstCarrier ~= nil and (g_MasterList[firstCarrier:GetOwner()] ~= nil)
            and (g_MasterList[firstCarrier:GetOwner()][firstCarrier:GetID()] ~= nil)
        then
            carrierFlag = g_MasterList[firstCarrier:GetOwner()][firstCarrier:GetID()];
        end

        for j = 0, plot:GetNumLayerUnits() - 1, 1 do
            local stackUnit = plot:GetLayerUnit(j);
            if stackUnit and not stackUnit:IsDead() and not stackUnit:IsDelayedDeath() and not stackUnit:IsGarrisoned()
                and g_MasterList[stackUnit:GetOwner()] and g_MasterList[stackUnit:GetOwner()][stackUnit:GetID()]
            then
                local stackUnitFlag = g_MasterList[stackUnit:GetOwner()][stackUnit:GetID()];
                stackUnitFlag.m_Escort = plot;
                if stackUnit:IsInvisible(Game.GetActiveTeam()) then
                    stackUnitFlag:SetPlot(1, 0, 0, 0);
                else
                    if combatUnitNum > 0 then
                        HasComb = 2;
                    elseif tradeUnitNum > 0 and civilianUnitNum > 0 then
                        HasComb = 1;
                    else
                        HasComb = 0;
                    end

                    if (stackUnit:CargoSpace() > 0) then
                        if stackUnit:HasCargo() then
                            local cargoCount = 0;
                            for k = 0, plot:GetNumUnits() - 1 do
                                local cargoUnit = plot:GetUnit(k);
                                if cargoUnit ~= nil and cargoUnit:IsCargo()
                                    and not cargoUnit:IsInvisible(Game.GetActiveTeam())
                                then
                                    local pCargoTransport = cargoUnit:GetTransportUnit();
                                    if pCargoTransport ~= nil and pCargoTransport:GetID() == stackUnit:GetID() then
                                        cargoCount = cargoCount + 1;
                                    end
                                end
                            end
                            stackUnitFlag.m_CarrierFlag = carrierFlag;
                            stackUnitFlag.m_CargoCount = cargoCount;
                        else
                            stackUnitFlag.m_CarrierFlag = -1;
                            stackUnitFlag.m_CargoCount = 0;
                        end
                    end

                    if stackUnit:IsCargo() then
                        -- Cargo flags use their own position under the transport; do not consume a stack order slot.
                        AllUCou = 1;
                        UnitCou = 1;
                        UnitOrd = 1;
                    elseif stackUnit:IsCombatUnit() and not stackUnit:IsEmbarked() then
                        combatUnitOrd = combatUnitOrd + 1;
                        AllUCou = nonAirUnitNum;
                        UnitCou = combatUnitNum;
                        UnitOrd = combatUnitOrd;
                    elseif stackUnit:IsTrade() then
                        tradeUnitOrd = tradeUnitOrd + 1;
                        AllUCou = nonAirUnitNum;
                        UnitCou = tradeUnitNum;
                        UnitOrd = tradeUnitOrd;
                    elseif stackUnit:GetDomainType() == DomainTypes.DOMAIN_AIR then
                        AllUCou = airCraftNum;
                        UnitCou = 0;
                        UnitOrd = 0;
                    else
                        civilianUnitOrd = civilianUnitOrd + 1;
                        AllUCou = nonAirUnitNum;
                        UnitCou = civilianUnitNum;
                        UnitOrd = civilianUnitOrd;
                    end
                    stackUnitFlag:SetPlot(AllUCou, UnitCou, UnitOrd, HasComb);
                end
            end
        end
    elseif plot:GetNumLayerUnits() == 1 then
        local pUnit = plot:GetLayerUnit(0);
        if pUnit ~= nil and (g_MasterList[pUnit:GetOwner()] ~= nil)
            and (g_MasterList[pUnit:GetOwner()][pUnit:GetID()] ~= nil)
        then
            local pUnitFlag = g_MasterList[pUnit:GetOwner()][pUnit:GetID()];
            pUnitFlag.m_Escort = plot;

            if (pUnit:CargoSpace() > 0) then
                pUnitFlag.m_CarrierFlag = -1;
                pUnitFlag.m_CargoCount = 0;
            end
            if (pUnit:GetDomainType() == DomainTypes.DOMAIN_AIR) then
                airCraftNum = 1;
            end
            AllUCou = 1;

            pUnitFlag:SetPlot(AllUCou, UnitCou, UnitOrd, HasComb);
        end
    end

    return { airCraftNum, isHasGroupAir };
end

-------------------------------------------------
-------------------------------------------------
-- Refresh the cargo badge right after a Lua-driven load (land cargo like P1500).
LuaEvents.SP_CargoChanged.Add(function(x, y)
    local pPlot = Map.GetPlot(x, y);
    if pPlot ~= nil then
        CheckPlot(pPlot);
    end
end)

-- Also refresh the cargo badge when a unit loads/unloads through gameplay actions.
Events.UnitActionChanged.Add(function(playerID, unitID)
    if Players[playerID] == nil then return end
    local pUnit = Players[playerID]:GetUnitByID(unitID);
    if pUnit ~= nil and pUnit:GetPlot() ~= nil then
        CheckPlot(pUnit:GetPlot());
    end
end)

-------------------------------------------------
-------------------------------------------------
-- Refresh cargo badges on the old and new plot whenever a unit changes plot.
GameEvents.UnitSetXY.Add(function(playerID, unitID, x, y)
    if g_MasterList[playerID] == nil or g_MasterList[playerID][unitID] == nil then return end
    local flag = g_MasterList[playerID][unitID];
    local newPlot = Map.GetPlot(x, y);
    if newPlot == nil then return end
    local oldPlot = flag.m_Escort;
    if oldPlot ~= nil and oldPlot ~= newPlot then
        CheckPlot(oldPlot);
    end
    flag.m_Escort = newPlot;
    CheckPlot(newPlot);
end)

-------------------------------------------------
-------------------------------------------------
function UpdateCityCargo(pPlot, AirCraftState)
    if pPlot == nil then
        return;
    end

    local cityFlagInstance = g_CityFlags[pPlot:GetX() .. " " .. pPlot:GetY()];
    if not pPlot:IsVisible(Game.GetActiveTeam()) then
        if cityFlagInstance ~= nil then
            cityFlagInstance.Anchor:SetHide(true);
        end
    elseif (pPlot:IsCity() and AirCraftState[1] > 0) then
        if (cityFlagInstance == nil) then
            cityFlagInstance = {};
            ContextPtr:BuildInstanceForControl("CityFlag", cityFlagInstance, Controls.CityContainer);
            g_CityFlags[pPlot:GetX() .. " " .. pPlot:GetY()] = cityFlagInstance;

            local worldPos = Vector4(GridToWorld(pPlot:GetX(), pPlot:GetY()));
            cityFlagInstance.Anchor:SetWorldPosition(VecAdd(worldPos, CityWorldPositionOffset));
        end
        cityFlagInstance.AirButton:SetVoid1(pPlot:GetX());
        cityFlagInstance.AirButton:SetVoid2(pPlot:GetY());
        cityFlagInstance.AirButton:RegisterCallback(Mouse.eLClick, OnCargoClicked);
        cityFlagInstance.AirButton:SetHide(false);
        cityFlagInstance.Count:LocalizeAndSetText(AirCraftState[1]);
        cityFlagInstance.AirButton:LocalizeAndSetToolTip("TXT_KEY_STATIONED_AIRCRAFT", AirCraftState[1]);
        if not AirCraftState[2] then
            cityFlagInstance.Count:SetColorByName("Beige_Black_Alpha");
        else
            cityFlagInstance.Count:SetColorByName("Gold_Medal");
        end
        cityFlagInstance.Anchor:SetHide(false);
    else
        if (cityFlagInstance ~= nil) then
            cityFlagInstance.Anchor:SetHide(true);
        end
    end
end

-------------------------------------------------
-------------------------------------------------
function OnCityCreated(hexPos, playerID, cityID, cultureType, eraType, continent, populationSize, size, fowState)
    local gridPosX, gridPosY = ToGridFromHex(hexPos.x, hexPos.y);
    -- print( "gridPosX, gridPosY: "..tostring(gridPosX)..","..tostring(gridPosY) );
    local pAirCraftState = CheckPlot(Map.GetPlot(gridPosX, gridPosY));
    UpdateCityCargo(Map.GetPlot(gridPosX, gridPosY), pAirCraftState);

    --[[ Set the visibility
    if (pCityFlag ~= nil) then
        local bInvisible = fowState ~= WhiteFog;
        pCityFlag.Anchor:SetHide( bInvisible );
   end]]
end

Events.SerialEventCityCreated.Add(OnCityCreated);


-------------------------------------------------
-- On Unit Garrison
-------------------------------------------------
function OnUnitGarrison(playerID, unitID, bGarrisoned)
    if not UnitMoving(playerID, unitID) and g_MasterList[playerID] ~= nil then
        local flag = g_MasterList[playerID][unitID];
        if flag ~= nil then
            flag:GarrisonComplete(bGarrisoned);
        end
    end
end

Events.UnitGarrison.Add(OnUnitGarrison);


-------------------------------------------------
-------------------------------------------------
function OnUnitVisibility(playerID, unitID, visible, checkFlag, blendTime)
    if checkFlag then
        if (g_MasterList[playerID] ~= nil
            and g_MasterList[playerID][unitID] ~= nil)
        then
            local flag = g_MasterList[playerID][unitID];
            flag.m_IsInvisible = not visible;
            local pAirCraftState = CheckPlot(flag.m_Escort);
            if flag.m_IsAirCraft and flag.m_Escort and flag.m_Escort:IsCity() then
                UpdateCityCargo(flag.m_Escort, pAirCraftState);
            end
            flag:UpdateVisibility();
        end
    end
end

Events.UnitVisibilityChanged.Add(OnUnitVisibility);


-------------------------------------------------
-- On Unit Destroyed
-------------------------------------------------
function OnUnitDestroyed(playerID, unitID)
    if (g_MasterList[playerID] == nil or
        g_MasterList[playerID][unitID] == nil)
    then
        --print( string.format( "Unit not found for OnUnitDestroyed: Player[%i] Unit[%i]", playerID, unitID ) );
    else
        g_MasterList[playerID][unitID]:destroy();
    end
end

Events.SerialEventUnitDestroyed.Add(OnUnitDestroyed);


-------------------------------------------------
-- On Flag Clicked
-------------------------------------------------
function UnitFlagClicked(playerID, unitID)
    Events.SerialEventUnitFlagSelected(playerID, unitID);
end

function UnitFlagEnter(playerID, unitID)
    if (g_MasterList[playerID] ~= nil and
        g_MasterList[playerID][unitID] ~= nil) then
        g_MasterList[playerID][unitID]:OverrideDimmedFlag(true);
    end
end

function UnitFlagExit(playerID, unitID)
    if (g_MasterList[playerID] ~= nil and
        g_MasterList[playerID][unitID] ~= nil) then
        local flag = g_MasterList[playerID][unitID];
        flag:OverrideDimmedFlag(flag.m_IsSelected);
    end
end

-------------------------------------------------
-------------------------------------------------
function OnUnitSelect(playerID, unitID, i, j, k, isSelected)
    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive() or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    if (g_MasterList[playerID] == nil or
        g_MasterList[playerID][unitID] == nil)
    then
        print(string.format("Unit not found for OnUnitSelect: Player[%i] Unit[%i]", playerID, unitID));
    else
        g_MasterList[playerID][unitID]:UpdateSelected(isSelected);
    end
end

Events.UnitSelectionChanged.Add(OnUnitSelect);



--------------------------------------------------------------------------------
-- Unit SetDamage was called - we only enter this function if the amount of damage actually changed
--------------------------------------------------------------------------------
function OnUnitSetDamage(playerID, unitID, iDamage, iPreviousDamage)
    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive() or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    if (g_MasterList[playerID] == nil or
        g_MasterList[playerID][unitID] == nil)
    then
        --print( "Unit not found for OnUnitSetDamage: Player[" .. tostring( playerID ) .. "] Unit[" .. tostring( unitID ) .. "]" );
    else
        g_MasterList[playerID][unitID]:UpdateHealth();
    end
end

Events.SerialEventUnitSetDamage.Add(OnUnitSetDamage);

--------------------------------------------------------------------------------
-- A unit has changed its name, update the tool tip string
--------------------------------------------------------------------------------
function OnUnitNameChanged(playerID, unitID)
    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive() or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    if (g_MasterList[playerID] ~= nil) then
        local pFlag = g_MasterList[playerID][unitID];
        if (pFlag ~= nil) then
            pFlag:UpdateName();
        end
    end
end

Events.UnitNameChanged.Add(OnUnitNameChanged);


------------------------------------------------------------
-- this goes off when a hex is seen or unseen
------------------------------------------------------------
function OnHexFogEvent(hexPos, fogState, bWholeMap)
    local bInvisible = fogState ~= WhiteFog;
    local bCheckPlot = false;
    if (bWholeMap) then
        for playerID, playerTable in pairs(g_MasterList)
        do
            for unitID, flag in pairs(playerTable)
            do
                flag:SetFogState(fogState);
            end
        end

        -- Do the city flags
        for cityIndex, pCityFlag in pairs(g_CityFlags) do
            pCityFlag.Anchor:SetHide(bInvisible);
        end
    else
        local gridVecX, gridVecY = ToGridFromHex(hexPos.x, hexPos.y);
        local plot = Map.GetPlot(gridVecX, gridVecY);

        if (plot ~= nil) then
            local unitCount = plot:GetNumLayerUnits(); -- Get all layers, so we update the trade units as well
            if unitCount == 0 then
                return;
            end

            for i = 0, unitCount - 1, 1 do
                local unit = plot:GetLayerUnit(i); -- Get all layers, so we update the trade units as well
                if (unit ~= nil)
                then
                    local owner, unitID = unit:GetOwner(), unit:GetID();
                    if (g_MasterList[owner] ~= nil and
                        g_MasterList[owner][unitID] ~= nil)
                    then
                        local bIsCurrentlyVisible = g_MasterList[owner][unitID].m_IsCurrentlyVisible;
                        --print( " FOG OF WAR'd!! " .. owner .. " " .. unitID .. " " .. fogState );
                        g_MasterList[owner][unitID]:SetFogState(fogState);
                        if not bInvisible and not bCheckPlot and not bIsCurrentlyVisible
                            and g_MasterList[owner][unitID].m_IsCurrentlyVisible
                        then
                            bCheckPlot = true;
                        end
                    end
                end
            end

            if bCheckPlot then
                local airCraftState = CheckPlot(plot);
                -- Do city flag
                if plot:IsCity() then
                    UpdateCityCargo(plot, airCraftState);
                end
            end
        end
    end
end

Events.HexFOWStateChanged.Add(OnHexFogEvent);




--------------------------------------------------------------------------------
-- Update the name of all unit flags.
--------------------------------------------------------------------------------
function UpdateAllFlagNames()
    for playerID, playerTable in pairs(g_MasterList) do
        for unitID, flag in pairs(playerTable) do
            flag:UpdateName(fogState);
        end
    end
end

-- We have to update all flags because we don't know which player was updated (disconnected/reconnected/etc).
Events.MultiplayerGamePlayerUpdated.Add(UpdateAllFlagNames);


------------------------------------------------------------
-- this goes off when a unit moves into or out of the fog
------------------------------------------------------------
function OnUnitFogEvent(playerID, unitID, fogState)
    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive() or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    playerTable = g_MasterList[playerID];
    if (playerTable ~= nil)
    then
        local flag = playerTable[unitID];
        if (flag ~= nil)
        then
            flag:SetFogState(fogState);
        end
    end
end

Events.UnitStateChangeDetected.Add(OnUnitFogEvent);



------------------------------------------------------------
-- this goes off when gameplay decides a unit's flag should be dimmed or not
------------------------------------------------------------
function OnDimEvent(playerID, unitID, bDim)
    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive() or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    playerTable = g_MasterList[playerID];
    if (playerTable ~= nil)
    then
        local pUnit = Players[playerID]:GetUnitByID(unitID);
        local flag = playerTable[unitID];
        if (flag ~= nil)
        then
            local active_team = Game.GetActiveTeam();
            local team = Players[playerID]:GetTeam();

            if (active_team == team) then
                -- print( "  Unit dim: " .. tostring( playerID ) .. " " .. tostring( unitID ) .. " " .. iDim );
                flag:SetDim(bDim);
            end
            if pUnit:IsMustSetUpToRangedAttack() then
                flag:UpdateFlagType();
            end
            if (flag.m_SPUnitType == 1 and not pUnit:IsImmobile())
            or (pUnit:IsImmobile() and flag.m_SPUnitType ~= 1)
            then
                flag:UpdateUnitType();
                flag:UpdateFlagType();
            end
        end
    end
end

Events.UnitShouldDimFlag.Add(OnDimEvent);



------------------------------------------------------------
-- this goes off when gameplay decides a unit is threatening and wants it marked
------------------------------------------------------------
function OnMarkThreateningEvent(playerID, unitID, bMark)
    -- print("Marking Unit as Threatening: " .. tostring(playerID) .. ", " .. tostring(unitID) .. ", " .. tostring(bMark));

    if (Players[playerID] == nil or
        not Players[playerID]:IsAlive() or
        Players[playerID]:GetUnitByID(unitID) == nil or
        Players[playerID]:GetUnitByID(unitID):IsDead())
    then
        return;
    end

    playerTable = g_MasterList[playerID];
    if (playerTable ~= nil)
    then
        local flag = playerTable[unitID];
        if (flag ~= nil)
        then
            --print( "  Unit mark threatening: " .. tostring( playerID ) .. " " .. tostring( unitID ) .. " " .. tostring(bMark) );
            flag:SetFlash(bMark);
        end
    end
end

Events.UnitMarkThreatening.Add(OnMarkThreateningEvent);










-- -------------------------------------------------------
-- temp to make updating units easier
-- -------------------------------------------------------
g_LastPlayerID = 0;
g_LastUnitID   = 0;



------------------------------------------------------------
-- scan for all cities when we are loaded
-- this keeps the banners from disappearing on hotload
------------------------------------------------------------
if (ContextPtr:IsHotLoad())
then
    local i = 0;
    local player = Players[i];
    while player ~= nil
    do
        if (player:IsAlive())
        then
            for unit in player:Units() do
                local plot = Map.GetPlot(unit:GetX(), unit:GetY());
                if (plot ~= nil) then
                    if (plot:IsVisible(Game.GetActiveTeam())) then
                        OnUnitCreated(player:GetID(), unit:GetID(), 0, 0, 0, 0, 0, 0, 0, WhiteFog, 0, 0, true);
                    end
                end
            end
        end

        i = i + 1;
        player = Players[i];
    end
end

------------------------------------------------------------
------------------------------------------------------------
function OnStrategicViewStateChanged(bStrategicView, bCityBanners)
    g_GarrisonedUnitFlagsInStrategicView = bStrategicView and bCityBanners;
    for playerID, playerTable in pairs(g_MasterList)
    do
        for unitID, flag in pairs(playerTable)
        do
            flag:UpdateVisibility();
            if flag.m_CarrierFlag == flag or flag.m_IsSelected then
                flag:UpdateFlagOffset();
            end
        end
    end
end

Events.StrategicViewStateChanged.Add(OnStrategicViewStateChanged);


------------------------------------------------------------
------------------------------------------------------------
function OnCityDestroyed(hexPos, playerID, cityID)
    local pPlot = Map.GetPlot(ToGridFromHex(hexPos.x, hexPos.y));
    if (pPlot ~= nil) then
        local count = pPlot:GetNumUnits();
        for i = 0, count - 1 do
            local pUnit = pPlot:GetUnit(i);
            if (pUnit ~= nil) then
                local playerTable = g_MasterList[pUnit:GetOwner()];
                if (playerTable ~= nil) then
                    local pFlag = playerTable[pUnit:GetID()];
                    if (pFlag ~= nil) then
                        pFlag:UpdateFlagOffset();
                    end
                end
            end
        end

        if g_CityFlags[pPlot:GetX() .. " " .. pPlot:GetY()] ~= nil then
            Controls.CityContainer:ReleaseChild(g_CityFlags[pPlot:GetX() .. " " .. pPlot:GetY()].Anchor);
            g_CityFlags[pPlot:GetX() .. " " .. pPlot:GetY()] = nil;
        end
    end
end

Events.SerialEventCityDestroyed.Add(OnCityDestroyed);
Events.SerialEventCityCaptured.Add(OnCityDestroyed);


------------------------------------------------------------
------------------------------------------------------------
local g_AttackerPlot = nil;
local g_DefenderPlot = nil;

function OnCombatBegin(m_AttackerPlayer,
                       m_AttackerUnitID,
                       m_AttackerUnitDamage,
                       m_AttackerFinalUnitDamage,
                       m_AttackerMaxHitPoints,
                       m_DefenderPlayer,
                       m_DefenderUnitID,
                       m_DefenderUnitDamage,
                       m_DefenderFinalUnitDamage,
                       m_DefenderMaxHitPoints,
                       m_bContinuation)
    if not g_UnitList.LisAnchor:IsHidden() then
        g_UnitList.LisAnchor:SetHide(true);
    end

    if Players[m_AttackerPlayer] ~= nil
        and Players[m_AttackerPlayer]:GetUnitByID(m_AttackerUnitID) ~= nil
        and Players[m_AttackerPlayer]:GetUnitByID(m_AttackerUnitID):GetPlot() ~= nil
    then
        g_AttackerPlot = Players[m_AttackerPlayer]:GetUnitByID(m_AttackerUnitID):GetPlot();

        for i = 0, g_AttackerPlot:GetNumLayerUnits() - 1, 1 do
            local attplotunit = g_AttackerPlot:GetLayerUnit(i);
            if (g_MasterList[attplotunit:GetOwner()] ~= nil)
                and (g_MasterList[attplotunit:GetOwner()][attplotunit:GetID()] ~= nil)
            then
                local flag = g_MasterList[attplotunit:GetOwner()][attplotunit:GetID()];
                if attplotunit:GetID() == m_AttackerUnitID then
                    flag.m_IsForceHide = false;
                else
                    flag.m_IsForceHide = true;
                end
                flag:UpdateVisibility();
            end
        end
    end

    if Players[m_DefenderPlayer] ~= nil
        and Players[m_DefenderPlayer]:GetUnitByID(m_DefenderUnitID) ~= nil
        and Players[m_DefenderPlayer]:GetUnitByID(m_DefenderUnitID):GetPlot() ~= nil
    then
        g_DefenderPlot = Players[m_DefenderPlayer]:GetUnitByID(m_DefenderUnitID):GetPlot();

        for i = 0, g_DefenderPlot:GetNumLayerUnits() - 1, 1 do
            local defplotunit = g_DefenderPlot:GetLayerUnit(i);
            if (g_MasterList[defplotunit:GetOwner()] ~= nil)
                and (g_MasterList[defplotunit:GetOwner()][defplotunit:GetID()] ~= nil)
            then
                local flag = g_MasterList[defplotunit:GetOwner()][defplotunit:GetID()];
                if defplotunit:GetID() == m_DefenderUnitID then
                    flag.m_IsForceHide = false;
                else
                    flag.m_IsForceHide = true;
                end
                flag:UpdateVisibility();
            end
        end
    end
end

Events.RunCombatSim.Add(OnCombatBegin);


------------------------------------------------------------
------------------------------------------------------------
function OnCombatEnd(m_AttackerPlayer,
                     m_AttackerUnitID,
                     m_AttackerUnitDamage,
                     m_AttackerFinalUnitDamage,
                     m_AttackerMaxHitPoints,
                     m_DefenderPlayer,
                     m_DefenderUnitID,
                     m_DefenderUnitDamage,
                     m_DefenderFinalUnitDamage,
                     m_DefenderMaxHitPoints)
    if not g_UnitList.LisAnchor:IsHidden() then
        g_UnitList.LisAnchor:SetHide(true);
    end

    if g_AttackerPlot ~= nil then
        for i = 0, g_AttackerPlot:GetNumLayerUnits() - 1, 1 do
            local attplotunit = g_AttackerPlot:GetLayerUnit(i);
            if (g_MasterList[attplotunit:GetOwner()] ~= nil)
                and (g_MasterList[attplotunit:GetOwner()][attplotunit:GetID()] ~= nil)
            then
                local flag = g_MasterList[attplotunit:GetOwner()][attplotunit:GetID()];
                flag.m_IsForceHide = false;
                flag:UpdateVisibility();
            end
        end
    end

    if g_DefenderPlot ~= nil then
        for i = 0, g_DefenderPlot:GetNumLayerUnits() - 1, 1 do
            local defplotunit = g_DefenderPlot:GetLayerUnit(i);
            if (g_MasterList[defplotunit:GetOwner()] ~= nil)
                and (g_MasterList[defplotunit:GetOwner()][defplotunit:GetID()] ~= nil)
            then
                local flag = g_MasterList[defplotunit:GetOwner()][defplotunit:GetID()];
                flag.m_IsForceHide = false;
                flag:UpdateVisibility();
            end
        end
    end

    g_AttackerPlot = nil;
    g_DefenderPlot = nil;
end

Events.EndCombatSim.Add(OnCombatEnd);


----------------------------------------------------------------
-- on shutdown, we need to get the selected flag instance back,
-- or we'll assert clearing the registered button handler
function OnShutdown()
    -- doesn't really matter where we put it, as long as we own it again.
    if (g_SelectedFlag ~= nil) then
        g_SelectedFlag.m_Instance.Anchor:ChangeParent(Controls.MilitaryFlags);
    end
end

ContextPtr:SetShutdown(OnShutdown);

----------------------------------------------------------------
-- 'Active' (local human) player has changed
----------------------------------------------------------------
function OnActivePlayerChanged(iActivePlayer, iPrevActivePlayer)
    local iActivePlayerID = Game.GetActivePlayer();

    if (g_SelectedFlag ~= nil) then
        g_SelectedFlag.m_Instance.Anchor:ChangeParent(Controls.MilitaryFlags);
        g_SelectedFlag = nil;
    end

    -- Rebuild all the tool tip strings.
    for playerID, playerTable in pairs(g_MasterList)
    do
        local pPlayer = Players[playerID];

        local bIsActivePlayer = (playerID == iActivePlayer);

        -- Only need to do this for human players
        if (pPlayer:IsHuman()) then
            for unitID, pFlag in pairs(playerTable)
            do
                local pUnit = pPlayer:GetUnitByID(unitID);
                if (pUnit ~= nil) then
                    --[[
					local toolTipString;
					if (PreGame.IsMultiplayerGame()) then
						toolTipString = Locale.ConvertTextKey("TXT_KEY_MULTIPLAYER_UNIT_TT", pPlayer:GetNickName(), pPlayer:GetCivilizationAdjectiveKey(), pUnit:GetNameKey());
					else
						if (pUnit:HasName()) then
							local desc = Locale.ConvertTextKey("TXT_KEY_PLOTROLL_UNIT_DESCRIPTION_CIV",  pPlayer:GetCivilizationAdjectiveKey(), pUnit:GetNameKey());
							toolTipString = string.format("%s (%s)", Locale.Lookup(pUnit:GetName()), desc);
						else
							toolTipString = Locale.ConvertTextKey("TXT_KEY_PLOTROLL_UNIT_DESCRIPTION_CIV",  pPlayer:GetCivilizationAdjectiveKey(), pUnit:GetNameKey());
						end
					end

					local eReligion = pUnit:GetReligion();
					if (eReligion > ReligionTypes.RELIGION_PANTHEON) then
						toolTipString = toolTipString .. " - " .. Locale.ConvertTextKey(GameInfo.Religions[eReligion].Description);
					end
					]]
                    if (bIsActivePlayer) then
                        -- toolTipString = toolTipString .. Locale.ConvertTextKey( "TXT_KEY_UPANEL_CLICK_TO_SELECT" );
                        pFlag.m_Instance.NormalButton:SetDisabled(false);
                        pFlag.m_Instance.NormalButton:SetConsumeMouseOver(true);
                        pFlag.m_Instance.HealthBarButton:SetDisabled(false);
                        pFlag.m_Instance.HealthBarButton:SetConsumeMouseOver(true);
                    else
                        pFlag.m_Instance.NormalButton:SetDisabled(true);
                        pFlag.m_Instance.NormalButton:SetConsumeMouseOver(false);
                        pFlag.m_Instance.HealthBarButton:SetDisabled(true);
                        pFlag.m_Instance.HealthBarButton:SetConsumeMouseOver(false);
                    end

						pFlag.m_Instance.NormalButton:SetToolTipCallback(UnitFlagToolTip);   ----简化
                        pFlag.m_Instance.HealthBarButton:SetToolTipCallback(UnitFlagToolTip);  ----简化

                    pFlag:UpdateFlagOffset();
                end
            end
        end
    end
end
Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged);





-- ak/FlagPromotions
local isPromotionFlagsEUI = true
local PromotionFlagsSettings_MaxPromosToShow = 13
local PromotionFlagQuery = DB.CreateQuery([[
	SELECT UnitPromotions.ID, UnitPromotions.Type, UnitPromotions.PortraitIndex, UnitPromotions.IconAtlas, UnitPromotions.Description, UnitPromotions.Help, UnitPromotions.ShowInFlag
	FROM UnitPromotions
	WHERE UnitPromotions.ShowInFlag > -1;
]]);
local PromotionFlagTable = {}
for row in PromotionFlagQuery() do PromotionFlagTable[row.ID] = row end
local function AddPromotionIcon(flag, promoID, iconPositionID)
    local button = flag.m_Instance['Promotion'..iconPositionID]
    local promo = PromotionFlagTable[promoID]
    
    if not IconHookup( promo.PortraitIndex, 16, promo.IconAtlas, button ) then   
        print("No 16x16 icon for ".. promo.Type .. " failing back to the yellow triangle")
        IconHookup( 59, 16, "PROMOTION_ATLAS", button )                          -- 16 → 45
    end
    
    local hoverText = string.format("[COLOR_YELLOW]%s[ENDCOLOR][NEWLINE]%s",
        Locale.ConvertTextKey(promo.Description),
        Locale.ConvertTextKey(promo.Help)
    )
    button:SetToolTipString(hoverText)
end
local function UpdatePromotions(playerID, unitID)
	local flag = g_MasterList[playerID][unitID]
	if flag == nil then
		-- DebugPrint("UpdatePromotions, No flag! playerID:" .. tostring(playerID) .. ", unitID:" .. tostring(unitID))
		return
	end

	local player = Players[playerID]
	local unit = player:GetUnitByID(unitID)
	if unit == nil then 
		--that's weird, ah well nevermind!
		-- DebugPrint("UpdatePromotions, flag exists but, unit appears to be nil, bailing out... playerID:" .. tostring(playerID) ..  ", unitID:".. tostring(unitID))
		return
	end

	local iconPositionID	= 1
	local promos			= {}	

    for _, promo in pairs(PromotionFlagTable) do
		local promoID = promo.ID
		if unit:IsHasPromotion(promoID)then
			table.insert(promos, promoID)
		end
	end

    -- Min ID First
	table.sort(promos, function(a, b)
		return PromotionFlagTable[a].ShowInFlag < PromotionFlagTable[b].ShowInFlag
	end)

	local iPromotionsStackMax = math.min(13, (PromotionFlagsSettings_MaxPromosToShow or 13))
	for iconPositionID = 1, iPromotionsStackMax do
		local button = flag.m_Instance['Promotion'..iconPositionID]
		button:UnloadTexture()
		if promos[iconPositionID] then
			AddPromotionIcon(flag, promos[iconPositionID], iconPositionID)
			button:SetHide(false)
		else
			button:SetHide(true)
		end
	end	

	flag.m_Instance.EarnedPromotionStack1:CalculateSize()
	flag.m_Instance.EarnedPromotionStack1:ReprocessAnchoring()
	
	flag.m_Instance.EarnedPromotionStack2:CalculateSize()
	flag.m_Instance.EarnedPromotionStack2:ReprocessAnchoring()
end
local function RefreshUnitPromotionsGlobally()
	--local swStart = os.clock()
	local unitCount = 0
	for playerID, unitList in pairs(g_MasterList) do
		for unitID, flag in pairs(unitList) do
			UpdatePromotions(playerID, unitID)
			unitCount = unitCount + 1
		end
	end
	--print(string.format("RefreshUnitPromotionsGlobally processed %i units in %.3f seconds", unitCount, os.clock()-swStart))
end
if isPromotionFlagsEUI then
	Events.SerialEventUnitCreated.Add(UpdatePromotions);
	GameEvents.UnitPromoted.Add(function(playerID, unitID, promoType) UpdatePromotions(playerID, unitID) end);
    Events.UnitSelectionChanged.Add(function(playerID, unitID) UpdatePromotions(playerID, unitID) end);
    Events.ActivePlayerTurnStart.Add(RefreshUnitPromotionsGlobally);
end