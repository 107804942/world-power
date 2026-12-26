-- Covert Operations Process_Mission_Results.lua     MAIN/TOP-LEVEL FUNCTION
-- Author: sman
-- DateCreated: 01/08/18 9:18:23 AM
--------------------------------------------------------------

-- ===============================================================================================
--		Globals


-- ===============================================================================================
--		includes


-- ===============================================================================================
--		Support Functions

function GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, bIsThisMotherMayIMission)	-- Determines if the covert mission was successful - returns YES/NO
	local iMissionResult = NO																-- Default result is mission failed	
	local pTargetPlayer = Players[pTargetCity:GetOwner()]
	local iAttackerEspionagePosture = CalculateEspionagePosture(pPlayer, pTargetCity)		-- Get the EP for the attacker in target city
	local iDefenderEspionagePosture = CalculateEspionagePosture(pTargetPlayer, pTargetCity)	-- Get the EP for the defender in target city
		
	-- New number represents the adjusted probabilty of mission success	
	local iAdjustmentLimit = g_MissionList[iMissionNumber][ML_MISSION_SUCCESS] - iDefenderEspionagePosture + iAttackerEspionagePosture	-- Basic chance of success, - Defense IP + Attack IP
	if iAdjustmentLimit < g_iMinimumMissionAdjustment then iAdjustmentLimit = g_iMinimumMissionAdjustment end	-- ensure there is at least some chance of success
	
	if not pPlayer:IsHuman() then															-- Adds better chance for success for AI attacker, based on game difficulty  (sman:20180210)
		iAdjustmentLimit = iAdjustmentLimit + ( (g_iHandicap - 3) * 2 )						-- For Prince and below, buff; King +2% chance success, Emp +4, Immortal +6, Diety +8
	end
	
	local iUpperBound = 100																	-- Normal chance for mission success test is limited at 100% at top of range
	if bIsThisMotherMayIMission == YES then													-- For MotherMayI missions, the upper bound is lower (more chance of success)
		iUpperBound = 75													
	end

	local iMissionChance = math.random(1, iUpperBound)
	if iMissionChance < iAdjustmentLimit then												-- Was Covert Mission successful?  Based on adjusted mission probability for the basic mission (g_MissionList[iMissionNumber][ML_MISSION_SUCCESS])
		iMissionResult = YES
	end				
	--print("Mission result: " .. iMissionResult .. "    Normal success percent: " .. g_MissionList[iMissionNumber][ML_MISSION_SUCCESS] .. "   attacker EP: " .. iAttackerEspionagePosture .. "    defender EP: " .. iDefenderEspionagePosture .. "    Final Adjustment Limit: " .. iAdjustmentLimit .. "    Mission Chance: " .. iMissionChance)
	return iMissionResult
end


