-- InGameAdjustments
-- Author: sman1975
-- DateCreated: 3/3/2020 1:04:15 PM
--------------------------------------------------------------

--	Function will check active player every turn - if AP is at war with any other major civ, checks if the war is PermaWar; if so, will randomly change PermaWar to non-PermaWar; chance varies by game speed so it will change more often in quicker speeds
function UnDoPermaWar( iPlayer )															-- Check to see if we should force peace on any perma-wars
	local pActivePlayer = Players[iPlayer]													-- Get pPlayer from player ID				
					
	if pActivePlayer:IsAlive() and (not pActivePlayer:IsMinorCiv())	and (not pActivePlayer:IsBarbarian()) then	-- If the active player is alive/not CS/not Barb, then...
		local pActiveTeam = Teams[iActiveTeam]												-- Get team pointer for active player

		for iLoopPlayer = 0, GameDefines.MAX_MAJOR_CIVS-1 do								-- Cycle through all major players
			if iPlayer ~= iLoopPlayer then													-- If the active player isn't loop player, then...
				local pLoopPlayer = Players[iLoopPlayer]									-- Set up loop player pointer

				if pLoopPlayer:IsAlive() then												-- If the loop player is alive, then...
					local iLoopTeam = pLoopPlayer:GetTeam()									-- Get loop player team ID; some methods need target team ID instead of loop player team pointer
					
					if pActiveTeam:IsAtWar(iLoopTeam) then									-- If active player team is at war with loop player team, then...								
					
						if pActiveTeam:IsPermanentWarPeace(iLoopTeam) then					-- If active player team is at permanent war/peace status with loop team, then..
								
							if math.random(1, 100) < g_iPermaWarChangeChance then			-- If random chance is less than PermaWar Change Chance, then...  (varies, according to game speed; quicker games, higher chance of change - so it will happen more often/quickly)										
								pActiveTeam:SetPermanentWarPeace(iLoopTeam, false)			-- Change permanance to NO/FALSE
																
								local sFadeString = "Peace now possible between " .. pActivePlayer:GetCivilizationShortDescription() .. " and " .. pLoopPlayer:GetCivilizationShortDescription()
								local sNotificationString = "Due to extraordinary clandestine negotiations between " .. pActivePlayer:GetCivilizationShortDescription() ..						
									" and " .. pLoopPlayer:GetCivilizationShortDescription() ..
									", it now looks possibile an armistice between these warring nations might eventually be found."
															
								SendNotification(4, sNotificationString, sFadeString, nil, -1, -1)	-- Issue Notification (blue spy icon, no camera reloc)
							end
						end
					end
				end
			end
		end
	end	
end
GameEvents.PlayerDoTurn.Add( UnDoPermaWar )



--	Function will check active player every turn - if AP is major, living AI civ, it will give a small chance for a "mother may I" mission (can be ANY legal mission); no gold cost or special notifications
function AIMotherMayIMission( iPlayer )															-- Check to see if we should force peace on any perma-wars
	local pActivePlayer = Players[iPlayer]													-- Get pPlayer from player ID				
					
	if (not pActivePlayer:IsAlive()) or (pActivePlayer:IsMinorCiv()) or (pActivePlayer:IsBarbarian()) or (pActivePlayer:IsHuman()) then	-- If player isn't alive AI major, then...
		return																				-- Return early
	end
	
	-- Get Target Player
	local iTargetPlayerID = GetTargetPlayer(pActivePlayer)									-- Determine Target Civ - Who do we hate the most?
	if iTargetPlayerID == -1 then 															-- If no valid civs to attack, exit early
		print("70. AIMotherMayIMission. Attacking AI Civ: " .. pActivePlayer:GetCivilizationShortDescription() .. "    No valid target player.   Exiting early...")
		return 
	end
	local pTargetPlayer = Players[iTargetPlayerID]
	
	-- Get Target City
	local pTargetCity = GetRandomCity(pActivePlayer, pTargetPlayer, true)					-- Arguments: pPlayer, pTargetPlayer, bIsCapitalOK (true)
	if not pTargetCity then 																-- If nil, no available cities (e.g. steal city and target civ has only capital?) - return early
		print("70. AIMotherMayIMission. Attacking AI Civ: " .. pActivePlayer:GetCivilizationShortDescription() .. "    No valid target city for target civ: " .. pTargetPlayer:GetCivilizationShortDescription() .. ".   Exiting early...")
		return 
	end
	
	-- Get Mission
	local tValidMissionTable = BuildMissionMenu(pActivePlayer, pTargetCity)					-- Get number of "valid" missions for this player against this city; function ignores ABORT and RECON; if any valid missions are discovered, size of table should be >1

	print("70. AIMotherMayIMission. Attacking AI Civ: " .. pActivePlayer:GetCivilizationShortDescription() .. "    Target Civ: " .. pTargetPlayer:GetCivilizationShortDescription() .. "    Target City: " .. pTargetCity:GetName() .. "    Num of Possible Missions: " .. #tValidMissionTable) 

	if #tValidMissionTable > 0 then															-- If there are any valid missions, then...
		local iProposedMission = tValidMissionTable[math.random(1, #tValidMissionTable)]	-- Mission could randomly be ANY valid missions available
		local iGameTurn = Game.GetGameTurn()												-- Get current game turn

		-- gAiMissionTable[iIndex][1] = attacking player ID    [2] = Is the mission open?  Will change to NO once the mission is completed    
		--	[3] = What turn was mission scheduled? [4] = What turn to warn?    [5] = What turn to execute?   [6] = What mission type will we launch?    
		--	[7] = Who is the target player(ID)?    [8] = Target City pointer   [9] = Placeholder element - used to store mission results after the mission - for future reference, 
		--	[10] = Mission Cost, [11]=International response, [12] = Is it a MotherMayI mission?   

		gAiMissionTable[#gAiMissionTable + 1] = { [1] = pActivePlayer:GetID(), [2] = YES, [3] = iGameTurn, [4] = -1, [5] = iGameTurn + 1, 
				[6] = iProposedMission, [7] = iTargetPlayerID, [8] = pTargetCity, [9] = "", [10] = 0, [11] = "", [12] = YES }

		--print("Scheduling a mission. Index: " .. iIndex .. "    Player: " .. pPlayer:GetID() .. "  on game turn: " .. iGameTurn .. "    warning turn: " .. iTurnToWarn .. "  planned turn: " .. iTurnToExecute .. "    target civ: " .. iTargetPlayerID ..  "    target city: " .. pTargetCity:GetName() .. "    iMissionNumber: " .. iMissionNumber .. "    iMissionCost: " .. iMissionCost)
		
	end
end
GameEvents.PlayerDoTurn.Add( AIMotherMayIMission )