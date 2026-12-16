-- ****************************************
-- 未来时代精英（幽灵除外）
-- ****************************************	
function IsHugeUnit(pUnit)

if pUnit:GetUnitType()==GameInfoTypes["UNIT_GHOST"] then
return false
end

if pUnit:GetUnitType()~=GameInfoTypes["UNIT_GHOST"]
and GameInfo.Units[pUnit:GetUnitType()].HurryCostModifier == -1
and GameInfo.Units[pUnit:GetUnitType()].ProjectPrereq ~= nil  
and GameInfo.UnitClasses[GameInfo.Units[pUnit:GetUnitType()].Class].MaxPlayerInstances ==1
and GameInfo.Eras[GameInfo.Technologies[GameInfo.Units[pUnit:GetUnitType()].PrereqTech].Era].ID == GameInfoTypes.ERA_FUTURE 
then
return true
end

return false
end



function IsEverEliteUnit(Unit)
    local elite =0
    local HurryCostMod =GameInfo.Units[Unit:GetUnitType()].HurryCostModifier
	local Project =GameInfo.Units[Unit:GetUnitType()].ProjectPrereq
    if  HurryCostMod == -1 and Project ~= nil then
	elite =elite+1
	    end
	if 	Unit:IsHasPromotion(GameInfoTypes["PROMOTION_ELITE_UNIT"]) then 
	elite =elite+1
	    end
       if elite > 0 then
		return true
	else
		return false
	end
end