function GetMissionResult(tMissionResultData, iMissionNumber, pPlayer, sAgentName, iAgentRank, currentEra, pTargetPlayer, pTargetCity, iSelectedBuildingID)	-- Function determines mission results
	--print("==> Inside GetMissionResult.  Mission: " .. g_MissionList[iMissionNumber][ML_MISSION_NAME] .. "    Mission Number: " .. iMissionNumber)
	local iOriginalMission = iMissionNumber													-- Save original mission in case of Mission Prevention
	local sTargetCityName = pTargetCity:GetName()											-- Saved name of the target city
	local NotificationType = -1																-- Set up defaults for the AddNotification function (nil)
	local NotificationUnit = nil															-- Most notification will display the Operative unit, but not always
	local NotificationStringFading = ""														-- Clear notification strings for later appending
	local NotificationStringLong = ""
	local NotificationX = pTargetCity:GetX()												-- Notification camera position will default to target city, not the attacking unit
	local NotificationY = pTargetCity:GetY()
	local MissionResult = NO																-- Ensure initial/default results are clear/negative
	local iAttackingOperatorLevel = iAgentRank or 1											-- Value for the level (1..3) of the operator launching an attack
	local sSpyRank = Locale.ConvertTextKey("TXT_KEY_SPY_RANK_" .. iAttackingOperatorLevel-1)	-- Text version of spy rank		
	local sReportTitle																		-- Strings for various report/notification popups				
	local sReconHeader
	local sReconReport
	local sReconSummary
	
	-- ==================================================================================	
	-- ======================		Mission Prevention		=========================
	-- If prevented, change iMissionNumber to 99 - "MISSION_PREVENTED" - trap at end of the next IF

	local iAdjustedEP = math.floor( CalculateEspionagePosture(pTargetPlayer, pTargetCity) / 2 ) -- What is half of the target city owner's EP?
	if iAdjustedEP > 25 then iAdjustedEP = 25 end											-- Max chance to prevent mission = 25%
	if (math.random(1, 100) < iAdjustedEP) and (tMissionResultData[12] == NO) then			-- If random # is < half the local owner's EP AND this is not a MotherMayI mission, then... 
		iMissionNumber = MISSION_PREVENTED													-- Mission was prevented before being launched!  Process like a normal mission below		
	end

	-- ==================================================================================	Individual Mission Effects		
	-- ======================		Mission: Conduct Recon		=========================
	if iMissionNumber == CONDUCT_RECON then													-- No tests for human player, as AI never calls this mission
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])	-- Get mission results; probably human only - AI shouldn't launch this mission				
		if MissionResult == YES then														-- Conduct Recon mission was successful			
			sReportTitle = Locale.ConvertTextKey("TXT_KEY_CO_L_001")
			sReconHeader, sReconReport, sReconSummary = ProcessReconMissionResults(sAgentName, iAgentRank, pTargetCity)	-- Get the results of the recon mission - even if it's a failure						
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_002", sTargetCityName)
			NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_003", sSpyRank, sAgentName, sTargetCityName, sReconSummary)
		else																				-- Recon mission failed; only notification actions are taken			
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_004", sTargetCityName)
			NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_005", sSpyRank, sAgentName, sTargetCityName)
		end

	-- ======================		Mission: Poison Wells (changed from Poison Water, sman:20180209)		=========================
	elseif iMissionNumber == POISON_WATER then																
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		if MissionResult == YES then														-- Poison mission was successful
			local popLoss = math.random(1, currentEra + 2)									-- Get population to be lost, influenced by Attacker civ's Era (higher losses in later Eras)
			local targetCityPop = pTargetCity:GetPopulation()								-- Get current target city pop			
			if popLoss >= targetCityPop then popLoss = targetCityPop - 1 end				-- Prevent pop from falling below 1			
			local newPop = targetCityPop - popLoss											-- Determine new poplation for target city			
			pTargetCity:SetPopulation(newPop, true)											-- Set target city's pop to the new (lower) number
			pTargetCity:SetFood(0)															-- Remove all extra food from city (sman:20180215)
																							
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_006", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for a successful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_007", sTargetCityName)
			else			
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_008", sSpyRank, sAgentName, sTargetCityName)
			end

			if popLoss == 0 then
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_009")
				MissionResult = INFEASIBLE
			else			
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_010", popLoss)
			end
		else																				-- Poison mission failed; only notification actions are taken
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_011", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for a successful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_012", sTargetCityName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_013", sSpyRank, sAgentName, sTargetCityName)
			end
		end

	-- ======================		Mission: Spread Rumors and Propaganda		===========================
	elseif (iMissionNumber == SPREAD_RUMORS) or (iMissionNumber == SPREAD_PROPAGANDA) then	
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		if MissionResult == YES then														-- Spread Rumors/Propaganda mission was successful
			local missionType = Locale.ConvertTextKey("TXT_KEY_CO_TERM_RUMORS")
			local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or Locale.ConvertTextKey("TXT_KEY_CO_TERM_ENEMY")
			local lowerRange = 10															-- Range for Rumors is 10..25
			local higherRange = 25					
			if iMissionNumber == SPREAD_PROPAGANDA then										-- Range for Propaganda is 5..66
				missionType = Locale.ConvertTextKey("TXT_KEY_CO_TERM_PROPAGANDA")
				lowerRange = 5
				higherRange = 66
			end
			
			local adjustmentCoefficient = math.random(lowerRange, higherRange)				-- Determine where in the range we set the random adjustment
			local oldCulture = pTargetPlayer:GetJONSCulture()								-- Get the existing Culture amount
			local newCulture = math.ceil( oldCulture * (adjustmentCoefficient/100) )		-- Determine new Culture amounts as the old amount * (adjustment / 100)
			if newCulture < 1 then newCulture = 1 end										-- Ensure Culture is always a positive, non-zero number
			local iCultureDelta = oldCulture - newCulture
			if iCultureDelta < 1 then iCultureDelta = 1 end
			pTargetPlayer:SetJONSCulture(newCulture)										-- Set the new, adjusted culture amount
				
			adjustmentCoefficient = math.random(lowerRange, higherRange)					-- Determine where in the range we set the random adjustment
			local oldGAPoints = pTargetPlayer:GetGoldenAgeProgressMeter()					-- Get the existing Culture amount
			local newGAPoints = math.ceil( oldGAPoints * (adjustmentCoefficient/100) )		-- Determine new Culture amounts as the old amount * (adjustment / 100)
			if newGAPoints < 1 then newGAPoints = 1 end										-- Ensure Culture is always a positive, non-zero number
			local iAGDelta = oldGAPoints - newGAPoints 
			if iAGDelta < 1 then iAGDelta = 1 end
			pTargetPlayer:SetGoldenAgeProgressMeter(newGAPoints)							-- Set the new, adjusted culture amount
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_014", missionType, targetAdjective)

			if not pPlayer:IsHuman() then 													-- Set the notification for a successful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_015", sTargetCityName, missionType, targetAdjective, iCultureDelta, iAGDelta)
			else	
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_016", sSpyRank, sAgentName, sTargetCityName, missionType, targetAdjective, iCultureDelta, iAGDelta)
			end
		else																				-- Poison mission failed; only notification actions are taken
			local missionType = Locale.ConvertTextKey("TXT_KEY_CO_TERM_RUMORS")
			if iMissionNumber == SPREAD_PROPAGANDA then missionType = Locale.ConvertTextKey("TXT_KEY_CO_TERM_PROPAGANDA") end
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_017", sTargetCityName, missionType)

			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_018", sTargetCityName, missionType)
			else																			-- Set notification for unsuccessful human player attack
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_019", sSpyRank, sAgentName, sTargetCityName, missionType)
			end
		end

	-- ======================		Mission: Sabotage Unit		===========================
	elseif iMissionNumber == SABOTAGE_UNIT then			
		local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or ""				-- Target city owner civ adjective
		local iLuckyUnitID = GetRandomUnit(pTargetCity)										-- Function returns unit ID of an enemy unit near the target city; -1 if none found
		local pLuckyUnit = pTargetPlayer:GetUnitByID(iLuckyUnitID)							-- Get lucky unit pointer
		local sLuckyUnitName = ""
		if not pLuckyUnit then																-- Set mission result to "no GP found" if can't build target unit pointer
			iLuckyUnitID = -1																-- Value means no unit found
			sLuckyUnitName = Locale.ConvertTextKey("TXT_KEY_CO_TERM_UNIT")
		else																				-- If pLuckyUnit isn't nil, then...
			sLuckyUnitName = pLuckyUnit:GetName() 											-- Get unit's name 
		end										
		
		--print("Unit name: " .. sLuckyUnitName .. "    ID: " .. iLuckyUnitID)
				
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results				
		
		if (MissionResult == YES) and (iLuckyUnitID > -1) then								-- Sabotage unit succeeded and there are units near the city
			tMissionResultData[8] = pLuckyUnit:GetUnitType()								-- Save pLuckyUnit type
			NotificationX = pLuckyUnit:GetX()												-- Change notification lookat to unit location, not target city
			NotificationY = pLuckyUnit:GetY()
			
			local sDamageReport = ""
			local iUnitCurrentDamage = pLuckyUnit:GetDamage()								-- Get current unit damage
			local iUnitNewDamage = math.random( (iAttackingOperatorLevel * 5 ), 75) + ( iAttackingOperatorLevel * 20 )	-- Damage range: L1 = (5..95), L3 = (15, 135)

			if (iUnitCurrentDamage + iUnitNewDamage) > pLuckyUnit:GetMaxHitPoints() then	-- If current + new damage > max HP for this unit, remove the unit
				iUnitDamage = pLuckyUnit:GetMaxHitPoints() + 1 
				sDamageReport = Locale.ConvertTextKey("TXT_KEY_CO_L_020")
				NotificationType = 2														-- "Unit Killed" notification	
				pLuckyUnit:Kill()															-- Remove the unit from the game
			else
				sDamageReport = Locale.ConvertTextKey("TXT_KEY_CO_L_021", iUnitNewDamage)
				pLuckyUnit:SetDamage(iUnitCurrentDamage + iUnitNewDamage)
			end

			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_022", targetAdjective, sLuckyUnitName, sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_023", sTargetCityName, targetAdjective, sLuckyUnitName)
			else		
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_024", sSpyRank, sAgentName, sTargetCityName, targetAdjective, sLuckyUnitName)
			end	
			NotificationStringLong = NotificationStringLong .. sDamageReport
			
		else		
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_025", sTargetCityName, sLuckyUnitName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_026", sTargetCityName, targetAdjective, sLuckyUnitName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_027", sSpyRank, sAgentName, sTargetCityName, targetAdjective, sLuckyUnitName)
			end

			if iLuckyUnitID == -1 then														-- If no units in vicinity, mission is infeasible
				MissionResult = INFEASIBLE
			end
		end
	
	-- ======================		Mission: Pillage Improvement		===================
	elseif iMissionNumber == PILLAGE_IMPROVEMENT then			
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		local pPlot = GetRandomImprovement(pTargetCity)										-- Update the plot pointer - get a random plot with an improvement or nil
		local improvementName = Locale.ConvertTextKey("TXT_KEY_CO_TERM_IMPROVEMENT")
		if not pPlot then																	-- No pPlot probably means no improvements in city; automatic fail
			MissionResult = NO 
		else
			improvementName = GetImprovementString(pPlot)									-- Get the name of the improvement on the plot
			if (not improvementName) or (improvementName == "") then improvementName = Locale.ConvertTextKey("TXT_KEY_CO_TERM_IMPROVEMENT") end
		end								
		
		if MissionResult == YES then														-- Pillage mission succeeded	
			pPlot:SetImprovementPillaged(true)												-- Set the plot status to pillaged
			NotificationX = pPlot:GetX()													-- Notification camera position will default to target city, not the attacking unit
			NotificationY = pPlot:GetY()
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_028")
			if not pPlayer:IsHuman() then 													-- Set the notification for a successful AI attack; change Notification type from human attacks
				NotificationType = 5														-- This is the Red Spy icon				
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_029", sTargetCityName, improvementName)
			else				
				NotificationType = 4														-- This is the Blue Spy icon		
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_030", sSpyRank, sAgentName, sTargetCityName, improvementName)
			end						
		else																				-- Poison mission failed; only notification actions are taken
			if not pPlayer:IsHuman() then								 					-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationType = 4														-- This is the Blue Spy icon	
			else
				NotificationType = 5														-- This is the Red Spy icon				
			end
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_031", sTargetCityName, improvementName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_032", sTargetCityName)
			else		
				if pPlot then 
					NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_033", sSpyRank, sAgentName, sTargetCityName, improvementName)
				else
					NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_034", sSpyRank, sAgentName, sTargetCityName)
					MissionResult = INFEASIBLE
				end
			end
		end

	-- ======================		Mission: Assassinate Great Person		===================
	elseif iMissionNumber == ASSASSINATE_GREAT_PERSON then	
		local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or ""				-- Target city owner civ adjective
		local iLuckyGreatPersonID = GetRandomGreatPerson(pTargetCity)						-- Function returns unit ID of an enemy great person near the target city; -1 if none found
		local pGreatPerson = nil															-- GP unit pointer, default to nil

		if iLuckyGreatPersonID ~= -1 then													-- If GP unitID is not -1 (no GP found), then...
			pGreatPerson = pTargetPlayer:GetUnitByID(iLuckyGreatPersonID)					-- Get Great Person unit pointer
			if not pGreatPerson then iLuckyGreatPersonID = -1 end							-- Ensure mission result is set to "no GP found" if can't build target unit pointer
		end
		
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results				
		if (MissionResult == YES) and (iLuckyGreatPersonID > -1) then						-- Assassinate GP mission succeeded	and there are GP's near the city
			
			tMissionResultData[8] = pGreatPerson:GetUnitType()								-- Save pGreatPerson type
			NotificationX = pGreatPerson:GetX()												-- Change notification lookat to unit location, not target city
			NotificationY = pGreatPerson:GetY()
			
			sGreatPersonName = pGreatPerson:GetName() or Locale.ConvertTextKey("TXT_KEY_CO_TERM_UNKNOWN_NAME")
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_035", targetAdjective, sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_036", sTargetCityName, targetAdjective, sGreatPersonName)
			else		
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_037", sSpyRank, sAgentName, sTargetCityName, targetAdjective, sGreatPersonName)
			end			
			NotificationType = 2															-- "Unit Killed" notification		
			pGreatPerson:Kill()																-- Remove the unit from the game
		else		
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_038", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_039", targetAdjective, sTargetCityName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_040", sSpyRank, sAgentName, targetAdjective, sTargetCityName)
			end

			if iLuckyGreatPersonID < 0 then													-- If no GPs, adjust the message (sman:20180217)
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_041")
				MissionResult = INFEASIBLE
			end

		end
		
	-- ======================		Mission: Sabotage Production		===================
	elseif iMissionNumber == SABOTAGE_PRODUCTION then	
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		if MissionResult == YES then														-- Sabotage Production mission succeeded				
			local buildingProduced =pTargetCity:GetProductionBuilding() or -1				-- Returns the building type ID
			local projectProduced = pTargetCity:GetProductionProject() or -1				-- Returns?
			local unitProduced = pTargetCity:GetProductionUnit() or -1						-- Returns the unit ID
			
			if buildingProduced ~= -1 then													-- City is producing a building; buildingProduced = building type
				local hammersInvested = pTargetCity:GetProduction()							-- How much production already completed?
				local newHammers															-- How many hammers to remove?			
				local buildingType = Locale.ConvertTextKey(GameInfo.Buildings[buildingProduced].Description) or Locale.ConvertTextKey("TXT_KEY_CO_TERM_BUILDING")

				local iMaxGlobInst = GameInfo.BuildingClasses[GameInfo.Buildings[buildingProduced].BuildingClass].MaxGlobalInstances or 0	-- Change: attempt to resolve too many nil value errors in testing (sman:20180215)
				local iMaxPlayInst = GameInfo.BuildingClasses[GameInfo.Buildings[buildingProduced].BuildingClass].MaxPlayerInstances or 0	-- Change: attempt to resolve too many nil value errors in testing (sman:20180215)

				--print("Building produced: " .. buildingType .. "    ID: " .. buildingProduced .. "    iMaxGlobInst: " .. iMaxGlobInst .. "    iMaxPlayInst: " .. iMaxPlayInst)

				if iMaxGlobInst == 1 then													-- World Wonder
					newHammers = math.ceil( hammersInvested * (math.random(10, 33) / 100) )	-- How many hammers to remove?
				elseif iMaxPlayInst == 1 then												-- National Wonder
					newHammers = math.ceil( hammersInvested * (math.random(25, 50) / 100) )	-- How many hammers to remove?
				else																		-- Normal building
					newHammers = math.ceil( hammersInvested * (math.random(50, 90) / 100) )	-- How many hammers to remove?
				end
				pTargetCity:ChangeProduction(-newHammers)									-- Remove the hammers 

				NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_042", buildingType, sTargetCityName)
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_043", sSpyRank, sAgentName, buildingType, sTargetCityName, newHammers)

			elseif projectProduced ~= -1 then												-- City is producing a project; projectProduced = project type
				local hammersInvested = pTargetCity:GetProduction()							-- How much production already completed?
				local newHammers = math.ceil( hammersInvested * (math.random(25, 50) / 100) )	-- How many hammers to remove?
				local projectType = Locale.ConvertTextKey(GameInfo.Projects[projectProduced].Description) or Locale.ConvertTextKey("TXT_KEY_CO_TERM_PROJECT")
				
				pTargetCity:ChangeProduction(-newHammers)									-- Remove the hammers 

				NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_042", projectType, sTargetCityName)
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_043", sSpyRank, sAgentName, projectType, sTargetCityName, newHammers)

			elseif unitProduced ~= -1 then													-- City is producing a unit; unitProduced = unit type
				local unitType = Locale.ConvertTextKey(GameInfo.Units[unitProduced].Description) or Locale.ConvertTextKey("TXT_KEY_CO_TERM_UNIT")
				
				pTargetCity:SetProduction(1)												-- Set production to 1
				NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_042", unitType, sTargetCityName)
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_044", sSpyRank, sAgentName, sTargetCityName, unitType)
			else																			-- City producing something that cannot be sabotaged
				NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_045", sTargetCityName)
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_046", sSpyRank, sAgentName, sTargetCityName)
				tMissionResultData[2] = NotificationStringFading							-- If no valid target, exit early; different result from failing to sabotage...
				tMissionResultData[3] = NotificationStringLong								-- Populate results table
				tMissionResultData[6] = NotificationX
				tMissionResultData[7] = NotificationY
				tMissionResultData[8] = MissionResult
				return																		-- Exit early
			end							
		else																				-- Poison mission failed; only notification actions are taken						
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_047", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_048", sTargetCityName)
			else		
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_049", sSpyRank, sAgentName, sTargetCityName)
			end
		end

	-- ======================		Mission: Steal Gold		===================
	elseif iMissionNumber == STEAL_GOLD then
		local upperRange = 10																-- Default max gold to steal is 10 (or 10%)
		if pTargetCity:IsCapital() then														-- City is capital, so higher amount of gold is possible to steal
			upperRange = 25																	-- For the captial the upper max to steal is 25% of all a civ's gold
		end
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		if MissionResult == YES then														-- Steal Gold mission succeeded			
			local targetGold = pTargetPlayer:GetGold()										-- Get total gold target civ has on hand
			local stolenAmount = math.ceil( targetGold * (math.random(1, upperRange) / 100) )	-- Determines how much gold was stolen, based on if city is capital or not
			targetGold = targetGold - stolenAmount											-- Determine new gold amount
			if stolenAmount < 1 then stolenAmount = 1 end									-- Ensure it's now lower than 1 gold piece
			pTargetPlayer:SetGold(targetGold)												-- Set gold amount at new level
			pPlayer:ChangeGold(stolenAmount)												-- Adds the stolen gold amount to your treasury

			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_050", sTargetCityName, stolenAmount)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_051", sTargetCityName, stolenAmount)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_052", sSpyRank, sAgentName, sTargetCityName, stolenAmount)
			end
		else			
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_053", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_054", sTargetCityName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_055", sSpyRank, sAgentName, sTargetCityName)
			end
		end

	-- ======================		Mission: Spread Plague		===================
	elseif iMissionNumber == SPREAD_PLAGUE then			
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		if MissionResult == YES then														-- Spread Plague mission succeeded			
			local popLoss = math.random(1, currentEra + 2)									-- Get population to be lost, influenced by attacker's Era (higher losses in later Eras)
			local targetCityPop = math.floor(pTargetCity:GetPopulation())					-- Get current target city pop			
			local tradePartnerImpact = NO													-- Tracks if any trade partner cities were hit with plague as well
			if popLoss >= targetCityPop then popLoss = targetCityPop - 1 end				-- Prevent pop from falling below 1			
			local newPop = targetCityPop - popLoss											-- Determine new poplation for target city			
			pTargetCity:SetPopulation(newPop, true)											-- Set target city's pop to the new (lower) number			
			pTargetCity:SetFood(0)															-- Remove all extra food from city (sman:20180215)

			local targetTrade = pTargetPlayer:GetTradeRoutes()								-- Check if trade partners hit with plague
			for i,v in ipairs(targetTrade) do												-- Scroll through all trade routes for the target player
				if v.FromCity:GetID() == pTargetCity:GetID() then							-- if the trade route originates in target city, then...
					if math.random(1, 100) < 50 then										-- 50:50 chance the city will be hit or not
						if v.ToCity:GetPopulation() >= 2 then								-- if impacted city pop is 2 or more, reduce population, set impact flag to yes
							v.ToCity:ChangePopulation(-1, true)								-- Actually reduce the pop
							tradePartnerImpact = YES										-- Set impact flag on
						end
					end					
				end
				if v.ToCity:GetID() == pTargetCity:GetID() then								-- if the trade route terminates in target city, then...
					if math.random(1, 100) < 50 then										-- 50:50 chance the city will be hit or not
						if v.FromCity:GetPopulation() >= 2 then								-- if impacted city pop is 2 or more, reduce population, set impact flag to yes
							v.FromCity:ChangePopulation(-1, true)							-- Actually reduce the pop
							tradePartnerImpact = YES										-- Set impact flag on
						end
					end					
				end
			end
						
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_056", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_057", sTargetCityName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_058", sSpyRank, sAgentName, sTargetCityName)
			end

			if popLoss == 0 then
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_009")
			else			
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_010", popLoss)
			end

			if tradePartnerImpact == YES then
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_059")
			end
		else																				-- Poison mission failed; only notification actions are taken
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_060", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_061", sTargetCityName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_062", sSpyRank, sAgentName, sTargetCityName)
			end
		end

	-- ======================		Mission: Destroy (normal) Building		===================
	elseif iMissionNumber == DESTROY_BUILDING then					
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		
		if MissionResult == YES then														-- Destroy Building mission succeeded				
			if iSelectedBuildingID < 0 then													-- If the selected building ID is "Random Building", then...
				iSelectedBuildingID = GetRandomBuilding(pTargetCity)						-- Returns a random building in city instance sent as argument; non-national and non-world wonder buildings returned	
			end
						
			if iSelectedBuildingID > -1 then												-- If a valid normal building was selected, then...
				local buildingName = Locale.ConvertTextKey(GameInfo.Buildings[iSelectedBuildingID].Description) or Locale.ConvertTextKey("TXT_KEY_CO_TERM_BUILDING")

				pTargetCity:SetNumRealBuilding(iSelectedBuildingID, 0)						-- Removes building type from city			
				NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_063", buildingName, sTargetCityName)

				if not pPlayer:IsHuman() then 												-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
					NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_064", sTargetCityName, buildingName)
				else
					NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_065", sSpyRank, sAgentName, sTargetCityName, buildingName)
				end
			end
		end
		
		if MissionResult ~= YES	or iSelectedBuildingID < 0 then								-- Destroy Building failed or no normal buildings to destroy; only notification actions are taken			
			MissionResult = NO																-- Ensure a neutral or worse result is posted
			if iSelectedBuildingID < 0 then													-- No buildings to destroy, so change result to infeasible
				MissionResult = INFEASIBLE
			end

			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_066", sTargetCityName)
			local sBuildingName = Locale.ConvertTextKey(GameInfo.Buildings[iSelectedBuildingID].Description) or Locale.ConvertTextKey("TXT_KEY_CO_TERM_BUILDING")
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_067", sTargetCityName, sBuildingName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_068", sSpyRank, sAgentName, sTargetCityName, sBuildingName)
			end
		end

	-- ======================		Mission: Recruit Partisans		===================
	elseif iMissionNumber == RECRUIT_PARTISANS then
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		local numUnitsSpawned = -1															-- Defaults to a nil/negative result
		local spawnUnitType = -1															-- Defaults to a nil/negative result
	
		if MissionResult == YES then														-- Recruit Partisans mission succeeded	
			local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or ""			-- Target city owner civ adjective
									
			numUnitsSpawned, spawnUnitType = SpawnRebelUnits(pTargetCity, BARBARIAN_PLAYER)  -- Function generates number of units based on CurrentEra-3 near target city; arg 3 is playerID of units to spawn
			if numUnitsSpawned > 0 then
				local unitName = Locale.ConvertTextKey(GameInfo.Units[spawnUnitType].Description)	-- Get the spawned unit's description (name)
				local unitDescriptor = "unit"												-- Is it a 'unit' or 'units' depending on how many spawned - makes the grammar better in the Notification
				if numUnitsSpawned > 1 then unitDescriptor = "units" end

				NotificationType = 3														-- "Rebels Apprear" notification
				tMissionResultData[8] = spawnUnitType										-- unitID type
				NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_069", targetAdjective, sTargetCityName)

				if not pPlayer:IsHuman() then 												-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
					NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_070", sTargetCityName, targetAdjective, numUnitsSpawned, unitName)
				else
					NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_071", sSpyRank, sAgentName, sTargetCityName, targetAdjective, numUnitsSpawned, unitName)
				end
			end
		end
		
		if MissionResult ~= YES	or numUnitsSpawned < 1 then
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_072", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_073", sTargetCityName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_074", sSpyRank, sAgentName, sTargetCityName)
			end
		end

	-- ======================		Mission: Cause Resistance		===================
	elseif iMissionNumber == CAUSE_RESISTANCE then
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or ""				-- Target city owner civ adjective
		if MissionResult == YES then														-- Cause Resistance mission succeeded				
			local resistanceDuration = math.random(3, 9)									-- Determine the number of turns the city will enter resistance (adding 1 since city loses 1 resist when turn starts - since AI attackes between turns, this is always 1 turn off)
			local taretCityPop = pTargetCity:GetPopulation()
			if resistanceDuration > taretCityPop then resistanceDuration = taretCityPop end			
			pTargetCity:ChangeResistanceTurns(resistanceDuration)			
						
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_075", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_076", targetAdjective, sTargetCityName)
			else		
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_077", sSpyRank, sAgentName, targetAdjective, sTargetCityName)
			end
		else		
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_078", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_079", targetAdjective, sTargetCityName)
			else
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_080", sSpyRank, sAgentName, targetAdjective, sTargetCityName)
			end
		end

	-- ======================		Mission: Cause Anarchy		===================
	elseif iMissionNumber == CAUSE_ANARCHY then
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or ""				-- Target city owner civ adjective			
		if MissionResult == YES then														-- Cause Anarchy mission succeeded				
			local anarchyDuration = math.random(1, 3)										-- Determine the number of turns the target civ will enter anarchy (no gold income, science, or production)
			if pTargetPlayer:IsAnarchy() then												-- If civ is already in anarchy, this will add anarchyDuration turns
				pTargetPlayer:ChangeAnarchyNumTurns(anarchyDuration)
			else																			-- If not already in anarchy, will set anarchy on for anarchyDuration turns
				pTargetPlayer:SetAnarchyNumTurns(anarchyDuration)
			end			
						
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_081", targetAdjective)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_082", targetAdjective)
			else	
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_083", sSpyRank, sAgentName, targetAdjective)
			end
		else					
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_084", targetAdjective)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_085", targetAdjective)
			else			
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_086", sSpyRank, sAgentName, targetAdjective)
			end
		end



