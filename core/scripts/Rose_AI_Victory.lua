-- ============================================================================
-- Rose AI: one victory strategy at a time. UpdateVictoryPick (PlayerTurnStarted)
-- keeps at most one victory per AI major and fills the RoseForbidStrategy*Victory
-- and *Focus callbacks, which only read the pick, so a victory strategy runs
-- exactly while it is the pick. Religious leaders take Religious whenever they
-- can still win it; a founder takes it before the Medieval era; everyone else
-- has no pick before the Medieval era, then a scored pick checked every
-- CHECK_TURNS turns that a challenger replaces only by a clear margin.
-- State: ROSE_VICTORY_PICK (a key of tVictories, absent for none),
-- ROSE_VICTORY_CHECK_TURN (the last scored check, absent while the pick is
-- set by rule), ROSE_VICTORY_CHECK_RELIGION (1 when the last scored check saw
-- a founded religion, so founding one rechecks at once), ROSE_VICTORY_DROPPED
-- ("KEY@turn;..." of picks dropped within the engine's restart hold, which a
-- scored check does not choose again), ROSE_VICTORY_RELIGION_LOST (the
-- player's religion once no city anywhere holds it as majority: the engine's
-- Religion Destroyed disqualifier, which never lifts), ROSE_ORIGINAL_CAPITAL
-- ("x@y" of every major's first capital, for the captured-capitals count).
-- AGENTS.md "One victory strategy at a time".
-- ============================================================================

local IsEligibleAIPlayer = RoseMod.IsEligibleAIPlayer;
local PlayerHasLeaderTrait = RoseMod.PlayerHasLeaderTrait;
local GetPlayerEraIndex = RoseMod.GetPlayerEraIndex;
local GetMilitaryStrength = RoseMod.GetMilitaryStrength;
local GetEverAliveMajors = RoseMod.GetEverAliveMajors;
local GetVictoryInputs = RoseMod.GetVictoryInputs;
local HasFoundedReligion = RoseMod.HasFoundedReligion;
local ReligionSlotOpen = RoseMod.ReligionSlotOpen;
local ForbidUnlessActive = RoseMod.ForbidUnlessActive;
local tForbidStrategy = RoseMod.ForbidStrategy;

local PICK = "ROSE_VICTORY_PICK";
local CHECK_TURN = "ROSE_VICTORY_CHECK_TURN";
local CHECK_RELIGION = "ROSE_VICTORY_CHECK_RELIGION";
local DROPPED = "ROSE_VICTORY_DROPPED";
local RELIGION_LOST = "ROSE_VICTORY_RELIGION_LOST";
local ORIGINAL_CAPITAL = "ROSE_ORIGINAL_CAPITAL";
local PICK_FIRST_ERA = "ERA_MEDIEVAL";       -- scored picks start here
local FOCUS_FIRST_ERA = "ERA_RENAISSANCE";   -- the focus strategies start here
local LATE_ERA = "ERA_INFORMATION";          -- position weight is full from here
local CHECK_TURNS = 20;                      -- at standard speed, scaled by game speed
local CHECK_TURNS_MIN = 10;
-- A stopped strategy cannot restart for 20 game turns at any speed (AGENTS.md
-- "Engine strategy hold"), so a pick dropped less than this ago is not chosen.
local RESTART_HOLD_TURNS = 20;
local SWITCH_PERCENT = 125;                  -- a challenger needs this share of the pick's score
local SWITCH_MIN_POINTS = 10;                -- and this many points more
local LEAN_POINTS = 30;                      -- a matching leader trait, halved by the late era
local POSITION_POINTS = 40;                  -- a yield ratio from 80% to 140% of the others' average

local tReligiousTraits = { "TRAIT_LEADER_RELIGIOUS_MAJOR_CIV" };
local tConvertTraits = { "TRAIT_LEADER_RELIGIOUS_CONVERT" };

-- Fixed order: ties go to the earlier entry.
local tVictories = {
	{ sKey = "SCIENCE",    sVictory = "VICTORY_TECHNOLOGY", sStrategy = "VICTORY_STRATEGY_SCIENCE_VICTORY",
		sCallback = "ScienceVictory",    tLean = { "TRAIT_LEADER_SCIENCE_MAJOR_CIV" } },
	{ sKey = "CULTURE",    sVictory = "VICTORY_CULTURE",    sStrategy = "VICTORY_STRATEGY_CULTURAL_VICTORY",
		sCallback = "CultureVictory",    tLean = { "TRAIT_LEADER_CULTURAL_MAJOR_CIV" } },
	{ sKey = "RELIGIOUS",  sVictory = "VICTORY_RELIGIOUS",  sStrategy = "VICTORY_STRATEGY_RELIGIOUS_VICTORY",
		sCallback = "ReligiousVictory",  tLean = tReligiousTraits },
	{ sKey = "MILITARY",   sVictory = "VICTORY_CONQUEST",   sStrategy = "VICTORY_STRATEGY_MILITARY_VICTORY",
		sCallback = "MilitaryVictory",   tLean = { "TRAIT_LEADER_AGGRESSIVE_MILITARY", "TRAIT_LEADER_TO_WORLDS_END" } },
	{ sKey = "DIPLOMATIC", sVictory = "VICTORY_DIPLOMATIC", sStrategy = "VICTORY_STRATEGY_DIPLOMATIC_VICTORY",
		sCallback = "DiplomaticVictory", tLean = { "TRAIT_LEADER_PURSUE_DIPLOMATIC_VICTORY" } },
};
local tVictoryByKey = {};
for _, kVictory in ipairs(tVictories) do tVictoryByKey[kVictory.sKey] = kVictory; end

-- ============================================================================
-- Reads. Engine reads go through Read: an error or a non-number answer gives
-- nil, and the first failure of each kind is printed once. Only synchronized
-- game state is read; the UI-only inputs (military strength, tourism,
-- diplomatic victory points, space projects, the Flat Earther agenda) are the
-- host's relayed readings, so all machines agree. AGENTS.md "Victory relay".
-- ============================================================================
local tReadWarned = {};
local function Read(sKind, fn, ...)
	local bOk, vValue = pcall(fn, ...);
	if not bOk or type(vValue) ~= "number" or vValue ~= vValue then
		if not tReadWarned[sKind] then
			tReadWarned[sKind] = true;
			print("Rose AI: Victory pick read " .. sKind .. " failed; counted as unknown: "
				.. string.gsub(tostring(vValue), "%%", " percent "));
		end
		return nil;
	end
	return vValue;
end

local function GetEraIndex(sEra)
	local kEra = GameInfo.Eras[sEra];
	return kEra ~= nil and kEra.Index or nil;
end

local iCheckTurns = nil;
local function GetCheckTurns()
	if iCheckTurns ~= nil then return iCheckTurns; end
	local iMultiplier = Read("game speed", function()
		return GameInfo.GameSpeeds[GameConfiguration.GetGameSpeedType()].CostMultiplier;
	end);
	iCheckTurns = CHECK_TURNS;
	if iMultiplier ~= nil and iMultiplier > 0 then
		iCheckTurns = math.max(CHECK_TURNS_MIN, math.floor(CHECK_TURNS * iMultiplier / 100 + 0.5));
	end
	print("Rose AI: Victory pick checks every " .. iCheckTurns .. " turns");
	return iCheckTurns;
end

-- Victory types this game can be won by: in the ruleset, with a strategy, and
-- enabled in the setup (an unreadable setup counts as enabled).
local tEnabled = nil;
local function IsVictoryEnabled(kVictory)
	if tEnabled == nil then
		tEnabled = {};
		local tParts = {};
		for _, kOther in ipairs(tVictories) do
			local bEnabled = GameInfo.Victories[kOther.sVictory] ~= nil
				and GameInfo.Strategies[kOther.sStrategy] ~= nil;
			if bEnabled then
				local bOk, bSetup = pcall(function() return Game.IsVictoryEnabled(kOther.sVictory); end);
				if bOk and bSetup == false then bEnabled = false; end
			end
			tEnabled[kOther.sKey] = bEnabled;
			table.insert(tParts, kOther.sKey .. " " .. tostring(bEnabled));
		end
		print("Rose AI: Victory pick victories enabled: " .. table.concat(tParts, ", "));
	end
	return tEnabled[kVictory.sKey] == true;
end

-- The Flat Earther agenda keeps Science off for good (its +5 on the strategy);
-- false when the relayed agenda is unknown, so a Science pick may then go unused.
local function HasFlatEarther(pPlayer)
	local kInputs = GetVictoryInputs(pPlayer:GetID());
	return kInputs ~= nil and kInputs.FlatEarther == true;
end

local function GetFoundedReligion(pPlayer)
	local bOk, eReligion = pcall(function() return pPlayer:GetReligion():GetReligionTypeCreated(); end);
	if not bOk or type(eReligion) ~= "number" or eReligion < 0 then return nil; end
	local kReligion = GameInfo.Religions[eReligion];
	if kReligion == nil or kReligion.Pantheon then return nil; end
	return eReligion;
end

-- Records a major's first capital as "x@y" (City:IsOriginalCapital is missing
-- in gameplay Lua). Called for every player at each turn start, so a capital is
-- recorded the turn after it is founded.
local function RecordOriginalCapital(pPlayer)
	if pPlayer:GetProperty(ORIGINAL_CAPITAL) ~= nil or not pPlayer:IsAlive() or not pPlayer:IsMajor() then return; end
	local pCapital = pPlayer:GetCities():GetCapitalCity();
	if pCapital == nil then return; end
	pPlayer:SetProperty(ORIGINAL_CAPITAL, pCapital:GetX() .. "@" .. pCapital:GetY());
