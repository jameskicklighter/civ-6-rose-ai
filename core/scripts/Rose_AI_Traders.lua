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
-- Between the two, the stuck Trader replacement: a Trader whose route order
-- (MAKE_TRADE_ROUTE at the front of its queue) has not started for
-- REBASE_IDLE_TURNS turn starts on an own city's tile, with moves left, cannot
-- act on that order and never clears it (a Trader the AI bought). While a
-- route slot is free it is removed and a fresh Trader of its type is made, in
-- its city when that city can start a route and is no hub, else by the
-- rebase's own target rule, with its moves given back. A replacement stuck
-- again before it ever travelled a route is not replaced again. Each step leaves
-- the others' Traders alone: the rebases move only Traders with no operation,
-- the replacement only Traders with a route order, and a fresh Trader is no
-- part of this pass.
-- Every read is synchronized game state, in the engine's unit and city order;
-- Lua memory only gates prints. State: ROSE_TRADER_IDLE on the unit
-- ("x@y@turn": the plot and the first turn start it was seen idle there),
-- ROSE_TRADER_STALE on the unit (the same for a route order waiting on an own
-- city's tile), ROSE_TRADER_REPLACED on a fresh Trader (the turn it was made;
-- cleared once it travels a route),
-- ROSE_TRADER_REBASE_OFF on the game (1 once a restore failed),
-- ROSE_TRADER_HUB_OFF on the game (1 once a hub placement ended a route),
-- ROSE_TRADER_REPLACE_OFF on the game (1 once a replacement went wrong).
-- AGENTS.md "Trader rebase".
-- ============================================================================

local IsEligibleAIPlayer = RoseMod.IsEligibleAIPlayer;
local GetAliveCityOwners = RoseMod.GetAliveCityOwners;
local GetUnitOperationName = RoseMod.GetUnitOperationName;
local ROSE_VERBOSE_LOGS = RoseMod.VerboseLogs;

local IDLE = "ROSE_TRADER_IDLE";
local STALE = "ROSE_TRADER_STALE";
local REPLACED = "ROSE_TRADER_REPLACED";
local REBASE_IDLE_TURNS = 3;
local ROUTE_OPERATION = "UNITOPERATION_MAKE_TRADE_ROUTE";
-- A route order waiting this many turn starts counts as waiting in the
-- verbose slot line, printed every SLOT_LINE_TURNS turns.
local SLOT_LINE_WAITING_TURNS = 2;
local SLOT_LINE_TURNS = 5;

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
-- Game property set once a replacement ended a route, lost the Trader or left
-- the fresh one with no moves: only the replacement stops, for the rest of the
-- game.
local REPLACE_OFF = "ROSE_TRADER_REPLACE_OFF";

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

-- A plot record (IDLE or STALE) as x, y, first turn; nil when absent or
-- malformed.
local function ReadRecord(pUnit, sKey)
	local sRecord = pUnit:GetProperty(sKey);
	local sX, sY, sTurn = string.match(type(sRecord) == "string" and sRecord or "", "^(%d+)@(%d+)@(%d+)$");
	if sX == nil then return nil; end
	return tonumber(sX), tonumber(sY), tonumber(sTurn);
end

local function ReadIdle(pUnit)
	return ReadRecord(pUnit, IDLE);
end

local function ClearIdle(pUnit)
	if pUnit:GetProperty(IDLE) ~= nil then pUnit:SetProperty(IDLE, nil); end
end

local function ClearStale(pUnit)
	if pUnit:GetProperty(STALE) ~= nil then pUnit:SetProperty(STALE, nil); end
end

