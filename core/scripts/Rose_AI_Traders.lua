-- ============================================================================
-- Rose AI: Trader rebase. The engine plans a route only from the city an idle
-- Trader stands in, never repeats a city pair and never rebases, so Traders
-- pile up idle in a city whose destinations are used up. At each AI turn start
-- (PlayerTurnStartComplete, after moves are restored and before the AI acts) a
-- Trader idle with no operation for REBASE_IDLE_TURNS turn starts, in an own
-- city that can start no route or outside every own city, is placed while a
-- route slot is free in the own city with the most routes left whose tile holds
-- no other civilian (UnitManager.PlaceUnit enforces stacking, which a human
-- rebase skips), and its moves are given back so the planner sends it this
-- turn: a Trader left with no moves gets a MAKE_TRADE_ROUTE operation that
-- cannot start and never clears. It has idled for turns already, so this is the
-- timing of a human who rebased it on an earlier idle turn. Idle Traders
-- already waiting in a city count against its routes and the free slots.
-- Before that, the hub rebase: a Trader idle in a hub (an own city with a
-- completed Government Plaza) can never route into it, so at its first idle
-- turn start it is placed the same way in the own city nearest the hub that
-- can still start a route into the hub, while a route slot is free; the
-- rebase after it places a Trader in a hub only when no other city qualifies.
-- Every read is synchronized game state. State: ROSE_TRADER_IDLE on the unit
-- ("x@y@turn": the plot and the first turn start it was seen idle there),
-- ROSE_TRADER_REBASE_OFF on the game (1 once a restore failed),
-- ROSE_TRADER_HUB_OFF on the game (1 once a hub placement ended a route).
-- AGENTS.md "Trader rebase".
-- ============================================================================

local IsEligibleAIPlayer = RoseMod.IsEligibleAIPlayer;
local GetAliveCityOwners = RoseMod.GetAliveCityOwners;
local GetUnitOperationName = RoseMod.GetUnitOperationName;
local ROSE_VERBOSE_LOGS = RoseMod.VerboseLogs;

local IDLE = "ROSE_TRADER_IDLE";
local REBASE_IDLE_TURNS = 3;

local tTraderUnitTypes = {};
for kUnit in GameInfo.Units() do
	if kUnit.MakeTradeRoute == true or kUnit.MakeTradeRoute == 1 then
		tTraderUnitTypes[kUnit.Index] = true;
	end
end

-- The Government Plaza district (it has no unique replacement); nil without
-- the row, which leaves the hub rebase off.
local iPlazaDistrict = nil;
if GameInfo.Districts ~= nil and GameInfo.Districts["DISTRICT_GOVERNMENT"] ~= nil then
	iPlazaDistrict = GameInfo.Districts["DISTRICT_GOVERNMENT"].Index;
end

-- Game property set once a placed Trader did not get its moves back: it would
-- keep a route operation that cannot start, so no further Trader is placed in
-- this game. Synchronized and saved, so every machine agrees after a reload.
local REBASE_OFF = "ROSE_TRADER_REBASE_OFF";
-- Game property set once placing a hub Trader ended a route (a Trader on a
-- route read as idle): only the hub rebase stops, for the rest of the game.
local HUB_OFF = "ROSE_TRADER_HUB_OFF";

-- The first failure of each kind is printed once; the rebase then skips.
local tWarned = {};
local function Warn(sKind, vError, sEffect)
	if tWarned[sKind] then return; end
	tWarned[sKind] = true;
	print("Rose AI: Trader rebase " .. sKind .. " failed; " .. (sEffect or "no rebase") .. ": "
		.. string.gsub(tostring(vError), "%%", " percent "));
end

-- Whether the rebase is switched off; true when unreadable.
local function IsRebaseOff()
	local bOk, vOff = pcall(function() return Game:GetProperty(REBASE_OFF); end);
	if not bOk then Warn("switch read", vOff); return true; end
	return vOff == 1;
end