end

local bCapitalRecordWarned = false;

-- Other majors' recorded first capitals that are now cities the player owns.
-- Read from the ever-alive majors, so a dead owner's capital still counts;
-- never from raw player slots (GetEverAliveMajors in Rose_AI_Core.lua).
local function CountCapturedCapitals(pPlayer)
	return Read("captured capitals", function()
		local iPlayerID = pPlayer:GetID();
		local iCount = 0;
		for _, pOther in ipairs(GetEverAliveMajors()) do
			local sPlot = pOther:GetID() ~= iPlayerID and pOther:GetProperty(ORIGINAL_CAPITAL) or nil;
			local sX, sY = string.match(type(sPlot) == "string" and sPlot or "", "^(%d+)@(%d+)$");
			if sX ~= nil then
				local pPlot = Map.GetPlot(tonumber(sX), tonumber(sY));
				if pPlot ~= nil and pPlot:IsCity() and pPlot:GetOwner() == iPlayerID then iCount = iCount + 1; end
			end
		end
		return iCount;
	end);
end

-- The share of all majors' cities that follow eReligion.
local function GetReligionShare(eReligion)
	return Read("religion share", function()
		local iCities, iFollowing = 0, 0;
		for _, pOther in ipairs(PlayerManager.GetAliveMajors()) do
			for _, pCity in pOther:GetCities():Members() do
				iCities = iCities + 1;
				local pCityReligion = pCity:GetReligion();
				if pCityReligion ~= nil and pCityReligion:GetMajorityReligion() == eReligion then
					iFollowing = iFollowing + 1;
				end
			end
		end
		return iCities > 0 and iFollowing / iCities or 0;
	end);
