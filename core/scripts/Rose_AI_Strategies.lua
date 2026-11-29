-- ============================================================================
-- Rose AI: the war, austerity and era window strategy conditions and the
-- latches. Defines the seven RoseActiveStrategy* globals and fills the
-- RoseForbidStrategy* callbacks; latches are written only from
-- PlayerTurnStarted, the era windows keep no state. State:
-- ROSE_MILITARY_RECOVERY_LATCH, ROSE_WAR_ADVANTAGE_LATCH,
-- ROSE_WAR_ADVANTAGE_SINCE/_PRESS_TURN, ROSE_WAR_CAPTURE (written from
-- CityConquered, cleared at peace), ROSE_AUSTERITY_LATCH,
-- ROSE_AUSTERITY_NEG_TURNS/_POS_TURNS/_TURN. AGENTS.md "Dynamic war-strategy
-- conditions", "Austerity latch", "Era window strategies".
-- ============================================================================

local IsEligibleAIPlayer = RoseMod.IsEligibleAIPlayer;
local GetMajorsAtWar = RoseMod.GetMajorsAtWar;
local ReadOperationExists = RoseMod.ReadOperationExists;
local Guard = RoseMod.Guard;
local GetMilitaryStrength = RoseMod.GetMilitaryStrength;
local GetNetGoldIncome = RoseMod.GetNetGoldIncome;
local tForbidStrategy = RoseMod.ForbidStrategy;
local PlayerHasLeaderTrait = RoseMod.PlayerHasLeaderTrait;
local GetPlayerEraIndex = RoseMod.GetPlayerEraIndex;

-- ============================================================================
-- Dynamic major-war strategy conditions. "Call Lua Function" conditions call
-- the matching GameEvents callback with (player ID, threshold). The war
-- context is read fresh each time: strengths are relayed player properties, and
-- a Lua-side cache would differ on a machine that rejoined mid-turn.
-- ============================================================================

local tWarStrategyState = {};

local function GetMajorWarContext(iPlayerID)
	local pPlayer = Players[iPlayerID];
	local iWars = 0;
	local iEnemyStrength = 0;
	local iOurStrength, bStrengthValid = GetMilitaryStrength(pPlayer);
	if IsEligibleAIPlayer(pPlayer) then
		for _, pOther in ipairs(GetMajorsAtWar(pPlayer)) do
			iWars = iWars + 1;
			local iOtherStrength, bOtherStrengthValid =
				GetMilitaryStrength(pOther);
			iEnemyStrength = iEnemyStrength + iOtherStrength;
			bStrengthValid = bStrengthValid and bOtherStrengthValid;
		end
	end

	return iWars, iOurStrength, iEnemyStrength, bStrengthValid;
end

local function LogWarStrategyChange(
	iPlayerID, sStrategy, bActive, iWars, iOurStrength, iEnemyStrength,
	bStrengthValid)
	local sKey = tostring(iPlayerID) .. ":" .. sStrategy;
	if tWarStrategyState[sKey] == bActive then return; end
	tWarStrategyState[sKey] = bActive;
	print("Rose AI: War strategy " .. sStrategy
		.. " player " .. iPlayerID
		.. " active " .. tostring(bActive)
		.. " wars " .. iWars
		.. " strength " .. iOurStrength .. "/" .. iEnemyStrength
		.. " valid " .. tostring(bStrengthValid));
end

function RoseActiveStrategyAtWar(iPlayerID, iThreshold)
	local iWars, iOurStrength, iEnemyStrength, bStrengthValid =
		GetMajorWarContext(iPlayerID);
	local bActive = iWars > 0;
	LogWarStrategyChange(iPlayerID, "AT_WAR", bActive,
		iWars, iOurStrength, iEnemyStrength, bStrengthValid);
	return bActive;
end

