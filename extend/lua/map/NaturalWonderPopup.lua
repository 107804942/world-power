-------------------------------------------------
-- Natural Wonder Popup
-------------------------------------------------
include( "IconSupport" );

local m_PopupInfo = nil;
local m_bResizePending = false;
local m_iResizeTicks = 0;

-------------------------------------------------
-- Helpers
-------------------------------------------------
local function GetPlotTypeName( plotType )
	local textKey = "TXT_KEY_POP_NATURAL_WONDER_ADJACENT_" .. tostring(plotType);
	local name = Locale.ConvertTextKey(textKey);
	if (name ~= nil and name ~= "" and name ~= textKey) then
		return name;
	end
	if (GameInfo.Plots) then
		local plotInfo = GameInfo.Plots[plotType];
		if (plotInfo and plotInfo.Description and plotInfo.Description ~= "") then
			return Locale.ConvertTextKey(plotInfo.Description);
		end
	end
	return tostring(plotType);
end

local function ResizePopupToFitContent()
	local iTextHeight = Controls.DescriptionLabel:GetSizeY();
	if (not iTextHeight or iTextHeight <= 0) then
		return false;
	end
	local iBoxHeight = iTextHeight + 24;
	Controls.DescriptionBox:SetSizeY(iBoxHeight);
	Controls.MainGrid:SetSizeY(90 + iBoxHeight + 56);
	Controls.MainGrid:ReprocessAnchoring();
	return true;
end