end

-- Every alive player (majors, city-states, free cities, barbarians), the list
-- the engine's Religion Destroyed check walks; majors and city-states if
-- PlayerManager.GetAlive is unreadable (printed once).
local bAliveWarned = false;
local function GetAlivePlayers()
	local bOk, tAlive = pcall(function() return PlayerManager.GetAlive(); end);
	if bOk and type(tAlive) == "table" then return tAlive; end
	if not bAliveWarned then
		bAliveWarned = true;
		print("Rose AI: Victory pick PlayerManager.GetAlive unreadable; majors and city-states counted");
	end
	local tPlayers = {};
	for _, pOther in ipairs(PlayerManager.GetAliveMajors()) do table.insert(tPlayers, pOther); end
	for _, pOther in ipairs(PlayerManager.GetAliveMinors()) do table.insert(tPlayers, pOther); end
	return tPlayers;
end

-- Records the player's religion as lost once no city of any alive player holds
-- it as majority: the engine then disqualifies Religious for good (AGENTS.md
-- "Religion Destroyed"), so Religious is no longer pursued. An unreadable count
-- records nothing; a city with no religion object holds none.
local function UpdateReligionLost(pPlayer, eReligion)
	if eReligion == nil or pPlayer:GetProperty(RELIGION_LOST) == eReligion then return; end
	local iHeld = Read("religion majority cities", function()
		for _, pOther in ipairs(GetAlivePlayers()) do
			for _, pCity in pOther:GetCities():Members() do
				local pCityReligion = pCity:GetReligion();
				if pCityReligion ~= nil and pCityReligion:GetMajorityReligion() == eReligion then return 1; end
			end
		end
		return 0;
	end);
	if iHeld ~= 0 then return; end
	pPlayer:SetProperty(RELIGION_LOST, eReligion);
	print("Rose AI: Victory pick player " .. pPlayer:GetID() .. " turn " .. Game.GetCurrentGameTurn()
		.. ": religion " .. eReligion .. " is the majority in no city; Religious can no longer be pursued");