-- ============================================================================
-- Strength latches: each strength strategy enters at its threshold and releases
-- at a looser band (a released strategy cannot return for 20 turns); the bands
-- do not overlap, so Recovery and Advantage are never both active. The latch is
-- a saved player property written only from PlayerTurnStarted; an invalid
-- strength reading leaves it unchanged. The entry values match the SQL
-- ThresholdValue columns. AGENTS.md "STRATEGY_ROSE_MILITARY_RECOVERY".
-- War Advantage also needs an attack under way: it enters only while an
-- operation of ours targets a major we are at war with (or did within the
-- grace turns), holds through the first ADVANTAGE_MIN_TURNS of its first entry
-- in a war, and after that only while such an operation runs, so an AI whose
-- attack ended or was beaten off can make peace. Its peace block (a separate
-- strategy) lasts only until we take a major's city in the current wars, so a
-- winner can then cash in. AGENTS.md "STRATEGY_ROSE_WAR_ADVANTAGE".
-- ============================================================================
local RECOVERY_ENTER_PERCENT = 70;
local RECOVERY_RELEASE_PERCENT = 85;
local ADVANTAGE_ENTER_PERCENT = 125;
local ADVANTAGE_RELEASE_PERCENT = 110;
local ADVANTAGE_MIN_TURNS = 20;
local ADVANTAGE_PRESS_GRACE = 5;
local RECOVERY_LATCH = "ROSE_MILITARY_RECOVERY_LATCH";
local ADVANTAGE_LATCH = "ROSE_WAR_ADVANTAGE_LATCH";
-- First turn of War Advantage in the current wars (cleared at peace).
local ADVANTAGE_SINCE = "ROSE_WAR_ADVANTAGE_SINCE";
-- Last turn start an operation of ours targeted a major we are at war with.
local ADVANTAGE_PRESS_TURN = "ROSE_WAR_ADVANTAGE_PRESS_TURN";
-- 1 once we took a city from a major we are at war with in the current wars.
local WAR_CAPTURE = "ROSE_WAR_CAPTURE";

local function SetLatch(pPlayer, sProperty, bActive)
	local bWasActive = pPlayer:GetProperty(sProperty) == 1;
	if bActive ~= bWasActive then
		pPlayer:SetProperty(sProperty, bActive and 1 or 0);
	end
end

local function UpdateLatch(pPlayer, sProperty, bEnter, bHold)
	local bWasActive = pPlayer:GetProperty(sProperty) == 1;
	SetLatch(pPlayer, sProperty, bEnter or (bWasActive and bHold));
end

local function ClearProperty(pPlayer, sProperty)
	if pPlayer:GetProperty(sProperty) ~= nil then pPlayer:SetProperty(sProperty, nil); end
end

-- Whether we press an attack: an operation of ours targets a major we are at
-- war with now (recorded as the press turn) or did within the grace turns. An
-- unreadable answer counts as pressing, which keeps the strength-only rule.
local function UpdateAdvantagePress(pPlayer, iTurn, iWars)
	local bUnreadable = false;
	for _, pOther in ipairs(GetMajorsAtWar(pPlayer)) do
		local bHas = ReadOperationExists(pPlayer, pOther:GetID());
		if bHas == true then
			if pPlayer:GetProperty(ADVANTAGE_PRESS_TURN) ~= iTurn then
				pPlayer:SetProperty(ADVANTAGE_PRESS_TURN, iTurn);
			end
			return true, "an operation of ours runs against a major we are at war with";
		end
		if bHas == nil then bUnreadable = true; end
	end
	if bUnreadable then return true, "our operations are unreadable"; end
	local iLast = pPlayer:GetProperty(ADVANTAGE_PRESS_TURN);
	if type(iLast) == "number" and iTurn - iLast <= ADVANTAGE_PRESS_GRACE then
		return true, "our last operation against them ran at turn " .. iLast;
	end
	return false, "no operation of ours against the " .. iWars .. " majors we are at war with since turn "
		.. tostring(iLast) .. " (grace " .. ADVANTAGE_PRESS_GRACE .. ")";
end