-- A Trader with a route order (MAKE_TRADE_ROUTE at the front of its queue),
-- moves left, on an own city's tile counts the turn starts it has waited there
-- on its STALE record, restarted on another plot; any other Trader loses the
-- record. A Trader seen with its route order off every own city's tile is
-- travelling a route, so a replaced one loses ROSE_TRADER_REPLACED and may be
-- replaced again if a later route leaves it stuck (one stuck from the start
-- never leaves its city's tile). Returns { Unit, City, Streak } for a waiting
-- Trader, else nil.
local function TrackStale(iPlayerID, pUnit, iTurn)
	local pCity = nil;
	if GetUnitOperationName(pUnit) == ROUTE_OPERATION then
		local pOn = CityManager.GetCityAt(pUnit:GetX(), pUnit:GetY());
		if pOn ~= nil and pOn:GetOwner() ~= iPlayerID then pOn = nil; end
		if pOn == nil and pUnit:GetProperty(REPLACED) ~= nil then pUnit:SetProperty(REPLACED, nil); end
		local iLeft = pUnit:GetMovesRemaining();
		if pOn ~= nil and type(iLeft) == "number" and iLeft > 0 then pCity = pOn; end
	end
	if pCity == nil then ClearStale(pUnit); return nil; end
	local iUnitX, iUnitY = pUnit:GetX(), pUnit:GetY();
	local iSeenX, iSeenY, iSince = ReadRecord(pUnit, STALE);
	if iSeenX ~= iUnitX or iSeenY ~= iUnitY or iSince > iTurn then
		iSince = iTurn;
		pUnit:SetProperty(STALE, iUnitX .. "@" .. iUnitY .. "@" .. iTurn);
	end
	return { Unit = pUnit, City = pCity, Streak = iTurn - iSince + 1 };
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

-- Whether the stuck Trader replacement is switched off; true when unreadable.
local function IsReplaceOff()
	local bOk, vOff = pcall(function() return Game:GetProperty(REPLACE_OFF); end);
	if not bOk then Warn("replacement switch read", vOff, "no stuck Trader replacement"); return true; end
	return vOff == 1;
end

-- Routes running and the route capacity; nil, nil and the error when
-- unreadable.
local function ReadRouteSlots(pPlayer)
	local bOk, vRoutes, vCapacity = pcall(function()
		local pTrade = pPlayer:GetTrade();
		return pTrade:CountOutgoingRoutes(), pTrade:GetOutgoingRouteCapacity();
	end);
	if not bOk then return nil, nil, vRoutes; end
	if type(vRoutes) ~= "number" or type(vCapacity) ~= "number" then
		return nil, nil, "routes " .. tostring(vRoutes) .. ", capacity " .. tostring(vCapacity);
	end
	return vRoutes, vCapacity;
end

-- Switches the replacement off for the rest of the game, with one line.
local function SwitchReplaceOff(sWhy)
	Game:SetProperty(REPLACE_OFF, 1);
	print("Rose AI: Stuck Trader replacement off for this game: " .. string.gsub(sWhy, "%%", " percent "));
end

-- The stuck Trader replacement. A Trader whose route order has waited
-- REBASE_IDLE_TURNS turn starts on an own city's tile (tStuck, unit order) is
-- removed and a fresh Trader of its type made, while a route slot is free (less
-- the hub placements and the idle Traders expected to leave now, as the rebase
-- counts them), at most one per city tile a turn. Target: its own city when
-- that city can start a route, is no hub, took no Trader this turn and its
-- tile holds no other unit of its formation; else the rebase's rule over the
-- other own cities (most routes it can start, ties to the earlier city, free
-- tile, not taken, a hub only when no other city qualifies), and its own hub
-- last. The fresh Trader gets its moves back so the planner sends it this
-- turn, and ROSE_TRADER_REPLACED, so it is not replaced again until it has
-- travelled a route (TrackStale clears the mark). It runs only
-- while every route running has a Trader that reads busy (a stuck Trader on a
-- route would end it), and switches itself off for the game (REPLACE_OFF) when
-- removing a Trader ended a route, the fresh Trader was not made, or it has no
-- moves. kTurn holds the pass's shared state: Busy (Traders neither idle nor
-- stuck), HubPlaced, Taken (city IDs given a Trader this turn), Hubs(),
-- Routes(city), FreeAfterFresh(free), TradeManager().
-- Returns the Traders replaced, and true when nothing more may run this turn.
local function UpdateStuckReplacement(iPlayerID, pPlayer, iTurn, tStuck, kTurn)
	if IsReplaceOff() or IsRebaseOff() then return 0, false; end

	-- Verbose: why a stuck Trader stays, at its first candidate turn and every 10th.
	local function ReportSkip(kStuck, sWhy)
		if not ROSE_VERBOSE_LOGS then return; end
		if kStuck.Streak ~= REBASE_IDLE_TURNS and kStuck.Streak % 10 ~= 0 then return; end
		print("Rose AI: Stuck Trader replacement skipped player " .. iPlayerID .. " turn " .. iTurn
			.. " unit " .. kStuck.Unit:GetID() .. " in " .. tostring(kStuck.City:GetName())
			.. " waiting " .. kStuck.Streak .. " turn starts: " .. sWhy);
	end

	-- A fresh Trader stuck before it ever travelled a route stays: printed at its
	-- first candidate turn.
	local tReplace = {};
	for _, kStuck in ipairs(tStuck) do
		local vReplaced = kStuck.Unit:GetProperty(REPLACED);
		if vReplaced == nil then
			table.insert(tReplace, kStuck);
		elseif kStuck.Streak == REBASE_IDLE_TURNS then
			print("Rose AI: Stuck Trader not replaced again player " .. iPlayerID .. " turn " .. iTurn
				.. " unit " .. kStuck.Unit:GetID() .. " in " .. tostring(kStuck.City:GetName())
				.. ": made on turn " .. tostring(vReplaced) .. ", it has not travelled a route since, and its route order has not started for "
				.. kStuck.Streak .. " turn starts");
		else
			ReportSkip(kStuck, "already replaced once (turn " .. tostring(vReplaced) .. ")");
		end
	end
	if #tReplace == 0 then return 0, false; end

	-- Neither restore call: nothing is removed.
	local fnRestore = GetRestoreMoves();
	if fnRestore == nil then
		Warn("replacement move restore read", "no RestoreMovementToFormation or RestoreMovement", "no stuck Trader replacement");
		return 0, false;
	end
	local iRunning, iCapacity, vError = ReadRouteSlots(pPlayer);
	if iRunning == nil then Warn("replacement route slot read", vError, "no stuck Trader replacement"); return 0, false; end
	if kTurn.Busy < iRunning then
		Warn("replacement busy Trader count", kTurn.Busy .. " Traders busy for " .. iRunning .. " routes running",
			"a Trader on a route may read as stuck, so no stuck Trader replacement while that lasts");
		return 0, false;
	end
	local iFree = iCapacity - iRunning - kTurn.HubPlaced;
	if iFree <= 0 then
		for _, kStuck in ipairs(tReplace) do ReportSkip(kStuck, "no free route slot"); end
		return 0, false;
	end
	if kTurn.TradeManager() == nil then return 0, false; end
	iFree = kTurn.FreeAfterFresh(iFree);

	local tTaken, tHubs = kTurn.Taken, kTurn.Hubs();
	local iReplaced = 0;
	for _, kStuck in ipairs(tReplace) do
		local pUnit, pCity = kStuck.Unit, kStuck.City;
		local iCityID = pCity:GetID();
		local sFormation = (GameInfo.Units[pUnit:GetType()] or {}).FormationClass;
		local iOwnRoutes = iReplaced < iFree and kTurn.Routes(pCity) or 0;
		if iReplaced >= iFree then
			ReportSkip(kStuck, "no free route slot after the Traders waiting elsewhere");
		elseif iOwnRoutes < 0 then
			ReportSkip(kStuck, "the route check is unreadable");
		else
			local bOwn = iOwnRoutes > 0 and not tTaken[iCityID] and not HasFormationUnit(pCity, pUnit, sFormation);
			local pTarget = nil;
			if bOwn and tHubs[iCityID] == nil then
				pTarget = pCity;
			else
				local pBest, iBest, pHubBest, iHubBest = nil, 0, nil, 0;
				for _, pOther in pPlayer:GetCities():Members() do
					local iOtherID = pOther:GetID();
					if iOtherID ~= iCityID and not tTaken[iOtherID] then
						local iRoutes = kTurn.Routes(pOther);
						if tHubs[iOtherID] ~= nil then
							if iRoutes > iHubBest and not HasFormationUnit(pOther, pUnit, sFormation) then
								pHubBest, iHubBest = pOther, iRoutes;
							end
						elseif iRoutes > iBest and not HasFormationUnit(pOther, pUnit, sFormation) then
							pBest, iBest = pOther, iRoutes;
						end
					end
				end
				pTarget = pBest or pHubBest;
				if pTarget == nil and bOwn then pTarget = pCity; end
			end
			if pTarget == nil then
				ReportSkip(kStuck, "no own city can start a route and has a free tile");
			else
				local iUnitID, iFromX, iFromY = pUnit:GetID(), pUnit:GetX(), pUnit:GetY();
				local sUnitType = GameInfo.Units[pUnit:GetType()].UnitType;
				local iRoutesBefore = iRunning;
				-- Kill with one argument removes the unit at once; nothing reads pUnit
				-- from here on, so a deferred removal is safe too (the fresh Trader
				-- may then land beside the tile, which is printed).
				local bKilled, vKillError = pcall(UnitManager.Kill, pUnit);
				if not bKilled then
					SwitchReplaceOff("removing unit " .. iUnitID .. " in " .. tostring(pCity:GetName())
						.. " failed (" .. tostring(vKillError) .. ")");
					return iReplaced, true;
				end
				tTaken[pTarget:GetID()] = true;
				local iRoutesAfter = ReadRouteSlots(pPlayer);
				local bMade, vNew = pcall(UnitManager.InitUnit, iPlayerID, sUnitType, pTarget:GetX(), pTarget:GetY());
				local pNew = bMade and vNew or nil;
				local sOff = nil;
				if iRoutesAfter ~= nil and iRoutesAfter < iRoutesBefore then
					sOff = "removing unit " .. iUnitID .. " in " .. tostring(pCity:GetName())
						.. " ended a route (routes running " .. iRoutesBefore .. " before, " .. iRoutesAfter
						.. " after), so a Trader on a route can read as stuck";
				end
				if pNew == nil then
					print("Rose AI: Stuck Trader removed player " .. iPlayerID .. " turn " .. iTurn
						.. " unit " .. iUnitID .. " in " .. tostring(pCity:GetName()) .. " (" .. iFromX .. "," .. iFromY
						.. "); no new Trader made at " .. tostring(pTarget:GetName()));
					sOff = sOff or ("no new Trader was made for unit " .. iUnitID .. " ("
						.. tostring(bMade and "InitUnit returned " .. tostring(vNew) or vNew) .. "), so that Trader is lost");
				else
					local bRestored, sRestoreError = pcall(fnRestore, pNew);
					local iMoves = pNew:GetMovesRemaining();
					pNew:SetProperty(REPLACED, iTurn);
					local iNewX, iNewY = pNew:GetX(), pNew:GetY();
					print("Rose AI: Stuck Trader replaced player " .. iPlayerID .. " turn " .. iTurn
						.. " unit " .. iUnitID .. " in " .. tostring(pCity:GetName()) .. " (" .. iFromX .. "," .. iFromY
						.. ") after " .. kStuck.Streak .. " turn starts with a route order that never started; new unit "
						.. pNew:GetID() .. " at " .. tostring(pTarget:GetName()) .. " (" .. pTarget:GetX() .. "," .. pTarget:GetY()
						.. ") moves " .. tostring(iMoves)
						.. ((iNewX ~= pTarget:GetX() or iNewY ~= pTarget:GetY()) and "; landed at " .. iNewX .. "," .. iNewY or ""));
					iReplaced = iReplaced + 1;
					if not bRestored or type(iMoves) ~= "number" or iMoves <= 0 then
						sOff = sOff or ("new unit " .. pNew:GetID() .. " has no moves after the restore ("
							.. tostring(bRestored and "moves " .. tostring(iMoves) or sRestoreError)
							.. "), so it may keep a route order it cannot start");
					end
				end
				if sOff ~= nil then
					SwitchReplaceOff(sOff);
					return iReplaced, true;
				end
				iRunning = iRoutesAfter or iRunning;
			end
		end
	end
	return iReplaced, false;