end

-- One player's yields and counts; nil fields are unreadable.
local function ReadStats(pPlayer)
	local iStrength, bStrengthValid = GetMilitaryStrength(pPlayer);
	local kInputs = GetVictoryInputs(pPlayer:GetID()) or {};
	local iTechs = Read("techs", function()
		local pTechs = pPlayer:GetTechs();
		local iCount = 0;
		for row in GameInfo.Technologies() do
			if pTechs:HasTech(row.Index) then iCount = iCount + 1; end
		end
		return iCount;
	end);
	return {
		Science = Read("science", function() return pPlayer:GetTechs():GetScienceYield(); end),
		Culture = Read("culture", function() return pPlayer:GetCulture():GetCultureYield(); end),
		Tourism = kInputs.Tourism,
		DiplomaticPoints = kInputs.DiplomaticPoints,
		SpaceProjects = kInputs.SpaceProjects,
		Faith = Read("faith", function() return pPlayer:GetReligion():GetFaithYield(); end),
		Techs = iTechs,
		Strength = bStrengthValid and iStrength or nil,
	};
end

-- ============================================================================
-- Scores: a leader lean that fades by the late era plus the player's position
-- against the other alive majors, which weighs more as the game goes on.
-- ============================================================================

-- POSITION_POINTS scaled from 0 at 80% of the others' average to full at 140%;
-- nil when either side is unreadable.
local function Position(nOurs, nAverage)
	if nOurs == nil or nAverage == nil then return nil; end
	local nRatio = nAverage > 0 and nOurs / nAverage or (nOurs > 0 and 2 or 1);
	return POSITION_POINTS * math.max(0, math.min(1, (nRatio - 0.8) / 0.6));
end

-- The others' average and best of a stat; nil when no other value is readable.
local function OthersAverageAndBest(tOthers, sField)
	local nSum, iCount, nBest = 0, 0, nil;
	for _, kStats in ipairs(tOthers) do
		local nValue = kStats[sField];
		if nValue ~= nil then
			nSum = nSum + nValue;
			iCount = iCount + 1;
			if nBest == nil or nValue > nBest then nBest = nValue; end
		end
	end
	if iCount == 0 then return nil, nil; end
	return nSum / iCount, nBest;
end

local function LeadBonus(nOurs, nBest)
	return (nOurs ~= nil and nBest ~= nil and nOurs > 0 and nOurs >= nBest) and 10 or 0;
end

local function ScorePosition(sKey, pPlayer, kOurs, tOthers, eReligion)
	local nAverage, nBest = OthersAverageAndBest(tOthers, sKey == "SCIENCE" and "Science"
		or sKey == "CULTURE" and "Culture" or sKey == "RELIGIOUS" and "Faith" or "Strength");
	if sKey == "SCIENCE" then
		local _, nBestTechs = OthersAverageAndBest(tOthers, "Techs");
		return (Position(kOurs.Science, nAverage) or 0) + LeadBonus(kOurs.Techs, nBestTechs)
			+ 15 * math.min(3, kOurs.SpaceProjects or 0);
	elseif sKey == "CULTURE" then
		local nCulture = Position(kOurs.Culture, nAverage);
		local nTourismAverage, nTourismBest = OthersAverageAndBest(tOthers, "Tourism");
		local nTourism = Position(kOurs.Tourism, nTourismAverage);
		local nScore = 0;
		if nCulture ~= nil and nTourism ~= nil then
			nScore = (nCulture + nTourism) / 2;
		else
			nScore = nCulture or nTourism or 0;
		end
		return nScore + LeadBonus(kOurs.Tourism, nTourismBest);
	elseif sKey == "RELIGIOUS" then
		if eReligion == nil then return 0; end
		return 15 + 50 * (GetReligionShare(eReligion) or 0) + (Position(kOurs.Faith, nAverage) or 0) / 2;
	elseif sKey == "MILITARY" then
		-- No War Advantage term: a winning war is short-lived and has its own
		-- strategy, so it does not move the long-term pick.
		return (Position(kOurs.Strength, nAverage) or 0)
			+ 15 * math.min(3, CountCapturedCapitals(pPlayer) or 0);
	elseif sKey == "DIPLOMATIC" then
		local nPoints = kOurs.DiplomaticPoints;
		local nNeeded = Read("diplomatic victory points needed", function()
			return tonumber(GlobalParameters.DIPLOMATIC_VICTORY_POINTS_REQUIRED);
		end) or 20;
		if nPoints == nil or nNeeded <= 0 then return 0; end
		return 60 * math.min(1, nPoints / nNeeded);
	end
	return 0;