-- The idle record as x, y, first turn; nil when absent or malformed.
local function ReadIdle(pUnit)
	local sIdle = pUnit:GetProperty(IDLE);
	local sX, sY, sTurn = string.match(type(sIdle) == "string" and sIdle or "", "^(%d+)@(%d+)@(%d+)$");
	if sX == nil then return nil; end
	return tonumber(sX), tonumber(sY), tonumber(sTurn);
end

local function ClearIdle(pUnit)
	if pUnit:GetProperty(IDLE) ~= nil then pUnit:SetProperty(IDLE, nil); end
end

-- Whether a Trader idles (no operation, moves left), and the own city it idles
-- in (nil outside every own city).
local function ReadIdleCity(iPlayerID, pUnit)
	if GetUnitOperationName(pUnit) ~= "" then return false, nil; end
	local iMoves = pUnit:GetMovesRemaining();
	if type(iMoves) ~= "number" or iMoves <= 0 then return false, nil; end
	local pCity = CityManager.GetCityAt(pUnit:GetX(), pUnit:GetY());
	if pCity ~= nil and pCity:GetOwner() ~= iPlayerID then pCity = nil; end
	return true, pCity;
end

-- Whether pCity's tile holds a unit of sFormation other than pUnit (PlaceUnit
-- would put pUnit on another plot); true when unreadable.
local function HasFormationUnit(pCity, pUnit, sFormation)
	local bOk, vHas = pcall(function()
		for _, pOther in ipairs(Units.GetUnitsInPlot(Map.GetPlot(pCity:GetX(), pCity:GetY()))) do
			local kOther = GameInfo.Units[pOther:GetType()];
			if kOther ~= nil and kOther.FormationClass == sFormation
				and (pOther:GetID() ~= pUnit:GetID() or pOther:GetOwner() ~= pUnit:GetOwner()) then
				return true;
			end
		end
		return false;
	end);
	if not bOk then Warn("tile unit read", vHas); return true; end
	return vHas == true;
end