end

local function UpdateTraderRebase(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if not IsEligibleAIPlayer(pPlayer) then return; end
	local iTurn = Game.GetCurrentGameTurn();

	-- Idle streaks of every idle Trader, and stale streaks of every Trader
	-- whose route order waits on an own city's tile (the two never overlap: an
	-- idle Trader has no operation).
	local tIdle, tStale = {}, {};
	local bInCity = false;
	local iTraders = 0;
	for _, pUnit in pPlayer:GetUnits():Members() do
		if tTraderUnitTypes[pUnit:GetType()] == true then
			iTraders = iTraders + 1;
			local bIdle, pCity = ReadIdleCity(iPlayerID, pUnit);
			if not bIdle then
				ClearIdle(pUnit);
				local kStale = TrackStale(iPlayerID, pUnit, iTurn);
				if kStale ~= nil then table.insert(tStale, kStale); end
			else
				ClearStale(pUnit);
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

	-- Verbose: the player's route slots and Traders every SLOT_LINE_TURNS turns
	-- (print only).
	if ROSE_VERBOSE_LOGS and iTurn % SLOT_LINE_TURNS == 0 then
		local iRoutes, iCapacity, vError = ReadRouteSlots(pPlayer);
		if iRoutes == nil then
			Warn("slot line read", vError, "no slot line");
		else
			local iWaiting = 0;
			for _, kStale in ipairs(tStale) do
				if kStale.Streak >= SLOT_LINE_WAITING_TURNS then iWaiting = iWaiting + 1; end
			end
			print("Rose AI: Trade slots turn " .. iTurn .. " player " .. iPlayerID .. ": routes " .. iRoutes
				.. "/capacity " .. iCapacity .. "; Traders " .. iTraders .. " (idle " .. #tIdle .. ", waiting " .. iWaiting
				.. ", other " .. (iTraders - #tIdle - iWaiting) .. ")");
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
	-- The stuck Traders, in unit order.
	local tStuck = {};
	for _, kStale in ipairs(tStale) do
		if kStale.Streak >= REBASE_IDLE_TURNS then table.insert(tStuck, kStale); end
	end

	-- The trade manager, read at most once this turn (nil when unreadable).
	local pTradeManager, bManagerRead = nil, false;
	local function TradeManager()
		if not bManagerRead then
			bManagerRead = true;
			local bOk, vManager = pcall(function() return Game.GetTradeManager(); end);
			if not bOk or vManager == nil then Warn("trade manager read", vManager); else pTradeManager = vManager; end
		end
		return pTradeManager;
	end
	-- Routes each own city can start, read once this turn (-1 unreadable), after
	-- the trade manager. Each check is a path search, so a count stops at iLimit,
	-- more than any decision reads (a city takes at most one rebase or
	-- replacement a turn, and its waiting Traders come off the free slots);
	-- higher counts only change which city is preferred. The sum over tWaiting
	-- does not depend on its order.
	local iLimit = #tCandidates + #tStuck;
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
	local function FreeAfterFresh(iFree)
		for _, pCity in pPlayer:GetCities():Members() do
			local iFresh = tFresh[pCity:GetID()];
			if iFresh ~= nil and Routes(pCity) > 0 then
				iFree = iFree - math.min(iFresh, Routes(pCity));
			end
		end
		return iFree;
	end

	-- The stuck Trader replacement next: its cities take no other Trader this
	-- turn and each fresh Trader takes a free slot. Killed Traders are not in
	-- tIdle, and fresh ones are not in this pass, so the rebase below never
	-- sees either.
	local iReplaced = 0;
	if #tStuck > 0 then
		local bStop;
		iReplaced, bStop = UpdateStuckReplacement(iPlayerID, pPlayer, iTurn, tStuck, {
			Busy = iTraders - #tIdle - #tStuck, HubPlaced = iHubPlaced, Taken = tTaken, Hubs = Hubs,
			Routes = Routes, FreeAfterFresh = FreeAfterFresh, TradeManager = TradeManager });
		if bStop then return; end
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
	if TradeManager() == nil then return; end
	iFree = FreeAfterFresh(iFree);

	local iRebased = iHubPlaced + iReplaced;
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