end

-- Whether the player can still win kVictory. Religious needs a founded religion
-- that is not lost, or, for a religious leader, an open slot (Mvemba cannot
-- found one).
local function CanPursue(kVictory, iPlayerID, pPlayer, eReligion)
	if not IsVictoryEnabled(kVictory) then return false; end
	if kVictory.sKey == "RELIGIOUS" then
		if eReligion ~= nil then return pPlayer:GetProperty(RELIGION_LOST) ~= eReligion; end
		return PlayerHasLeaderTrait(iPlayerID, tReligiousTraits)
			and not PlayerHasLeaderTrait(iPlayerID, tConvertTraits)
			and ReligionSlotOpen() ~= false;
	elseif kVictory.sKey == "SCIENCE" then
		return not HasFlatEarther(pPlayer);
	end
	return true;
end

-- Scores of every victory the player can pursue (absent for the others), and
-- the scores as one line for the log.
local function ScoreVictories(iPlayerID, pPlayer, iEra, eReligion)
	local iFirst, iLate = GetEraIndex(PICK_FIRST_ERA), GetEraIndex(LATE_ERA);
	local nLate = 0;
	if iFirst ~= nil and iLate ~= nil and iLate > iFirst then
		nLate = math.max(0, math.min(1, (iEra - iFirst) / (iLate - iFirst)));
	end
	local kOurs = ReadStats(pPlayer);
	local tOthers = {};
	for _, pOther in ipairs(PlayerManager.GetAliveMajors()) do
		if pOther:GetID() ~= iPlayerID then table.insert(tOthers, ReadStats(pOther)); end
	end
	local tScores, tParts = {}, {};
	for _, kVictory in ipairs(tVictories) do
		if CanPursue(kVictory, iPlayerID, pPlayer, eReligion) then
			local nLean = PlayerHasLeaderTrait(iPlayerID, kVictory.tLean) and LEAN_POINTS * (1 - nLate / 2) or 0;
			local nPosition = ScorePosition(kVictory.sKey, pPlayer, kOurs, tOthers, eReligion) * (0.75 + nLate / 2);
			tScores[kVictory.sKey] = math.floor(nLean + nPosition + 0.5);
			table.insert(tParts, kVictory.sKey .. " " .. tScores[kVictory.sKey]);
		else
			table.insert(tParts, kVictory.sKey .. " -");
		end
	end
	return tScores, table.concat(tParts, ", ");
end

-- The best score (ties to the earlier victory); the current pick stays unless
-- the best beats it by SWITCH_PERCENT and SWITCH_MIN_POINTS. Nil when no
-- victory scores above 0.
-- Printed text must not hold "%": the engine print reads it as a format string.
local function ChoosePick(tScores, sCurrent)
	local sBest, iBest = nil, 0;
	for _, kVictory in ipairs(tVictories) do
		local iScore = tScores[kVictory.sKey];
		if iScore ~= nil and iScore > iBest then sBest, iBest = kVictory.sKey, iScore; end
	end
	local iCurrent = sCurrent ~= nil and tScores[sCurrent] or nil;
	if iCurrent ~= nil and iCurrent > 0 and sBest ~= sCurrent
		and (iBest * 100 < iCurrent * SWITCH_PERCENT or iBest - iCurrent < SWITCH_MIN_POINTS) then
		return sCurrent, "kept: " .. tostring(sBest) .. " " .. iBest .. " is not "
			.. SWITCH_PERCENT .. " percent and " .. SWITCH_MIN_POINTS .. " points above " .. iCurrent;
	end
	return sBest, sBest == nil and "no victory scores above 0" or "best score";
end

-- ============================================================================
-- The pick
-- ============================================================================

local function ReadPick(pPlayer)
	local sPick = pPlayer:GetProperty(PICK);
	return tVictoryByKey[sPick] ~= nil and sPick or nil;