-- Routes pCity could start now, by the engine's own test over every alive
-- major's and city-state's city, counted up to iLimit. CanStartRoute runs the
-- trade pathfinder (range, refuel, a civilization's land-route ban) and is
-- false while every route slot is in use; it needs its fifth argument in
-- gameplay Lua, or it answers false. Nil when unreadable.
local function CountDestinations(pTradeManager, pCity, iLimit)
	local bOk, vCount = pcall(function()
		local iOrigin, iOriginCity = pCity:GetOwner(), pCity:GetID();
		local iCount = 0;
		for _, pDest in ipairs(GetAliveCityOwners()) do
			local iDest = pDest:GetID();
			for _, pDestCity in pDest:GetCities():Members() do
				local iDestCity = pDestCity:GetID();
				if (iDest ~= iOrigin or iDestCity ~= iOriginCity)
					and pTradeManager:CanStartRoute(iOrigin, iOriginCity, iDest, iDestCity, true) == true then
					iCount = iCount + 1;
					if iCount >= iLimit then return iCount; end
				end
			end
		end
		return iCount;
	end);
	if not bOk then Warn("route check", vCount); return nil; end
	return vCount;
end

-- Free outgoing route slots, or nil when unreadable.
local function CountFreeRoutes(pPlayer)
	local bOk, vFree = pcall(function()
		local pTrade = pPlayer:GetTrade();
		return pTrade:GetOutgoingRouteCapacity() - pTrade:CountOutgoingRoutes();
	end);
	if not bOk or type(vFree) ~= "number" then Warn("route slot read", vFree); return nil; end
	return vFree;
end

-- The call that gives a placed Trader its moves back: RestoreMovementToFormation
-- (used by Firaxis gameplay scripts; PlaceUnit moves the whole formation), else
-- RestoreMovement; nil when neither exists.
local function GetRestoreMoves()
	if type(UnitManager.RestoreMovementToFormation) == "function" then return UnitManager.RestoreMovementToFormation; end
	if type(UnitManager.RestoreMovement) == "function" then return UnitManager.RestoreMovement; end
	return nil;
end

-- Places pUnit on pTarget's tile and gives its moves back (both rebases).
-- Returns whether it landed there, and whether the rebase was switched off
-- because its moves did not come back (the caller then stops for this turn).
-- PlaceUnit ends the moves even when it fails, so a Trader not placed waits a
-- turn with none. The idle record is cleared either way.
local function PlaceTrader(pUnit, pTarget, fnRestore)
	UnitManager.PlaceUnit(pUnit, pTarget:GetX(), pTarget:GetY());
	local bPlaced = pUnit:GetX() == pTarget:GetX() and pUnit:GetY() == pTarget:GetY();
	local bSwitchOff = false;
	if bPlaced then
		local bRestored, sError = pcall(fnRestore, pUnit);
		local iMoves = pUnit:GetMovesRemaining();
		if not bRestored or type(iMoves) ~= "number" or iMoves <= 0 then
			bSwitchOff = true;
			Game:SetProperty(REBASE_OFF, 1);
			print("Rose AI: Trader rebase off for this game: unit " .. pUnit:GetID()
				.. " has no moves after placing ("
				.. string.gsub(tostring(bRestored and "moves " .. tostring(iMoves) or sError), "%%", " percent ")
				.. "), so it may keep a route it cannot start");
		end
	end
	ClearIdle(pUnit);
	return bPlaced, bSwitchOff;
end

-- Whether a Plaza is pillaged; false when the district has no IsPillaged (not
-- known to exist in gameplay Lua) or the read fails (printed once).
local function IsPlazaPillaged(pDistrict)
	local bOk, vPillaged = pcall(function()
		if type(pDistrict.IsPillaged) ~= "function" then return false; end
		return pDistrict:IsPillaged();
	end);
	if not bOk then Warn("Plaza pillage read", vPillaged, "pillage ignored"); return false; end
	return vPillaged == true;
end

-- The hubs: own cities with a completed, unpillaged Government Plaza (one per
-- civilization), by city ID; nil when unreadable.
-- City:GetDistricts():Members() is missing in gameplay Lua, so each Plaza is
-- matched to its city through District:GetCity() against the own cities.
local function ReadHubs(pPlayer)
	local bOk, vHubs = pcall(function()
		local iOwner = pPlayer:GetID();
		local tCities = {};
		for _, pCity in pPlayer:GetCities():Members() do tCities[pCity:GetID()] = pCity; end
		local tHubs = {};
		for _, pDistrict in pPlayer:GetDistricts():Members() do
			if pDistrict:GetType() == iPlazaDistrict and pDistrict:IsComplete() == true
				and not IsPlazaPillaged(pDistrict) then
				local pCity = pDistrict:GetCity();
				if pCity ~= nil and pCity:GetOwner() == iOwner and tCities[pCity:GetID()] ~= nil then
					tHubs[pCity:GetID()] = tCities[pCity:GetID()];
				end
			end
		end
		return tHubs;
	end);
	if not bOk then Warn("hub read", vHubs, "no hub rebase, and the rebase may place a Trader in a hub"); return nil; end
	return vHubs;
end

-- Whether the hub rebase is switched off; true when unreadable.
local function IsHubOff()
	local bOk, vOff = pcall(function() return Game:GetProperty(HUB_OFF); end);
	if not bOk then Warn("hub switch read", vOff, "no hub rebase"); return true; end
	return vOff == 1;
end

-- Routes running from the player's cities, or nil when unreadable.
local function CountRunningRoutes(pPlayer)
	local bOk, vRoutes = pcall(function() return pPlayer:GetTrade():CountOutgoingRoutes(); end);
	if not bOk or type(vRoutes) ~= "number" then Warn("route count read", vRoutes, "no hub rebase"); return nil; end
	return vRoutes;
end

-- The hub rebase. A Trader idle in a hub, from its first idle turn start, is
-- placed in the own city nearest that hub (ties to the earlier city) that can
-- start a route into it now, whose tile holds no unit of its formation and
-- that took no Trader this turn, while a slot is free (a hub Trader would take
-- one anyway). Nearest: one route check per city and hub at most, most often
-- one or two, where counting each city's routes would run many path searches.
-- Acting on the first idle turn start trusts that a Trader running
-- a route never reads as idle, so the step skips the turn when fewer Traders
-- read busy (iNotIdle) than routes run, and switches itself off for the game
-- (HUB_OFF) when placing a Trader ends a route.
-- Returns the Traders placed, and true when no rebase may follow this turn.
-- tTaken is shared with the rebase below; tHandled gets every Trader this
-- tried to place, which the rebase below leaves alone.
local function UpdateHubRebase(iPlayerID, pPlayer, iTurn, tHubs, tIdle, iNotIdle, tTaken, tHandled)
	local tHubCandidates = {};
	for _, kIdle in ipairs(tIdle) do
		if kIdle.City ~= nil and tHubs[kIdle.City:GetID()] ~= nil then table.insert(tHubCandidates, kIdle); end
	end
	if #tHubCandidates == 0 or IsRebaseOff() or IsHubOff() then return 0, false; end
	local iRunning = CountRunningRoutes(pPlayer);
	if iRunning == nil then return 0, false; end
	if iNotIdle < iRunning then
		Warn("busy Trader count", iNotIdle .. " Traders busy for " .. iRunning .. " routes running",
			"some Traders on a route read as idle, so no hub rebase while that lasts");
		return 0, false;
	end

	-- Verbose: why a hub Trader stays, at its first idle turn start and every 10th.
	local function ReportSkip(kIdle, sWhy)
		if not ROSE_VERBOSE_LOGS then return; end
		if kIdle.Streak ~= 1 and kIdle.Streak % 10 ~= 0 then return; end
		print("Rose AI: Trader hub rebase skipped player " .. iPlayerID .. " turn " .. iTurn
			.. " unit " .. kIdle.Unit:GetID() .. " in " .. tostring(kIdle.City:GetName())
			.. " idle " .. kIdle.Streak .. " turn starts: " .. sWhy);
	end

	local iFree = CountFreeRoutes(pPlayer);
	if iFree == nil then return 0, false; end
	if iFree <= 0 then
		for _, kIdle in ipairs(tHubCandidates) do ReportSkip(kIdle, "no free route slot"); end
		return 0, false;
	end
	local bOk, pTradeManager = pcall(function() return Game.GetTradeManager(); end);
	if not bOk or pTradeManager == nil then Warn("trade manager read", pTradeManager); return 0, false; end

	-- Whether a city can start a route into a hub now (no route on the pair, a
	-- path, a free slot): 1, 0, or -1 unreadable; one path search per pair.
	local tCanRoute = {};
	local function CanRouteInto(pCity, pHub)
		local sPair = pCity:GetID() .. ">" .. pHub:GetID();
		if tCanRoute[sPair] == nil then
			local bRead, vCan = pcall(function()
				return pTradeManager:CanStartRoute(iPlayerID, pCity:GetID(), iPlayerID, pHub:GetID(), true);
			end);
			if not bRead then
				Warn("hub route check", vCan, "that Trader stays in the hub");
				tCanRoute[sPair] = -1;
			else
				tCanRoute[sPair] = vCan == true and 1 or 0;
			end
		end
		return tCanRoute[sPair];
	end

	-- The other own cities by distance to a hub, sorted once per hub this turn.
	local tCities = {};
	for _, pCity in pPlayer:GetCities():Members() do table.insert(tCities, pCity); end
	local tNear = {};
	local function CitiesNear(pHub)
		local iHubID = pHub:GetID();
		if tNear[iHubID] == nil then
			local tOrder = {};
			for iIndex, pCity in ipairs(tCities) do
				if pCity:GetID() ~= iHubID then
					table.insert(tOrder, { City = pCity, Index = iIndex,
						Distance = Map.GetPlotDistance(pHub:GetX(), pHub:GetY(), pCity:GetX(), pCity:GetY()) });
				end
			end
			table.sort(tOrder, function(kA, kB)
				if kA.Distance ~= kB.Distance then return kA.Distance < kB.Distance; end
				return kA.Index < kB.Index;
			end);
			tNear[iHubID] = tOrder;
		end
		return tNear[iHubID];
	end

	local fnRestore = GetRestoreMoves();
	local iPlaced = 0;
	for _, kIdle in ipairs(tHubCandidates) do
		local pUnit, pHub = kIdle.Unit, kIdle.City;
		if iPlaced >= iFree then
			ReportSkip(kIdle, "no free route slot");
		else
			local sFormation = (GameInfo.Units[pUnit:GetType()] or {}).FormationClass;
			local pTarget, bUnreadable = nil, false;
			for _, kNear in ipairs(CitiesNear(pHub)) do
				local pCity = kNear.City;
				if not tTaken[pCity:GetID()] and not HasFormationUnit(pCity, pUnit, sFormation) then
					local iCan = CanRouteInto(pCity, pHub);
					if iCan < 0 then bUnreadable = true; break; end
					if iCan > 0 then pTarget = pCity; break; end
				end
			end
			if bUnreadable then
				ReportSkip(kIdle, "the route check is unreadable");
			elseif pTarget == nil then
				ReportSkip(kIdle, "no other own city can start a route into it and has a free tile");
			elseif fnRestore == nil then
				Warn("move restore read", "no RestoreMovementToFormation or RestoreMovement");
				return iPlaced, true;
			else
				local iRoutesBefore = CountRunningRoutes(pPlayer);
				if iRoutesBefore == nil then return iPlaced, false; end
				local iFromX, iFromY = pUnit:GetX(), pUnit:GetY();
				local bPlaced, bSwitchOff = PlaceTrader(pUnit, pTarget, fnRestore);
				tTaken[pTarget:GetID()] = true;
				tHandled[pUnit:GetID()] = true;
				print("Rose AI: Trader hub rebase player " .. iPlayerID .. " turn " .. iTurn
					.. " unit " .. pUnit:GetID() .. " from " .. tostring(pHub:GetName())
					.. " (" .. iFromX .. "," .. iFromY .. ") to " .. tostring(pTarget:GetName())
					.. " (route into the hub open)"
					.. (bPlaced and "" or "; not placed, now at " .. pUnit:GetX() .. "," .. pUnit:GetY()));
				if bPlaced then iPlaced = iPlaced + 1; end
				-- A route ended by the placement: that Trader was on it, so the idle
				-- test cannot be trusted; the hub rebase stops for the game.
				local iRoutesAfter = CountRunningRoutes(pPlayer);
				if iRoutesAfter ~= nil and iRoutesAfter < iRoutesBefore then
					Game:SetProperty(HUB_OFF, 1);
					print("Rose AI: Trader hub rebase off for this game: placing unit " .. pUnit:GetID()
						.. " ended a route (routes running " .. iRoutesBefore .. " before, " .. iRoutesAfter
						.. " after), so a Trader on a route can read as idle");
					return iPlaced, bSwitchOff;
				end
				if bSwitchOff then return iPlaced, true; end
			end
		end
	end
	return iPlaced, false;
end

local function UpdateTraderRebase(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if not IsEligibleAIPlayer(pPlayer) then return; end
	local iTurn = Game.GetCurrentGameTurn();

	-- Idle streaks of every idle Trader.
	local tIdle = {};
	local bInCity = false;
	local iTraders = 0;
	for _, pUnit in pPlayer:GetUnits():Members() do
		if tTraderUnitTypes[pUnit:GetType()] == true then
			iTraders = iTraders + 1;
			local bIdle, pCity = ReadIdleCity(iPlayerID, pUnit);
			if not bIdle then
				ClearIdle(pUnit);
			else
				local iX, iY = pUnit:GetX(), pUnit:GetY();
				local iIdleX, iIdleY, iFirst = ReadIdle(pUnit);
				if iIdleX ~= iX or iIdleY ~= iY or iFirst > iTurn then
					iFirst = iTurn;
					pUnit:SetProperty(IDLE, iX .. "@" .. iY .. "@" .. iTurn);
				end
				table.insert(tIdle, { Unit = pUnit, City = pCity, Streak = iTurn - iFirst + 1 });
				if pCity ~= nil then bInCity = true; end
			end
		end
	end

	-- The hubs, read at most once this turn ({} without the Plaza row or when
	-- unreadable).
	local tHubs = nil;
	local function Hubs()
		if tHubs == nil then tHubs = iPlazaDistrict ~= nil and ReadHubs(pPlayer) or {}; end
		return tHubs;
	end

	-- The hub rebase first: the cities it gave a Trader take no other this turn,
	-- and each Trader it placed takes a free slot.
	local tTaken, tHandled = {}, {};
	local iHubPlaced = 0;
	if bInCity and iPlazaDistrict ~= nil then
		local bStop;
		iHubPlaced, bStop = UpdateHubRebase(iPlayerID, pPlayer, iTurn, Hubs(), tIdle, iTraders - #tIdle, tTaken, tHandled);
		if bStop then return; end
	end

	-- Every other idle Trader in an own city waits there; those idle long enough,
	-- in a city or outside every own city, are the candidates.
	local tCandidates, tWaiting, tFresh = {}, {}, {};
	for _, kIdle in ipairs(tIdle) do
		if not tHandled[kIdle.Unit:GetID()] then
			local iCityID = kIdle.City ~= nil and kIdle.City:GetID() or nil;
			if iCityID ~= nil then tWaiting[iCityID] = (tWaiting[iCityID] or 0) + 1; end
			if kIdle.Streak >= REBASE_IDLE_TURNS then
				table.insert(tCandidates, kIdle);
			elseif iCityID ~= nil then
				tFresh[iCityID] = (tFresh[iCityID] or 0) + 1;
			end
		end
	end
	if #tCandidates == 0 or IsRebaseOff() then return; end

	local function Where(kCandidate)
		if kCandidate.City ~= nil then return tostring(kCandidate.City:GetName()); end
		return "no own city";
	end

	-- Verbose: why a candidate stays, at its first candidate turn and every 10th.
	local function ReportSkip(kCandidate, sWhy)
		if not ROSE_VERBOSE_LOGS then return; end
		if kCandidate.Streak ~= REBASE_IDLE_TURNS and kCandidate.Streak % 10 ~= 0 then return; end
		print("Rose AI: Trader rebase skipped player " .. iPlayerID .. " turn " .. iTurn
			.. " unit " .. kCandidate.Unit:GetID() .. " in " .. Where(kCandidate)
			.. " idle " .. kCandidate.Streak .. " turn starts: " .. sWhy);
	end

	local iFree = CountFreeRoutes(pPlayer);
	if iFree == nil then return; end
	if iFree <= 0 then
		for _, kCandidate in ipairs(tCandidates) do ReportSkip(kCandidate, "no free route slot"); end
		return;
	end
	local bOk, pTradeManager = pcall(function() return Game.GetTradeManager(); end);
	if not bOk or pTradeManager == nil then Warn("trade manager read", pTradeManager); return; end

	-- Routes each own city can start, read once this turn (-1 unreadable). Each
	-- check is a path search, so a count stops at iLimit, more than any decision
	-- reads (a city takes at most one rebase a turn, and its waiting Traders come
	-- off the free slots); higher counts only change which city is preferred.
	local iLimit = #tCandidates;
	for _, iWaiting in pairs(tWaiting) do iLimit = iLimit + iWaiting; end
	local tRoutes = {};
	local function Routes(pCity)
		local iCityID = pCity:GetID();
		if tRoutes[iCityID] == nil then
			tRoutes[iCityID] = CountDestinations(pTradeManager, pCity, iLimit) or -1;
		end
		return tRoutes[iCityID];
	end
	-- Idle Traders in a city idle for fewer than REBASE_IDLE_TURNS turn starts
	-- are expected to leave now, so they come off the free slots (one idle
	-- longer where routes exist points to routes the planner does not take, not
	-- to a slot about to be used). A city with an idle Trader on its tile is no
	-- target anyway, and a city takes at most one rebase a turn.
	for _, pCity in pPlayer:GetCities():Members() do
		local iFresh = tFresh[pCity:GetID()];
		if iFresh ~= nil and Routes(pCity) > 0 then
			iFree = iFree - math.min(iFresh, Routes(pCity));
		end
	end

	local iRebased = iHubPlaced;
	for _, kCandidate in ipairs(tCandidates) do
		local pUnit, pOrigin = kCandidate.Unit, kCandidate.City;
		local iOriginRoutes = pOrigin ~= nil and Routes(pOrigin) or 0;
		if iOriginRoutes < 0 then
			ReportSkip(kCandidate, "the route check is unreadable");
		elseif iOriginRoutes > 0 then
			ReportSkip(kCandidate, "its city can start " .. iOriginRoutes
				.. (iOriginRoutes >= iLimit and " or more" or "") .. " routes");
		elseif iRebased >= iFree then
			ReportSkip(kCandidate, "no free route slot after the Traders waiting elsewhere");
		else
			local sFormation = (GameInfo.Units[pUnit:GetType()] or {}).FormationClass;
			local tAvoid = Hubs();
			local pTarget, iBest = nil, 0;
			local pHubTarget, iHubBest = nil, 0;
			for _, pCity in pPlayer:GetCities():Members() do
				if pOrigin == nil or pCity:GetID() ~= pOrigin:GetID() then
					local iRoutes = Routes(pCity);
					if tAvoid[pCity:GetID()] ~= nil then
						if iRoutes > iHubBest and not tTaken[pCity:GetID()]
							and not HasFormationUnit(pCity, pUnit, sFormation) then
							pHubTarget, iHubBest = pCity, iRoutes;
						end
					elseif iRoutes > iBest and not tTaken[pCity:GetID()]
						and not HasFormationUnit(pCity, pUnit, sFormation) then
						pTarget, iBest = pCity, iRoutes;
					end
				end
			end
			-- The hub only when no other city qualifies: a Trader there can never
			-- route into it.
			if pTarget == nil then pTarget, iBest = pHubTarget, iHubBest; end
			local fnRestore = GetRestoreMoves();
			if pTarget == nil then
				ReportSkip(kCandidate, "no other own city has a route left and a free tile");
			elseif fnRestore == nil then
				Warn("move restore read", "no RestoreMovementToFormation or RestoreMovement");
				return;
			else
				local iFromX, iFromY = pUnit:GetX(), pUnit:GetY();
				local bPlaced, bSwitchOff = PlaceTrader(pUnit, pTarget, fnRestore);
				tTaken[pTarget:GetID()] = true;
				print("Rose AI: Trader rebase player " .. iPlayerID .. " turn " .. iTurn
					.. " unit " .. pUnit:GetID() .. " from " .. Where(kCandidate)
					.. " (" .. iFromX .. "," .. iFromY .. (pOrigin ~= nil and ", no route it can start" or "")
					.. ") to " .. tostring(pTarget:GetName()) .. " (" .. iBest .. " it can start)"
					.. (bPlaced and "" or "; not placed, now at " .. pUnit:GetX() .. "," .. pUnit:GetY()));
				if bPlaced then iRebased = iRebased + 1; end
				if bSwitchOff then return; end
			end
		end
	end
end

RoseMod.UpdateTraderRebase = UpdateTraderRebase;
