-- ============================================================================
-- Rose AI: gameplay entry script. Registers the strategy condition callbacks,
-- includes the modules (ImportFiles, shared through the one global RoseMod)
-- and runs them from two hooks: PlayerTurnStarted (war and austerity latches,
-- victory pick, civic research check, policy repair, civic grant, pantheon and opener markers, verbose
-- pantheon watch) and PlayerTurnStartComplete (city-state war plans, Trader rebase, nuclear strike,
-- war director, verbose reports, naval superiority); the Trader diagnostic runs at both.
-- RoseBridgeRelay stores the host's bridge readings, RoseVictoryRelay the
-- victory pick's UI-only inputs. AGENTS.md
-- "Rose_AI_Gameplay.lua".
-- ============================================================================

print("Rose AI: Loading gameplay support script");

-- Forbidden conditions only: an unanswered check would allow a strategy. These
-- callbacks forbid until Rose_AI_Strategies fills tForbidStrategy, so a load
-- error in or before that module keeps the strategies off.
local tForbidStrategy = {};
local function RegisterForbidCallback(sName)
	GameEvents[sName].Add(function(iPlayerID, iThreshold)
		local fnForbid = tForbidStrategy[sName];
		if fnForbid == nil then return true; end
		return fnForbid(iPlayerID, iThreshold);
	end);
end
RegisterForbidCallback("RoseForbidStrategyAtWar");
RegisterForbidCallback("RoseForbidStrategyMilitaryRecovery");
RegisterForbidCallback("RoseForbidStrategyWarAdvantage");
RegisterForbidCallback("RoseForbidStrategyWarAdvantageNoPeace");
RegisterForbidCallback("RoseForbidStrategyMilitaryRecoveryPeace");
RegisterForbidCallback("RoseForbidStrategyAusterity");
RegisterForbidCallback("RoseForbidStrategyAusterityAtWar");
RegisterForbidCallback("RoseForbidStrategyAncientEra");
RegisterForbidCallback("RoseForbidStrategyClassicalEra");
RegisterForbidCallback("RoseForbidStrategyMedievalEra");
RegisterForbidCallback("RoseForbidStrategyRenaissanceEra");
RegisterForbidCallback("RoseForbidStrategyMedievalToIndustrial");
RegisterForbidCallback("RoseForbidStrategyReligiousEarly");
RegisterForbidCallback("RoseForbidStrategyReligiousHolySite");
RegisterForbidCallback("RoseForbidStrategySaladinHolySite");
RegisterForbidCallback("RoseForbidStrategyAvoidHolySitesEarly");
RegisterForbidCallback("RoseForbidStrategyScienceLeaderLate");
RegisterForbidCallback("RoseForbidStrategyCultureLeaderLate");
RegisterForbidCallback("RoseForbidStrategyGoldenClassical");
RegisterForbidCallback("RoseForbidStrategyGoldenMedieval");
RegisterForbidCallback("RoseForbidStrategyGoldenRenaissance");
RegisterForbidCallback("RoseForbidStrategyReligiousFounded");
RegisterForbidCallback("RoseForbidStrategyFaithNeutralClassical");
RegisterForbidCallback("RoseForbidStrategyFaithNeutralMedieval");
RegisterForbidCallback("RoseForbidStrategyLowReligionNeutral");
RegisterForbidCallback("RoseForbidStrategyReligiousFaithAncient");
RegisterForbidCallback("RoseForbidStrategyNonReligiousProphet");
RegisterForbidCallback("RoseForbidStrategyRapidExpansion");
RegisterForbidCallback("RoseForbidStrategyScienceVictory");
RegisterForbidCallback("RoseForbidStrategyCultureVictory");
RegisterForbidCallback("RoseForbidStrategyReligiousVictory");
RegisterForbidCallback("RoseForbidStrategyMilitaryVictory");
RegisterForbidCallback("RoseForbidStrategyDiplomaticVictory");
RegisterForbidCallback("RoseForbidStrategyScienceFocus");
RegisterForbidCallback("RoseForbidStrategyCultureFocus");

-- The one table the modules share; everything else stays local to its file.
-- Rose_AI_Strategies and Rose_AI_Victory fill tForbidStrategy once their
-- checks have loaded.
RoseMod = { ForbidStrategy = tForbidStrategy };
include("Rose_AI_Core");
include("Rose_AI_Civics");
include("Rose_AI_Choices");
include("Rose_AI_Strategies");
include("Rose_AI_Victory");
include("Rose_AI_Naval");
include("Rose_AI_Nuclear");
include("Rose_AI_Director");
include("Rose_AI_CityStates");
include("Rose_AI_Diagnostics");
include("Rose_AI_Traders");