end

-- Picks dropped within RESTART_HOLD_TURNS of iTurn: key -> the turn it was dropped.
local function ReadDropped(pPlayer, iTurn)
	local tDropped = {};
	local sDropped = pPlayer:GetProperty(DROPPED);
	if type(sDropped) ~= "string" then return tDropped; end
	for sKey, sTurn in string.gmatch(sDropped, "(%u+)@(%d+)") do
		local iDropped = tonumber(sTurn);
		if tVictoryByKey[sKey] ~= nil and iTurn - iDropped < RESTART_HOLD_TURNS then
			tDropped[sKey] = iDropped;
		end
	end
	return tDropped;
end

-- Records sOld as dropped this turn and forgets sNew and any expired entry.
local function UpdateDropped(pPlayer, sOld, sNew)
	local iTurn = Game.GetCurrentGameTurn();
	local tDropped = ReadDropped(pPlayer, iTurn);
	if sOld ~= nil then tDropped[sOld] = iTurn; end
	if sNew ~= nil then tDropped[sNew] = nil; end
	local tParts = {};
	for _, kVictory in ipairs(tVictories) do
		if tDropped[kVictory.sKey] ~= nil then
			table.insert(tParts, kVictory.sKey .. "@" .. tDropped[kVictory.sKey]);
		end
	end
	local sDropped = #tParts > 0 and table.concat(tParts, ";") or nil;
	if pPlayer:GetProperty(DROPPED) ~= sDropped then pPlayer:SetProperty(DROPPED, sDropped); end
end

local function SetPick(pPlayer, sPick, sWhy)
	local sOld = ReadPick(pPlayer);
	if sOld == sPick then return; end
	UpdateDropped(pPlayer, sOld, sPick);
	pPlayer:SetProperty(PICK, sPick);
	print("Rose AI: Victory pick player " .. pPlayer:GetID()
		.. " turn " .. Game.GetCurrentGameTurn()
		.. " " .. tostring(sOld) .. " -> " .. tostring(sPick) .. ": " .. sWhy);
end

local function ClearProperty(pPlayer, sProperty)
	if pPlayer:GetProperty(sProperty) ~= nil then pPlayer:SetProperty(sProperty, nil); end
end

