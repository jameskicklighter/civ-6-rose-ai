-- ============================================================================
-- Rose AI: city-state war plans. The engine marks a city-state it would declare
-- war on (prepare for war) and plans city assaults against marked players, but
-- leaves the mark when our envoys there later rule the war out, so armies and
-- levies gather against a city-state it will not attack. From
-- PlayerTurnStartComplete, each turn: clears the mark where the engine's own war
-- score is 0. Reads only game state that is the same on every machine (no bridge,
-- no relay); keeps no saved state. AGENTS.md "Stale city-state war plans".
-- ============================================================================

local ROSE_VERBOSE_LOGS = RoseMod.VerboseLogs; -- set in Rose_AI_Core
local IsEligibleAIPlayer = RoseMod.IsEligibleAIPlayer;
local HasOperationAgainst = RoseMod.HasOperationAgainst;

-- The engine's city-state war score is 0 when we hold this many envoys there and
-- nobody holds more than ours plus the margin. An AI that favors the action (the
-- Iron Crown agenda) has no margin. Past the margin the score depends on what we
-- think of the suzerain, so the mark is left to the engine.
local WAR_PLAN_MIN_ENVOYS = 2;
local WAR_PLAN_RIVAL_MARGIN = 2;
local IRON_CROWN_AGENDA = "AGENDA_IRON_CROWN";

local tIronCrownLeaders = nil;
local function FavorsCityStateWar(iPlayerID)
	if tIronCrownLeaders == nil then
		local tLeaders = {};
		for row in GameInfo.HistoricalAgendas() do
			if row.AgendaType == IRON_CROWN_AGENDA then tLeaders[row.LeaderType] = true; end
		end
		tIronCrownLeaders = tLeaders;
	end
	local pConfig = PlayerConfigurations[iPlayerID];
	return pConfig ~= nil and tIronCrownLeaders[pConfig:GetLeaderTypeName()] == true;
end

-- Verbose: a line when a city-state's plan starts being cleared or is left to the
-- engine. Never read by a decision.
local tWarPlanState = {};
local function ReportWarPlan(pPlayer, iMinorID, sState, iEnvoys, iMost, iSuzerain)
	local sKey = pPlayer:GetID() .. ":" .. iMinorID;
	if tWarPlanState[sKey] == sState then return; end
	tWarPlanState[sKey] = sState;
	if sState == nil then return; end
	print("Rose AI: City-state war plan " .. sState .. " for player " .. pPlayer:GetID()
		.. " turn " .. Game.GetCurrentGameTurn()
		.. ": city-state " .. iMinorID
		.. " envoys " .. iEnvoys .. " most " .. iMost .. " suzerain " .. iSuzerain
		.. " operation " .. (HasOperationAgainst(pPlayer, iMinorID) and "yes" or "no"));
end

local function ClearStaleWarPlans(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if not IsEligibleAIPlayer(pPlayer) then return; end
	local pMilitaryAI = pPlayer:GetAi_Military();
	if pMilitaryAI == nil then return; end
	local pDiplomacy = pPlayer:GetDiplomacy();
	local iMargin = FavorsCityStateWar(iPlayerID) and 0 or WAR_PLAN_RIVAL_MARGIN;
	for _, pMinor in ipairs(PlayerManager.GetAliveMinors()) do
		local iMinorID = pMinor:GetID();
		local pInfluence = pMinor:GetInfluence();
		local iEnvoys = pInfluence ~= nil and pInfluence:GetTokensReceived(iPlayerID) or 0;
		local sState, iMost = nil, 0;
		if iEnvoys >= WAR_PLAN_MIN_ENVOYS and not pDiplomacy:IsAtWarWith(iMinorID) then
			iMost = pInfluence:GetMostTokensReceived();
			if iMost <= iEnvoys + iMargin then
				sState = "cleared";
				pMilitaryAI:PrepareForWarWith(iMinorID, false);
			else
				sState = "left to the engine";
			end
		end
		if ROSE_VERBOSE_LOGS then
			ReportWarPlan(pPlayer, iMinorID, sState, iEnvoys, iMost, sState ~= nil and pInfluence:GetSuzerain() or -1);
		end
	end
end

RoseMod.ClearStaleWarPlans = ClearStaleWarPlans;