local ROSE_VERBOSE_LOGS = RoseMod.VerboseLogs; -- set in Rose_AI_Core
local Guard = RoseMod.Guard;
local StoreBridgeRelay = RoseMod.StoreBridgeRelay;
local StoreVictoryRelay = RoseMod.StoreVictoryRelay;
local UpdateWarStrategyLatches = RoseMod.UpdateWarStrategyLatches;
local UpdateAusterityLatch = RoseMod.UpdateAusterityLatch;
local UpdateVictoryPick = RoseMod.UpdateVictoryPick;
local GrantCivicOrRepairPolicies = RoseMod.GrantCivicOrRepairPolicies;
local UpdatePantheonMarker = RoseMod.UpdatePantheonMarker;
local UpdateOpenerMarkers = RoseMod.UpdateOpenerMarkers;
local RunTraderDiagnostic = RoseMod.RunTraderDiagnostic;
local UpdateTraderRebase = RoseMod.UpdateTraderRebase;
local TryNuclearStrike = RoseMod.TryNuclearStrike;
local TryWarDirector = RoseMod.TryWarDirector;
local ClearStaleWarPlans = RoseMod.ClearStaleWarPlans;
local UpdateCityStateOperations = RoseMod.UpdateCityStateOperations;
local UpdateOperationProbe = RoseMod.UpdateOperationProbe;
local UpdatePantheonWatch = RoseMod.UpdatePantheonWatch;
local TryStartNavalSuperiority = RoseMod.TryStartNavalSuperiority;
local UpdateNavalFollowUp = RoseMod.UpdateNavalSuperiorityFollowUp;

-- Update latches and the victory pick (after the War Advantage latch it
-- reads), then grant at most one ready civic or repair dead policy cards, then
-- place or remove the pantheon and opener markers.
function OnPlayerTurnStarted(iPlayerID)
	Guard("War strategy latch update", UpdateWarStrategyLatches, iPlayerID);
	Guard("Austerity latch update", UpdateAusterityLatch, iPlayerID);
	Guard("Victory pick", UpdateVictoryPick, iPlayerID);
	Guard("Civic grant or policy repair", GrantCivicOrRepairPolicies, iPlayerID);
	Guard("Pantheon marker", UpdatePantheonMarker, iPlayerID);
	Guard("Opener markers", UpdateOpenerMarkers, iPlayerID);
	RunTraderDiagnostic(iPlayerID, "PlayerTurnStarted");
	if ROSE_VERBOSE_LOGS then
		Guard("Pantheon watch", UpdatePantheonWatch, iPlayerID);
	end
end

-- Firaxis' Nubia scenario starts scripted military operations from this hook.
-- Starting them inside PlayerTurnStarted can re-enter native AI initialization.
function OnPlayerTurnStartComplete(iPlayerID)
	RunTraderDiagnostic(iPlayerID, "PlayerTurnStartComplete");
	Guard("City-state war plans", ClearStaleWarPlans, iPlayerID);
	Guard("Trader rebase", UpdateTraderRebase, iPlayerID);
	Guard("Nuclear strike", TryNuclearStrike, iPlayerID);
	Guard("War director", TryWarDirector, iPlayerID);
	if ROSE_VERBOSE_LOGS then
		Guard("City-state operation report", UpdateCityStateOperations, iPlayerID);
		Guard("Operation probe", UpdateOperationProbe, iPlayerID);
		Guard("Naval superiority follow-up", UpdateNavalFollowUp, iPlayerID);
	end
	TryStartNavalSuperiority(iPlayerID);
end

-- The host's bridge readings, sent by Rose_AI_InGame.lua as a player operation
-- (EXECUTE_SCRIPT) that every machine processes; stored as player properties.
function OnBridgeRelay(iSender, kParams)
	Guard("Bridge relay", StoreBridgeRelay, iSender, kParams);
end

-- The host's victory pick inputs, sent apart from the bridge relay.
function OnVictoryRelay(iSender, kParams)
	Guard("Victory relay", StoreVictoryRelay, iSender, kParams);
end

GameEvents.PlayerTurnStarted.Add(OnPlayerTurnStarted);
GameEvents.PlayerTurnStartComplete.Add(OnPlayerTurnStartComplete);
GameEvents.RoseBridgeRelay.Add(OnBridgeRelay);
GameEvents.RoseVictoryRelay.Add(OnVictoryRelay);

print("Rose AI: Gameplay support script loaded");