-- ======================		Mission: Nuclear Suitcase		===================
	elseif iMissionNumber == NUKE_SUITCASE then
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		local attackerAdjective = pPlayer:GetCivilizationAdjective() or ""					-- Attacking civ adjective
		local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or ""				-- Target city owner civ adjective
		if MissionResult == YES then														-- Nuke Suitcase mission succeeded				
			local iLossPercent = 25															-- Manage population loss from attack
			local bIsFalloutShelter = false
			if pTargetCity:GetNumBuilding(BUILDING_BOMB_SHELTER) > 0 then					-- Does this city have this building?
				--print("City " .. pTargetCity:GetName() .. " has a bomb shelter")			-- If so, lower damage stats
				iLossPercent = 10
				bIsFalloutShelter = true			
			end
			
			local iCityDamage = math.random(50, 125)										-- Set city damage
			if bIsFalloutShelter then iCityDamage = math.random(25, 75) end
			pTargetCity:ChangeDamage(iCityDamage)

			local iTargetCityPop = pTargetCity:GetPopulation()								-- Get current target city pop
			local iMaxPopLoss = math.floor(iTargetCityPop * (iLossPercent/100))	+ 1		
			local iPopLoss = math.random(1, iMaxPopLoss)									-- Get population to be lost, influenced by Attacker civ's Era (higher losses in later Eras)
			pTargetCity:SetPopulation(iTargetCityPop - iPopLoss, true)						-- Set target city's pop to the new (lower) number
			
			local iNumTilesDamaged, iNumUnitsKilled = SetNukeSuitcaseDamage(pTargetCity, bIsFalloutShelter)	-- Function returns # of tiles with fallout, can be 0
						
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_087", sTargetCityName)

			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_088", targetAdjective, sTargetCityName)
			else	
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_089", sSpyRank, sAgentName, targetAdjective, sTargetCityName)
			end

			if iPopLoss > 0 then
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_090", iPopLoss)
			end
			if iNumUnitsKilled > 0 then
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_091", iNumUnitsKilled)
			end			
			if iNumTilesDamaged >0 then
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_092", iNumTilesDamaged)
			end

		else		
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_093", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_094", sTargetCityName)
			else			
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_095", sSpyRank, sAgentName, sTargetCityName)
			end
		end
			
	-- ======================		Mission: Steal City		===================
	elseif iMissionNumber == STEAL_CITY then
		MissionResult = GetMissionOutcome(iMissionNumber, pPlayer, pTargetCity, tMissionResultData[12])				-- Get mission results
		local attackerAdjective = pPlayer:GetCivilizationAdjective() or ""					-- Attacking civ adjective
		local targetAdjective = pTargetPlayer:GetCivilizationAdjective() or ""				-- Target city owner civ adjective
		if MissionResult == YES then														-- Steal City mission succeeded				
			local numUnitsSpawned, spawnUnitType = SpawnRebelUnits(pTargetCity, pTargetPlayer:GetID())  -- Function generates number of units based on target civ's CurrentEra - 3 near target city						
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_096", targetAdjective, sTargetCityName, attackerAdjective)

			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_097", targetAdjective, sTargetCityName, attackerAdjective)
			else	
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_098", sSpyRank, sAgentName, targetAdjective, sTargetCityName, attackerAdjective)
			end

			if numUnitsSpawned > 0 then
				local unitName = Locale.ConvertTextKey(GameInfo.Units[spawnUnitType].Description)	-- Get the spawned unit's description (name)
				NotificationStringLong = NotificationStringLong .. Locale.ConvertTextKey("TXT_KEY_CO_L_099", unitName)
			end

			pPlayer:AcquireCity(pTargetCity, true, false)									-- pPlayer acquires target city, 2nd arg=Conquest, 3rd arg=Trade); move to hear, as after transfer pTargetCity instance disappears
		else		
			NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_100", sTargetCityName)
			if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_101", sTargetCityName, targetAdjective)
			else			
				NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_102", sSpyRank, sAgentName, sTargetCityName, targetAdjective)
			end
		end
	-- ======================		Mission: Abort Mission		===================
	elseif iMissionNumber == ABORT_MISSION then												-- Abort Mission - always available selection		
		return																				-- Exit early - no notifications since nothing happened...
	
		
	-- ======================		Mission: Mission Prevented		===================
	elseif iMissionNumber == MISSION_PREVENTED then											-- Mission Prevented - when iMissionNumber is changed above
		NotificationStringFading = Locale.ConvertTextKey("TXT_KEY_CO_L_103", sTargetCityName)
		
		if not pPlayer:IsHuman() then 													-- Set the notification for an unsuccessful AI attack; change Notification type from human attacks
			NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_104", sTargetCityName, g_MissionList[iOriginalMission][ML_MISSION_NAME])
		else			
			NotificationStringLong = Locale.ConvertTextKey("TXT_KEY_CO_L_105", sSpyRank, sAgentName, sTargetCityName, g_MissionList[iOriginalMission][ML_MISSION_NAME])
		end		
		MissionResult = PREVENTED	
	

	else
		print("Big error here ----  couldn't find a valid mission....")
		return
	end

	-- Set up the correct Notification type (either 4 or 5), unless a function above changed it.  NOTE: if both attacker & target are AI, mod usually won't display a notification			
	if NotificationType == -1 then																-- Notification type was not changed above, so change defaults
		if MissionResult == YES	then															-- Mission was successful, so...
			NotificationType = 4																-- Use the Blue Spy icon (we're assuming the human player is attacker)
			if not pPlayer:IsHuman() then								 						-- If the attacker is AI, then...    (pPlayer=attacker)
				NotificationType = 5															-- Use the Red Spy icon	(human player is target)			
			end
		else																					-- If mission failed, then....
			NotificationType = 5																-- Use the Red Spy icon	(human player is attacker)			
			if not pPlayer:IsHuman() then								 						-- If the attacker is AI, then...
				NotificationType = 4															-- Use the Blue Spy icon (human player is target)			
			end
		end	
	end
	tMissionResultData[1] = NotificationType												-- Built return table data
	tMissionResultData[2] = NotificationStringFading
	tMissionResultData[3] = NotificationStringLong	
	tMissionResultData[5] = MissionResult
	tMissionResultData[7] = sReconReport
	tMissionResultData[9] = NotificationX
	tMissionResultData[10] = NotificationY
	
	UpdateMissionStats(iOriginalMission, MissionResult)										-- Update mission stats - total, successful, and prevented (unsuccessful is calculable)

end

-- ========================================================================================
--	Process Human Player Covert Missions:  Only arrive here by way of DisplayCOMenuPopup() in EO_Master_Process.lua
-- ========================================================================================

function ProcessMission (iMissionNumber, g_pSelectedCity, iSelectedBuildingID)				-- Function determines mission results - FOR THE HUMAN PLAYER!  
	--print("==> Inside ProcessMission.  Mission: " .. g_MissionList[iMissionNumber][ML_MISSION_NAME] .. "    Mission Number: " .. iMissionNumber)
	if iMissionNumber == ABORT_MISSION then return end										-- User selected "Abort Mission" - no need for further processing

	local pPlayer = Players[Game.GetActivePlayer()]											-- Get basic player, unit, plot data for processing; pPlayer is the "attacking" player
	local currentEra = pPlayer:GetCurrentEra()												-- Get Active (human) player's current level
		
	local pTargetCity = g_pSelectedCity														-- Get target city, based on location of attacking spy
	local sTargetCityName = pTargetCity:GetName()											-- Saved name of the target city
	local pTargetPlayer = Players[pTargetCity:GetOwner()]									-- Get current player
	local sTargetPlayerAdjective = pTargetPlayer:GetCivilizationAdjective()					-- Target player's short description, i.e. "China"
	local iTargetCityX = pTargetCity:GetX() or -1											-- Get X location for target city
	local iTargetCityY = pTargetCity:GetY() or -1											-- Get Y location for target city
	local iMissionCost = GetMissionCost(pPlayer, iMissionNumber, pTargetPlayer, pTargetCity)	-- Get exact mission cost now, in case of "steal city" 		


	local bSpyInCity, sSpyName, iSpyRank, sSpyMission, iSpyPercentComplete, iSpyTurnsLeft = SpyInCityCheck(pPlayer, pTargetCity)	-- Check to see if pPlayer has a spy in pTargetCity
	if not bSpyInCity then																	-- Should never reach here - have to have a spy to get to the popup menu, which calls this function
		sSpyName = "X"																		-- Give generic value, i.e. "Special Agent X" 
		iSpyRank = 1																		-- Give lowest rank = 1
	end

	local sSeparatorString = "[NEWLINE][NEWLINE]"											-- Default the separator between messages in Notification with newlines
	--local sSeparatorString = "  "															-- Default the separator between messages in Notification with spaces
	local iTopIcon = 1																		-- Gold icon, blue bg
	local sLineSeperator = "------------------------------------------------------------------------------"	-- Various settings to formate the report
	
	--print("SPY RANK INDEX: " .. g_SpyRankIndexValue[iAgentRank])	
	--print("Agent rank: " .. g_SpyRankIndexValue[iAgentRank] .. "   name: " .. sAgentName .. "    target: " .. sTargetCityName .. "    mission: " .. iMissionNumber)
	
					
	-- Mission results:		    Notify Type		FadeStr		Mission Result	Reaction	Msn	Success		Incident	Summary		UnitSpawnType,	Notify X,		Notify Y-- default values for mission results data table
	--							1				2			3				4			5				6			7			8				9				10
	local tMissionResultData = { 4,				"",			"",				"",			1,				1,			"",			-1,				iTargetCityX,	iTargetCityY }
	
	GetMissionResult(tMissionResultData, iMissionNumber, pPlayer, sSpyName, iSpyRank, currentEra, pTargetPlayer, pTargetCity, iSelectedBuildingID)	-- Get the results of this mission		
	
	--GetInternationalResponses(tMissionResultData, iMissionNumber, pPlayer, pTargetPlayer, pTargetCity, sSpyName, iSpyRank)		-- Get the international response
	ProcessMissionResponses(tMissionResultData, iMissionNumber, pPlayer, pTargetPlayer, pTargetCity, sSpyName, iSpyRank)		-- Get the target civ & international response
	
	local sLongMessage = tMissionResultData[3]												-- Add the "Mission Result" string to the Notification long message
	if tMissionResultData[4] ~= "" then sLongMessage = sLongMessage .. sSeparatorString .. tMissionResultData[4] end	-- Add the "Incident result" string to the Notification long message, if there is one
		
	SendNotification(tMissionResultData[1], sLongMessage, tMissionResultData[2], tMissionResultData[8], tMissionResultData[9], tMissionResultData[10])
	
	-- ===================================================================================================================================================
	--		Process Mission Results Popup Data
			
	if (tMissionResultData[5] ~= YES) then													-- Mission failed/infeasible ([5] is mission result), display popup
		iTopIcon = 3																		-- Red icon, blue bg		
		sReportTitle = Locale.ConvertTextKey("TXT_KEY_CO_L_106", g_MissionList[iMissionNumber][ML_MISSION_NAME])
		sReconHeader = Locale.ConvertTextKey("TXT_KEY_CO_L_108", sTargetCityName, sSpyName)
		sReconReport = sLineSeperator .. sSeparatorString .. Locale.ConvertTextKey("TXT_KEY_CO_L_107") .. sSeparatorString .. sLineSeperator .. sSeparatorString .. tMissionResultData[3] .. sSeparatorString .. sLineSeperator .. sSeparatorString .. tMissionResultData[4]
	else																					-- Mission succeeded.  If mission was "Recon" popup alread		
		if iMissionNumber == CONDUCT_RECON then												-- If mission isn't recon, generate a new title/header
			sReportTitle = Locale.ConvertTextKey("TXT_KEY_CO_L_001")
			sReconHeader = Locale.ConvertTextKey("TXT_KEY_CO_L_109", sTargetCityName)
			if (not pTargetPlayer:IsMinorCiv()) and (not pTargetPlayer:IsBarbarian()) then	-- If target civ isn't city state and not barb, then...
				sReconHeader = Locale.ConvertTextKey("TXT_KEY_CO_L_110", sTargetCityName, sTargetPlayerAdjective)
			end
			sReconReport = sLineSeperator .. "[NEWLINE]" .. tMissionResultData[7] .. sSeparatorString .. sLineSeperator .. sSeparatorString .. tMissionResultData[4]

		else
			sReportTitle = Locale.ConvertTextKey("TXT_KEY_CO_L_106", g_MissionList[iMissionNumber][ML_MISSION_NAME])
			sReconHeader = Locale.ConvertTextKey("TXT_KEY_CO_L_111", sTargetCityName, sSpyName)
			sReconReport = sLineSeperator .. sSeparatorString .. tMissionResultData[3] .. sSeparatorString .. sLineSeperator .. sSeparatorString .. tMissionResultData[4]			
						
		end		
	end
	
	ProcessReconPopup(sReportTitle, sReconHeader, sReconReport, iTopIcon)					-- Display Recon Report popup
		
	local iAttackingPlayerGold = pPlayer:GetGold()											-- Process mission costs; get attacking civ total gold on hand			
	--print("GOH: " .. iAttackingPlayerGold .. "    mission cost: " .. iMissionCost)
	iAttackingPlayerGold = iAttackingPlayerGold - iMissionCost								-- Get attacking civ gold on hand
	if iAttackingPlayerGold < 0 then iAttackingPlayerGold = 0 end							-- If attacking civ gold is LT 0, set at 0 (cannot allow a negative number)
	iAttackingPlayerGold = pPlayer:SetGold(iAttackingPlayerGold)							-- Set attacking civ total gold to previous amount less mission cost
	--print("New GOH: " .. iAttackingPlayerGold)

	g_bHumanAbleToLaunch = false															-- Set able to launch flag to false; mission complete
					
end