-- War Advantage: enters at ADVANTAGE_ENTER_PERCENT while pressing; holds at
-- ADVANTAGE_RELEASE_PERCENT through ADVANTAGE_MIN_TURNS from its first entry
-- in these wars, then only while pressing. Leaving the window or the attack
-- needs no strength reading, so it also applies when the reading is invalid.
local function UpdateAdvantageLatch(pPlayer, iTurn, iWars, iOurStrength, iEnemyStrength, bStrengthValid)
	local bPressing, sPress = UpdateAdvantagePress(pPlayer, iTurn, iWars);
	local bWasActive = pPlayer:GetProperty(ADVANTAGE_LATCH) == 1;
	local iSince = pPlayer:GetProperty(ADVANTAGE_SINCE);
	if bWasActive and type(iSince) ~= "number" then
		-- Latched by a version that kept no first turn: its window is spent.
		iSince = iTurn - ADVANTAGE_MIN_TURNS;
		pPlayer:SetProperty(ADVANTAGE_SINCE, iSince);
	end
	local bInWindow = type(iSince) == "number" and iTurn - iSince < ADVANTAGE_MIN_TURNS;
	local bActive, sWhy = bWasActive, nil;
	if bWasActive and not bInWindow and not bPressing then
		bActive, sWhy = false, "past its first " .. ADVANTAGE_MIN_TURNS .. " turns and " .. sPress;
	elseif bStrengthValid then
		local iOurScaled = iOurStrength * 100;
		if bWasActive then
			-- Opposing armies gone: no ratio, and nothing weakens us.
			if iEnemyStrength > 0 and iOurScaled < iEnemyStrength * ADVANTAGE_RELEASE_PERCENT then
				bActive, sWhy = false, "strength under " .. ADVANTAGE_RELEASE_PERCENT .. " percent";
			end
		elseif iEnemyStrength > 0 and iOurScaled >= iEnemyStrength * ADVANTAGE_ENTER_PERCENT then
			if bPressing then
				bActive, sWhy = true, sPress;
			end
		end
	end
	if bActive == bWasActive then return; end
	if bActive and type(iSince) ~= "number" then
		iSince = iTurn;
		pPlayer:SetProperty(ADVANTAGE_SINCE, iTurn);
	end
	SetLatch(pPlayer, ADVANTAGE_LATCH, bActive);
	print("Rose AI: War Advantage latch " .. (bActive and "entered" or "released")
		.. " player " .. pPlayer:GetID()
		.. " turn " .. iTurn
		.. " strength " .. tostring(iOurStrength) .. "/" .. tostring(iEnemyStrength)
		.. " valid " .. tostring(bStrengthValid)
		.. " first entry " .. tostring(iSince)
		.. ": " .. tostring(sWhy));
end