local function UpdateVictoryPick(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return; end
	-- A failed record must not stop the pick; the first failure is printed once.
	local bRecorded, sRecordError = pcall(RecordOriginalCapital, pPlayer);
	if not bRecorded and not bCapitalRecordWarned then
		bCapitalRecordWarned = true;
		print("Rose AI: Victory pick original capital record failed: " .. string.gsub(tostring(sRecordError), "%%", " percent "));
	end
	if not IsEligibleAIPlayer(pPlayer) then
		-- Clear any pick left from a period when this slot was an eligible AI.
		ClearProperty(pPlayer, PICK);
		ClearProperty(pPlayer, CHECK_TURN);
		ClearProperty(pPlayer, CHECK_RELIGION);
		ClearProperty(pPlayer, DROPPED);
		-- RELIGION_LOST stays: the engine's disqualifier stays with the player.
		return;
	end
	local iTurn = Game.GetCurrentGameTurn();
	local iEra = GetPlayerEraIndex(pPlayer);
	local iFirst = GetEraIndex(PICK_FIRST_ERA);
	local bScored = iEra ~= nil and iFirst ~= nil and iEra >= iFirst;
	local eReligion = GetFoundedReligion(pPlayer);
	UpdateReligionLost(pPlayer, eReligion);
	local kReligious = tVictoryByKey.RELIGIOUS;
	local bReligiousOpen = CanPursue(kReligious, iPlayerID, pPlayer, eReligion);

	-- Picks by rule; the first turn after one runs a scored check.
	if bReligiousOpen and PlayerHasLeaderTrait(iPlayerID, tReligiousTraits) then
		ClearProperty(pPlayer, CHECK_TURN);
		SetPick(pPlayer, "RELIGIOUS", "religious leader");
		return;
	end
	if not bScored then
		ClearProperty(pPlayer, CHECK_TURN);
		if bReligiousOpen and eReligion ~= nil then
			SetPick(pPlayer, "RELIGIOUS", "founded a religion before the " .. PICK_FIRST_ERA);
		else
			SetPick(pPlayer, nil, "before the " .. PICK_FIRST_ERA);
		end
		return;
	end

	local sCurrent = ReadPick(pPlayer);
	local iLast = pPlayer:GetProperty(CHECK_TURN);
	local bCurrentLost = sCurrent ~= nil
		and not CanPursue(tVictoryByKey[sCurrent], iPlayerID, pPlayer, eReligion);
	-- A religion founded since the last check opens Religious: score it now.
	local bNewReligion = eReligion ~= nil and pPlayer:GetProperty(CHECK_RELIGION) ~= 1;
	if type(iLast) == "number" and iTurn - iLast < GetCheckTurns() and not bCurrentLost and not bNewReligion then
		return;
	end

	local tScores, sScores = ScoreVictories(iPlayerID, pPlayer, iEra, eReligion);
	-- A victory in its restart hold is left out (it could not start, so the AI
	-- would run none). When only held victories score, a running pick stays until
	-- the next check; with no running pick, the best held one is picked and starts
	-- when its hold ends.
	local tDropped = ReadDropped(pPlayer, iTurn);
	local tOpen, tHeld = {}, {};
	for _, kVictory in ipairs(tVictories) do
		local sKey = kVictory.sKey;
		if tScores[sKey] ~= nil then
			if tDropped[sKey] ~= nil then
				table.insert(tHeld, sKey .. " held until turn " .. (tDropped[sKey] + RESTART_HOLD_TURNS));
			else
				tOpen[sKey] = tScores[sKey];
			end
		end
	end
	local sCurrentKept = not bCurrentLost and sCurrent or nil;
	local sPick, sWhy = ChoosePick(tOpen, sCurrentKept);
	if sPick == nil then
		local sHeld, sHeldWhy = ChoosePick(tScores, nil);
		if sHeld ~= nil and sCurrentKept ~= nil then
			sPick, sWhy = sCurrentKept, "kept until a held victory can start";
		elseif sHeld ~= nil then
			sPick, sWhy = sHeld, sHeldWhy;
		end
	end
	if #tHeld > 0 then sWhy = sWhy .. "; " .. table.concat(tHeld, ", "); end
	pPlayer:SetProperty(CHECK_TURN, iTurn);
	if (pPlayer:GetProperty(CHECK_RELIGION) == 1) ~= (eReligion ~= nil) then
		pPlayer:SetProperty(CHECK_RELIGION, eReligion ~= nil and 1 or nil);
	end
	print("Rose AI: Victory scores player " .. iPlayerID .. " turn " .. iTurn
		.. " era " .. iEra .. ": " .. sScores .. "; pick " .. tostring(sPick) .. " (" .. sWhy .. ")");
	SetPick(pPlayer, sPick, bCurrentLost and ("can no longer pursue " .. sCurrent .. "; " .. sWhy) or sWhy);
end

-- ============================================================================
-- Strategy conditions: Forbidden rows, so these answer "block it now?"; any
-- error forbids (ForbidUnlessActive). They read only the stored pick.
-- ============================================================================
local function IsPicked(iPlayerID, sKey)
	local pPlayer = Players[iPlayerID];
	return IsEligibleAIPlayer(pPlayer) and ReadPick(pPlayer) == sKey;
end

-- Filled in only after everything above has loaded; see RegisterForbidCallback.
for _, kVictory in ipairs(tVictories) do
	local sKey = kVictory.sKey;
	local function IsActive(iPlayerID, iThreshold)
		return IsPicked(iPlayerID, sKey);
	end
	tForbidStrategy["RoseForbidStrategy" .. kVictory.sCallback] = function(iPlayerID, iThreshold)
		return ForbidUnlessActive(IsActive, iPlayerID, iThreshold);
	end
end

for sCallback, sKey in pairs({ ScienceFocus = "SCIENCE", CultureFocus = "CULTURE" }) do
	local function IsActive(iPlayerID, iThreshold)
		if not IsPicked(iPlayerID, sKey) then return false; end
		local iEra = GetPlayerEraIndex(Players[iPlayerID]);
		local iFirst = GetEraIndex(FOCUS_FIRST_ERA);
		return iEra ~= nil and iFirst ~= nil and iEra >= iFirst;
	end
	tForbidStrategy["RoseForbidStrategy" .. sCallback] = function(iPlayerID, iThreshold)
		return ForbidUnlessActive(IsActive, iPlayerID, iThreshold);
	end
end

RoseMod.UpdateVictoryPick = UpdateVictoryPick;