-------------------------------------------------
-- On Display
-------------------------------------------------
function OnPopup( popupInfo )

	if( popupInfo.Type ~= ButtonPopupTypes.BUTTONPOPUP_NATURAL_WONDER_REWARD ) then
		return;
	end
	
	local x = popupInfo.Data1;
	local y = popupInfo.Data2;
	local iFinderGold = popupInfo.Data3;
	local bFirstFinder = popupInfo.Option1;
	
	SetIcon(x, y);
	
	m_PopupInfo = popupInfo;
	
	local pNaturalWonderPlot = Map.GetPlot(x, y);
	local feature = pNaturalWonderPlot:GetFeatureType();
	local info = GameInfo.Features[feature];
	local condition = "FeatureType = '" .. info.Type .. "'"
				
	local yieldString = Locale.ConvertTextKey("TXT_KEY_POP_NATURAL_WONDER_FOUND_TT", info.Description);
	local numYields = 0;
	for row in GameInfo.Feature_YieldChanges( condition ) do
	    if (row.Yield > 0) then
	        numYields = numYields + 1;
			yieldString = yieldString .. " " .. tostring(row.Yield) .. " ";
			yieldString = yieldString .. GameInfo.Yields[row.YieldType].IconString .. " ";
		end
	end	
	if (numYields == 0) then
		yieldString = yieldString .. " " .. Locale.ConvertTextKey( "TXT_KEY_PEDIA_NO_YIELD" );
	end

	--numYields = 0;
	--for row in GameInfo.Feature_EraYieldChanges( condition ) do
	   -- if (row.Yield > 0) then
			--if(yieldString ~= "" and numYields == 0)then
				--yieldString = yieldString .. "[NEWLINE]" .. Locale.ConvertTextKey( "TXT_KEY_PEDIA_ERA_YIELD" )
			--end
	       -- numYields = numYields + 1;
			--yieldString = yieldString .. " " .. tostring(row.Yield) .. " ";
			--yieldString = yieldString .. GameInfo.Yields[row.YieldType].IconString .. " ";
		--end
	--end	
	
	if (info.InBorderHappiness > 0) then
	    yieldString = yieldString .. Locale.ConvertTextKey("TXT_KEY_POP_NATURAL_WONDER_FOUND_HAPPY", info.InBorderHappiness);
	end
	
	if (info.AdjacentUnitFreePromotion) then
		local thisPromotion = GameInfo.UnitPromotions[info.AdjacentUnitFreePromotion];
		yieldString = yieldString .. Locale.ConvertTextKey("TXT_KEY_POP_NATURAL_WONDER_FOUND_PROMOTE", Locale.ConvertTextKey(thisPromotion.Description));
	end

	if (info.FreePromotionIfOwned) then
		local thisPromotion = GameInfo.UnitPromotions[info.FreePromotionIfOwned];
		if (thisPromotion) then
			yieldString = yieldString .. Locale.ConvertTextKey("TXT_KEY_POP_NATURAL_WONDER_FOUND_PROMOTE_OWNED", Locale.ConvertTextKey(thisPromotion.Description));
			-- 显示该晋升的 Help 文本
			if (thisPromotion.Help and thisPromotion.Help ~= "") then
				local helpText = Locale.ConvertTextKey(thisPromotion.Help);
				if (helpText) then
					helpText = helpText:gsub("^%s+", ""):gsub("%s+$", "");
					if (helpText ~= "") then
						yieldString = yieldString .. "[NEWLINE]" .. helpText;
					end
				end
			end
		end
	end

	-- 临近地块的产出加成（Plot_AdjacentFeatureYieldChanges�?
	local adjacentPlotOrder = {};
	local adjacentPlotYields = {};
	for row in GameInfo.Plot_AdjacentFeatureYieldChanges( condition ) do
		if (row.PlotType and row.YieldType and row.Yield and row.Yield ~= 0) then
			local plotType = row.PlotType;
			local entry = adjacentPlotYields[plotType];
			if (entry == nil) then
				entry = { yieldOrder = {}, yields = {} };
				adjacentPlotYields[plotType] = entry;
				table.insert(adjacentPlotOrder, plotType);
			end
			if (entry.yields[row.YieldType] == nil) then
				entry.yields[row.YieldType] = 0;
				table.insert(entry.yieldOrder, row.YieldType);
			end
			entry.yields[row.YieldType] = entry.yields[row.YieldType] + row.Yield;
		end
	end
	if (#adjacentPlotOrder > 0) then
		yieldString = yieldString .. Locale.ConvertTextKey("TXT_KEY_POP_NATURAL_WONDER_ADJACENT_YIELD");
		for _, plotType in ipairs(adjacentPlotOrder) do
			local entry = adjacentPlotYields[plotType];
			local yieldParts = {};
			for _, yieldType in ipairs(entry.yieldOrder) do
				local yieldInfo = GameInfo.Yields[yieldType];
				local yieldIcon = "";
				if (yieldInfo and yieldInfo.IconString) then
					yieldIcon = yieldInfo.IconString;
				end
				table.insert(yieldParts, string.format("%+d%s", entry.yields[yieldType], yieldIcon));
			end
			yieldString = yieldString .. "[NEWLINE]" .. GetPlotTypeName(plotType) .. ": " .. table.concat(yieldParts, " ");
		end
	end
	
	if (iFinderGold > 0) then
		if (bFirstFinder) then
			yieldString = yieldString .. Locale.ConvertTextKey("TXT_KEY_POP_NATURAL_WONDER_FIRST_FOUND_GOLD", iFinderGold);
		else
			yieldString = yieldString .. Locale.ConvertTextKey("TXT_KEY_POP_NATURAL_WONDER_SUBSEQUENT_FOUND_GOLD", iFinderGold);
		end
	end

	--if (info.Help~= 0 ) then
		--yieldString = yieldString .."[NEWLINE]".. Locale.ConvertTextKey(info.Help);
	--end
	
	Controls.DescriptionLabel:SetText(yieldString);	

	-- 根据文本实际高度重新调整弹窗尺寸，使新增内容完整显示且界面大小合�?
	-- 注意：QueuePopup 之前 Label 尚未完成布局，GetSizeY() 可能�?0 或旧值，
	-- 因此先尝试一次，真正的自适应尺寸在弹窗显示后的更新帧中完成�?
	m_iResizeTicks = 0;
	m_bResizePending = true;
	ResizePopupToFitContent();

	UIManager:QueuePopup( ContextPtr, PopupPriority.NaturalWonderPopup );
end
Events.SerialEventGameMessagePopup.Add( OnPopup );

-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
function SetIcon(x, y)
	local pNaturalWonderPlot = Map.GetPlot(x, y);
	local feature = pNaturalWonderPlot:GetFeatureType();
	--print(feature);
	local info = GameInfo.Features[feature];
	if(info.NaturalWonder or info.PseudoNaturalWonder)then
		IconHookup(info.PortraitIndex, 128, info.IconAtlas, Controls.Icon);
		Controls.WonderLabel:LocalizeAndSetText(info.Description);
	end
end

----------------------------------------------------------------        
-- Input processing
----------------------------------------------------------------        

-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
function OnCloseButtonClicked ()
    UIManager:DequeuePopup( ContextPtr );
end
Controls.CloseButton:RegisterCallback( Mouse.eLClick, OnCloseButtonClicked );

-------------------------------------------------------------------------------
-------------------------------------------------------------------------------

function InputHandler( uiMsg, wParam, lParam )
    if uiMsg == KeyEvents.KeyDown then
        if wParam == Keys.VK_ESCAPE or wParam == Keys.VK_RETURN then
            OnCloseButtonClicked();
            return true;
        end
    end
end
ContextPtr:SetInputHandler( InputHandler );

-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
function ShowHideHandler( bIsHide, bInitState )

    if( not bInitState ) then
        if( not bIsHide ) then
        	UI.incTurnTimerSemaphore();
        	Events.SerialEventGameMessagePopupShown(m_PopupInfo);
        else
            UI.decTurnTimerSemaphore();
            Events.SerialEventGameMessagePopupProcessed.CallImmediate(ButtonPopupTypes.BUTTONPOPUP_NATURAL_WONDER_REWARD, 0);
        end
    end
end
ContextPtr:SetShowHideHandler( ShowHideHandler );

-------------------------------------------------------------------------------
-- 弹窗显示后等待布局完成，再按文本实际高度调整尺�?
-------------------------------------------------------------------------------
function OnUpdate( fDTime )
	if (m_bResizePending and not ContextPtr:IsHidden()) then
		m_iResizeTicks = m_iResizeTicks + 1;
		if ((ResizePopupToFitContent() and m_iResizeTicks >= 3) or m_iResizeTicks >= 30) then
			m_bResizePending = false;
		end
	end
end
ContextPtr:SetUpdate( OnUpdate );

----------------------------------------------------------------
-- 'Active' (local human) player has changed
----------------------------------------------------------------
Events.GameplaySetActivePlayer.Add(OnClose);