local function UpdateWarStrategyLatches(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return; end
	if not IsEligibleAIPlayer(pPlayer) then
		-- Clear any latch left from a period when this slot was an eligible AI.
		SetLatch(pPlayer, RECOVERY_LATCH, false);
		SetLatch(pPlayer, ADVANTAGE_LATCH, false);
		ClearProperty(pPlayer, ADVANTAGE_SINCE);
		ClearProperty(pPlayer, ADVANTAGE_PRESS_TURN);
		ClearProperty(pPlayer, WAR_CAPTURE);
		return;
	end
	local iWars, iOurStrength, iEnemyStrength, bStrengthValid =
		GetMajorWarContext(iPlayerID);
	if iWars == 0 then
		SetLatch(pPlayer, RECOVERY_LATCH, false);
		SetLatch(pPlayer, ADVANTAGE_LATCH, false);
		ClearProperty(pPlayer, ADVANTAGE_SINCE);
		ClearProperty(pPlayer, ADVANTAGE_PRESS_TURN);
		ClearProperty(pPlayer, WAR_CAPTURE);
		return;
	end
	UpdateAdvantageLatch(pPlayer, Game.GetCurrentGameTurn(), iWars,
		iOurStrength, iEnemyStrength, bStrengthValid);
	if not bStrengthValid then return; end
	if iEnemyStrength <= 0 then
		-- Opposing armies are gone: not weaker.
		SetLatch(pPlayer, RECOVERY_LATCH, false);
		return;
	end
	local iOurScaled = iOurStrength * 100;
	UpdateLatch(pPlayer, RECOVERY_LATCH,
		iOurScaled < iEnemyStrength * RECOVERY_ENTER_PERCENT,
		iOurScaled < iEnemyStrength * RECOVERY_RELEASE_PERCENT);
end

local function IsLatched(iPlayerID, sProperty)
	local pPlayer = Players[iPlayerID];
	return pPlayer ~= nil and pPlayer:GetProperty(sProperty) == 1;
end

function RoseActiveStrategyMilitaryRecovery(iPlayerID, iThreshold)
	local iWars, iOurStrength, iEnemyStrength, bStrengthValid =
		GetMajorWarContext(iPlayerID);
	local bActive = iWars > 0 and IsLatched(iPlayerID, RECOVERY_LATCH);
	LogWarStrategyChange(iPlayerID, "MILITARY_RECOVERY", bActive,
		iWars, iOurStrength, iEnemyStrength, bStrengthValid);
	return bActive;
end

function RoseActiveStrategyWarAdvantage(iPlayerID, iThreshold)
	local iWars, iOurStrength, iEnemyStrength, bStrengthValid =
		GetMajorWarContext(iPlayerID);
	local bActive = iWars > 0 and IsLatched(iPlayerID, ADVANTAGE_LATCH);
	LogWarStrategyChange(iPlayerID, "WAR_ADVANTAGE", bActive,
		iWars, iOurStrength, iEnemyStrength, bStrengthValid);
	return bActive;
end

-- Military Recovery's peace favor: Recovery, except a leader whose agenda
-- never makes peace (the Rose no-peace trait).
local tNoPeaceTraits = { "TRAIT_LEADER_ROSE_NO_PEACE" };
function RoseActiveStrategyMilitaryRecoveryPeace(iPlayerID, iThreshold)
	return RoseActiveStrategyMilitaryRecovery(iPlayerID, iThreshold)
		and not PlayerHasLeaderTrait(iPlayerID, tNoPeaceTraits);
end

-- War Advantage's peace block: while War Advantage holds and no major's city
-- has been taken in the current wars.
function RoseActiveStrategyWarAdvantageNoPeace(iPlayerID, iThreshold)
	local iWars, iOurStrength, iEnemyStrength, bStrengthValid =
		GetMajorWarContext(iPlayerID);
	local bActive = iWars > 0 and IsLatched(iPlayerID, ADVANTAGE_LATCH)
		and not IsLatched(iPlayerID, WAR_CAPTURE);
	LogWarStrategyChange(iPlayerID, "WAR_ADVANTAGE_NO_PEACE", bActive,
		iWars, iOurStrength, iEnemyStrength, bStrengthValid);
	return bActive;
end

-- Records a capture: an eligible AI took a city from a major it is at war
-- with. Both ids come from the event.
local function OnWarCityConquered(iCapturerID, iOwnerID)
	local pPlayer = Players[iCapturerID];
	local pOwner = Players[iOwnerID];
	if pPlayer == nil or pOwner == nil or not IsEligibleAIPlayer(pPlayer)
		or not pOwner:IsMajor() or pPlayer:GetProperty(WAR_CAPTURE) == 1 then
		return;
	end
	if not pPlayer:GetDiplomacy():IsAtWarWith(iOwnerID) then return; end
	pPlayer:SetProperty(WAR_CAPTURE, 1);
	print("Rose AI: War capture player " .. iCapturerID .. " took a city from player "
		.. iOwnerID .. " turn " .. Game.GetCurrentGameTurn() .. "; War Advantage no longer blocks peace");
end
if GameEvents.CityConquered ~= nil and Guard ~= nil then
	GameEvents.CityConquered.Add(function(iCapturerID, iOwnerID, iCityID, iX, iY)
		Guard("War capture handler", OnWarCityConquered, iCapturerID, iOwnerID);
	end);
end

-- The SQL conditions are Forbidden rows, so these callbacks answer "block this
-- strategy now?". With no positive condition, a failed check would leave the
-- strategy allowed, so any error forbids instead, as does a missing Core.
local function ForbidUnlessActive(fnActive, iPlayerID, iThreshold)
	if Guard == nil then return true; end
	local bOk, bActive = Guard("Strategy check", fnActive, iPlayerID, iThreshold);
	if not bOk then return true; end
	return bActive ~= true;
end

-- Filled in only after everything above has loaded; see RegisterForbidCallback.
tForbidStrategy.RoseForbidStrategyAtWar = function(iPlayerID, iThreshold)
	return ForbidUnlessActive(RoseActiveStrategyAtWar, iPlayerID, iThreshold);
end
tForbidStrategy.RoseForbidStrategyMilitaryRecovery = function(iPlayerID, iThreshold)
	return ForbidUnlessActive(RoseActiveStrategyMilitaryRecovery, iPlayerID, iThreshold);
end
tForbidStrategy.RoseForbidStrategyWarAdvantage = function(iPlayerID, iThreshold)
	return ForbidUnlessActive(RoseActiveStrategyWarAdvantage, iPlayerID, iThreshold);
end
tForbidStrategy.RoseForbidStrategyMilitaryRecoveryPeace = function(iPlayerID, iThreshold)
	return ForbidUnlessActive(RoseActiveStrategyMilitaryRecoveryPeace, iPlayerID, iThreshold);
end
tForbidStrategy.RoseForbidStrategyWarAdvantageNoPeace = function(iPlayerID, iThreshold)
	return ForbidUnlessActive(RoseActiveStrategyWarAdvantageNoPeace, iPlayerID, iThreshold);
end

-- ============================================================================
-- Austerity latch: a low Gold balance with negative income enables two
-- strategies that shift priorities toward income (never units, operations or
-- the treasury). Same layout as the strength latches; net income comes from the
-- InGame bridge, and an invalid reading changes nothing. The turn property
-- stops one game turn counting twice. AGENTS.md "Austerity latch".
-- ============================================================================
local AUSTERITY_ENTER_BALANCE = 30;      -- enter below this balance
local AUSTERITY_ENTER_NEG_TURNS = 2;     -- after this many negative-income turns
local AUSTERITY_RELEASE_BALANCE = 100;   -- release above this balance
local AUSTERITY_RELEASE_POS_TURNS = 3;   -- after this many positive-income turns
-- An AI that keeps spending its Gold may never bank 100; sustained positive
-- income alone also releases, so the latch cannot stay on for good.
local AUSTERITY_RELEASE_SUSTAINED_POS_TURNS = 10;
local AUSTERITY_LATCH = "ROSE_AUSTERITY_LATCH";
local AUSTERITY_NEG_TURNS = "ROSE_AUSTERITY_NEG_TURNS";
local AUSTERITY_POS_TURNS = "ROSE_AUSTERITY_POS_TURNS";
local AUSTERITY_TURN = "ROSE_AUSTERITY_TURN";

local function SetCounter(pPlayer, sProperty, iValue)
	local iOld = pPlayer:GetProperty(sProperty);
	if iOld ~= iValue and not (iOld == nil and iValue == 0) then
		pPlayer:SetProperty(sProperty, iValue);
	end
end

local function UpdateAusterityLatch(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return; end
	if not IsEligibleAIPlayer(pPlayer) then
		-- Clear any state left from a period when this slot was an eligible AI.
		SetLatch(pPlayer, AUSTERITY_LATCH, false);
		SetCounter(pPlayer, AUSTERITY_NEG_TURNS, 0);
		SetCounter(pPlayer, AUSTERITY_POS_TURNS, 0);
		return;
	end

	local iTurn = Game.GetCurrentGameTurn();
	if pPlayer:GetProperty(AUSTERITY_TURN) == iTurn then return; end

	local pTreasury = pPlayer:GetTreasury();
	local iBalance = pTreasury ~= nil and pTreasury:GetGoldBalance() or nil;
	local iIncome = GetNetGoldIncome(iPlayerID);
	if type(iBalance) ~= "number" or iIncome == nil then return; end

	local iNeg = iIncome < 0 and (pPlayer:GetProperty(AUSTERITY_NEG_TURNS) or 0) + 1 or 0;
	local iPos = iIncome > 0 and (pPlayer:GetProperty(AUSTERITY_POS_TURNS) or 0) + 1 or 0;
	pPlayer:SetProperty(AUSTERITY_TURN, iTurn);
	SetCounter(pPlayer, AUSTERITY_NEG_TURNS, iNeg);
	SetCounter(pPlayer, AUSTERITY_POS_TURNS, iPos);

	local bWasActive = pPlayer:GetProperty(AUSTERITY_LATCH) == 1;
	local bActive = bWasActive;
	if not bWasActive then
		bActive = iBalance < AUSTERITY_ENTER_BALANCE
			and iNeg >= AUSTERITY_ENTER_NEG_TURNS;
	else
		bActive = not ((iBalance > AUSTERITY_RELEASE_BALANCE
				and iPos >= AUSTERITY_RELEASE_POS_TURNS)
			or iPos >= AUSTERITY_RELEASE_SUSTAINED_POS_TURNS);
	end
	if bActive ~= bWasActive then
		SetLatch(pPlayer, AUSTERITY_LATCH, bActive);
		print("Rose AI: Austerity latch " .. (bActive and "entered" or "released")
			.. " player " .. iPlayerID
			.. " turn " .. iTurn
			.. " balance " .. math.floor(iBalance)
			.. " income " .. string.format("%.1f", iIncome)
			.. " negTurns " .. iNeg
			.. " posTurns " .. iPos);
	end
end

local tAusterityStrategyState = {};
local function LogAusterityStrategyChange(iPlayerID, sStrategy, bActive, iWars)
	local sKey = tostring(iPlayerID) .. ":" .. sStrategy;
	if tAusterityStrategyState[sKey] == bActive then return; end
	tAusterityStrategyState[sKey] = bActive;
	local pPlayer = Players[iPlayerID];
	print("Rose AI: Austerity strategy " .. sStrategy
		.. " player " .. iPlayerID
		.. " active " .. tostring(bActive)
		.. (iWars ~= nil and (" wars " .. iWars) or "")
		.. " latch " .. tostring(IsLatched(iPlayerID, AUSTERITY_LATCH))
		.. " negTurns " .. tostring(pPlayer ~= nil and pPlayer:GetProperty(AUSTERITY_NEG_TURNS) or nil)
		.. " posTurns " .. tostring(pPlayer ~= nil and pPlayer:GetProperty(AUSTERITY_POS_TURNS) or nil));
end

function RoseActiveStrategyAusterity(iPlayerID, iThreshold)
	local bActive = IsLatched(iPlayerID, AUSTERITY_LATCH);
	LogAusterityStrategyChange(iPlayerID, "AUSTERITY", bActive, nil);
	return bActive;
end

function RoseActiveStrategyAusterityAtWar(iPlayerID, iThreshold)
	local iWars = GetMajorWarContext(iPlayerID);
	local bActive = iWars > 0 and IsLatched(iPlayerID, AUSTERITY_LATCH);
	LogAusterityStrategyChange(iPlayerID, "AUSTERITY_AT_WAR", bActive, iWars);
	return bActive;
end

-- Filled in only after everything above has loaded; see RegisterForbidCallback.
tForbidStrategy.RoseForbidStrategyAusterity = function(iPlayerID, iThreshold)
	return ForbidUnlessActive(RoseActiveStrategyAusterity, iPlayerID, iThreshold);
end
tForbidStrategy.RoseForbidStrategyAusterityAtWar = function(iPlayerID, iThreshold)
	return ForbidUnlessActive(RoseActiveStrategyAusterityAtWar, iPlayerID, iThreshold);
end

-- ============================================================================
-- Era windows: the base era strategies never end once adopted, so per-era
-- lists sit on these instead. Each is on while the player's era lies in its
-- range (no sLast: to the end of the game) and, for a leader window, the leader
-- has one of tTraits (any leader when it is nil) and none of tExcludeTraits; a bGoldenAge window also
-- needs a Golden Age, a bFoundedReligion window a religion the player founded,
-- a bNoFoundedReligion window none, a bReligionSlotOpen window a religion slot
-- still open in the world, and a bNoMajorWar window no war with a major.
-- RapidExpansion gates the base Rapid Expansion strategy, whose own conditions
-- still apply.
-- There is one Golden window per dedication era, so each starts at most once
-- and the engine's 20-turn restart hold never meets it.
-- Trait, era, age and religion are synchronized game state, so every machine
-- agrees. AGENTS.md "Era window strategies", "Leader era window strategies",
-- "Dedication preferences", "Religion push for non-religious AIs", "Rapid
-- Expansion revamp".
-- ============================================================================
local tSaladinTraits = { "TRAIT_LEADER_RIGHTEOUSNESS_OF_FAITH", "TRAIT_LEADER_SALADIN_ALT" };
-- Mvemba's trait (no Holy Sites): kept out of the Faith neutral windows.
local tConvertTraits = { "TRAIT_LEADER_RELIGIOUS_CONVERT" };
local tReligiousOrConvertTraits = { "TRAIT_LEADER_RELIGIOUS_MAJOR_CIV", "TRAIT_LEADER_RELIGIOUS_CONVERT" };
local tEraWindows = {
	{ sCallback = "AncientEra",     sFirst = "ERA_ANCIENT",     sLast = "ERA_ANCIENT" },
	{ sCallback = "ClassicalEra",   sFirst = "ERA_CLASSICAL",   sLast = "ERA_CLASSICAL" },
	{ sCallback = "MedievalEra",    sFirst = "ERA_MEDIEVAL",    sLast = "ERA_MEDIEVAL" },
	{ sCallback = "RenaissanceEra", sFirst = "ERA_RENAISSANCE", sLast = "ERA_RENAISSANCE" },
	{ sCallback = "MedievalToIndustrial", sFirst = "ERA_MEDIEVAL", sLast = "ERA_INDUSTRIAL" },
	{ sCallback = "ReligiousEarly", sFirst = "ERA_ANCIENT",     sLast = "ERA_CLASSICAL",
		tTraits = { "TRAIT_LEADER_RELIGIOUS_MAJOR_CIV" }, tExcludeTraits = tSaladinTraits },
	{ sCallback = "ReligiousHolySite", sFirst = "ERA_ANCIENT",  sLast = "ERA_MEDIEVAL",
		tTraits = { "TRAIT_LEADER_RELIGIOUS_MAJOR_CIV" }, tExcludeTraits = tSaladinTraits },
	{ sCallback = "SaladinHolySite", sFirst = "ERA_CLASSICAL",  sLast = "ERA_MEDIEVAL",
		tTraits = tSaladinTraits },
	{ sCallback = "AvoidHolySitesEarly", sFirst = "ERA_ANCIENT", sLast = "ERA_ANCIENT",
		tTraits = { "TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES" } },
	{ sCallback = "ScienceLeaderLate", sFirst = "ERA_RENAISSANCE",
		tTraits = { "TRAIT_LEADER_SCIENCE_MAJOR_CIV" } },
	{ sCallback = "CultureLeaderLate", sFirst = "ERA_RENAISSANCE",
		tTraits = { "TRAIT_LEADER_CULTURAL_MAJOR_CIV" } },
	{ sCallback = "GoldenClassical",   sFirst = "ERA_CLASSICAL",   sLast = "ERA_CLASSICAL",   bGoldenAge = true },
	{ sCallback = "GoldenMedieval",    sFirst = "ERA_MEDIEVAL",    sLast = "ERA_MEDIEVAL",    bGoldenAge = true },
	{ sCallback = "GoldenRenaissance", sFirst = "ERA_RENAISSANCE", sLast = "ERA_RENAISSANCE", bGoldenAge = true },
	{ sCallback = "ReligiousFounded", sFirst = "ERA_ANCIENT",
		tTraits = { "TRAIT_LEADER_RELIGIOUS_MAJOR_CIV" }, bFoundedReligion = true },
	{ sCallback = "FaithNeutralClassical", sFirst = "ERA_CLASSICAL", sLast = "ERA_CLASSICAL",
		tExcludeTraits = tConvertTraits },
	{ sCallback = "FaithNeutralMedieval", sFirst = "ERA_MEDIEVAL", sLast = "ERA_MEDIEVAL",
		tExcludeTraits = tConvertTraits },
	{ sCallback = "LowReligionNeutral", sFirst = "ERA_CLASSICAL", sLast = "ERA_MEDIEVAL",
		tTraits = { "TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE" } },
	{ sCallback = "ReligiousFaithAncient", sFirst = "ERA_ANCIENT", sLast = "ERA_ANCIENT",
		tTraits = { "TRAIT_LEADER_RELIGIOUS_MAJOR_CIV" } },
	{ sCallback = "NonReligiousProphet", sFirst = "ERA_CLASSICAL", sLast = "ERA_MEDIEVAL",
		tExcludeTraits = tReligiousOrConvertTraits, bNoFoundedReligion = true, bReligionSlotOpen = true },
	{ sCallback = "RapidExpansion", sFirst = "ERA_ANCIENT", sLast = "ERA_MEDIEVAL", bNoMajorWar = true },
};

-- Golden (or Heroic) Age from ROSE_GOLDEN_AGE, the player property the Golden
-- Age flag modifier holds (the gameplay Eras table has no age read); a missing
-- or failing read counts as no Golden Age, and the first failure is printed once.
local GOLDEN_AGE_PROPERTY = "ROSE_GOLDEN_AGE";
local bGoldenAgeReadWarned = false;
local function HasGoldenAge(iPlayerID)
	local bOk, bGolden = pcall(function()
		local iFlag = Players[iPlayerID]:GetProperty(GOLDEN_AGE_PROPERTY);
		return iFlag ~= nil and iFlag > 0;
	end);
	if not bOk then
		if not bGoldenAgeReadWarned then
			bGoldenAgeReadWarned = true;
			print("Rose AI: Golden Age read failed; Golden Age windows stay off: " .. tostring(bGolden));
		end
		return false;
	end
	return bGolden == true;
end

-- A religion the player founded (a pantheon alone does not count); a missing or
-- failing read counts as none, and the first such failure is printed once.
local bReligionReadWarned = false;
local function HasFoundedReligion(iPlayerID)
	local bOk, bFounded = pcall(function()
		local eReligion = Players[iPlayerID]:GetReligion():GetReligionTypeCreated();
		local kReligion = eReligion ~= nil and eReligion >= 0 and GameInfo.Religions[eReligion] or nil;
		return kReligion ~= nil and not kReligion.Pantheon;
	end);
	if not bOk then
		if not bReligionReadWarned then
			bReligionReadWarned = true;
			print("Rose AI: Founded religion read failed; counted as no religion: " .. tostring(bFounded));
		end
		return false;
	end
	return bFounded == true;
end

-- Whether a religion can still be founded in the world: fewer religions (not
-- pantheons) than the map size's Great Prophets. Nil when unreadable, printed
-- once; the founded count is printed when it changes.
local iMaxReligions = nil;
local iReligionsPrinted = nil;
local bSlotReadWarned = false;
local function ReligionSlotOpen()
	local bOk, iFounded = pcall(function()
		if iMaxReligions == nil then
			local sMapSize = GameInfo.Maps[Map.GetMapSize()].MapSizeType;
			for row in GameInfo.Map_GreatPersonClasses() do
				if row.MapSizeType == sMapSize and row.GreatPersonClassType == "GREAT_PERSON_CLASS_PROPHET" then
					iMaxReligions = row.MaxWorldInstances;
				end
			end
		end
		local iCount = 0;
		for _, kEntry in ipairs(Game.GetReligion():GetReligions()) do
			local kReligion = GameInfo.Religions[kEntry.Religion];
			if kReligion ~= nil and not kReligion.Pantheon then iCount = iCount + 1; end
		end
		return iCount;
	end);
	if not bOk or type(iFounded) ~= "number" or type(iMaxReligions) ~= "number" then
		if not bSlotReadWarned then
			bSlotReadWarned = true;
			print("Rose AI: Religion slot read failed: " .. tostring(iFounded)
				.. " (max " .. tostring(iMaxReligions) .. ")");
		end
		return nil;
	end
	if iReligionsPrinted ~= iFounded then
		iReligionsPrinted = iFounded;
		print("Rose AI: Religions founded " .. iFounded .. " of " .. iMaxReligions
			.. " turn " .. tostring(Game.GetCurrentGameTurn()));
	end
	return iFounded < iMaxReligions;
end

local tEraWindowState = {};

local function GetEraIndex(sEra)
	local kEra = GameInfo.Eras[sEra];
	return kEra ~= nil and kEra.Index or nil;
end

local function IsEraWindowActive(iPlayerID, kWindow)
	local pPlayer = Players[iPlayerID];
	local bActive = false;
	local iEra = nil;
	if IsEligibleAIPlayer(pPlayer)
		and (kWindow.tTraits == nil or PlayerHasLeaderTrait(iPlayerID, kWindow.tTraits))
		and (kWindow.tExcludeTraits == nil or not PlayerHasLeaderTrait(iPlayerID, kWindow.tExcludeTraits))
		and (not kWindow.bGoldenAge or HasGoldenAge(iPlayerID))
		and (not kWindow.bFoundedReligion or HasFoundedReligion(iPlayerID))
		and (not kWindow.bNoFoundedReligion or not HasFoundedReligion(iPlayerID))
		-- An unreadable slot count counts as open: the era range still ends it.
		and (not kWindow.bReligionSlotOpen or ReligionSlotOpen() ~= false)
		and (not kWindow.bNoMajorWar or #GetMajorsAtWar(pPlayer) == 0) then
		iEra = GetPlayerEraIndex(pPlayer);
		local iFirst = GetEraIndex(kWindow.sFirst);
		local iLast = kWindow.sLast ~= nil and GetEraIndex(kWindow.sLast) or nil;
		bActive = iEra ~= nil and iFirst ~= nil
			and (kWindow.sLast == nil or iLast ~= nil)
			and iEra >= iFirst and (iLast == nil or iEra <= iLast);
	end
	local sKey = tostring(iPlayerID) .. ":" .. kWindow.sCallback;
	if (tEraWindowState[sKey] or false) ~= bActive then
		tEraWindowState[sKey] = bActive;
		-- The raw flag is printed only, to show a modifier that never attached (nil)
		-- or applied twice after a reload (2).
		local sFlag = "";
		if kWindow.bGoldenAge then
			local bOk, vFlag = pcall(function() return pPlayer:GetProperty(GOLDEN_AGE_PROPERTY); end);
			sFlag = " flag " .. (bOk and tostring(vFlag) or "unreadable");
		end
		print("Rose AI: Era window " .. kWindow.sCallback
			.. " player " .. iPlayerID
			.. " active " .. tostring(bActive)
			.. " era " .. tostring(iEra)
			.. " turn " .. tostring(Game.GetCurrentGameTurn())
			.. sFlag);
	end
	return bActive;
end

-- Filled in only after everything above has loaded; see RegisterForbidCallback.
for _, kWindow in ipairs(tEraWindows) do
	local function IsActive(iPlayerID, iThreshold)
		return IsEraWindowActive(iPlayerID, kWindow);
	end
	tForbidStrategy["RoseForbidStrategy" .. kWindow.sCallback] = function(iPlayerID, iThreshold)
		return ForbidUnlessActive(IsActive, iPlayerID, iThreshold);
	end
end

RoseMod.ForbidUnlessActive = ForbidUnlessActive;
RoseMod.HasFoundedReligion = HasFoundedReligion;
RoseMod.ReligionSlotOpen = ReligionSlotOpen;
RoseMod.UpdateWarStrategyLatches = UpdateWarStrategyLatches;
RoseMod.UpdateAusterityLatch = UpdateAusterityLatch;
RoseMod.IsLatched = IsLatched;
RoseMod.RECOVERY_LATCH = RECOVERY_LATCH;
RoseMod.ADVANTAGE_LATCH = ADVANTAGE_LATCH;
