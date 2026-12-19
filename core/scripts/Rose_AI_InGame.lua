-- ============================================================================
-- Rose AI InGame UI bridge: military strength, net Gold income, envoys, Trader
-- details and dead policy slots for the gameplay scripts (ExposedMembers.RoseAI),
-- the policy-modifier audit behind the dead slots, the verbose era score,
-- strategic resource, Magnus hub, purchase and levy lines and the bridge relay that sends the decision readings to every machine. These
-- getters and GameEffects
-- are unavailable in the gameplay context. Hooks: Events.TurnBegin,
-- LocalPlayerTurnBegin, LoadScreenClose, CityMadePurchase, PlayerTurnActivated, the civic/government/policy events and
-- GameCoreEventPublishComplete; no saved state. AGENTS.md "Rose_AI_InGame.lua /
-- Rose_AI_InGame.xml".
-- ============================================================================

print("Rose_AI_InGame: Rose AI: Loading InGame military-strength bridge");

if ExposedMembers.RoseAI == nil then ExposedMembers.RoseAI = {}; end
local RoseAI = ExposedMembers.RoseAI;

-- Per-turn diagnostic output (policy decks, slot lines, audit class changes).
-- Off for release; the standalone Rose Policy Audit (DIAG) mod is the test
-- instrument. Errors always print.
local ROSE_VERBOSE_LOGS = true;

function RoseGetMilitaryStrength(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return nil; end
	local pStats = pPlayer:GetStats();
	if pStats == nil then return nil; end
	return pStats:GetMilitaryStrengthWithoutTreasury();
end

RoseAI.GetMilitaryStrength = RoseGetMilitaryStrength;

-- Net Gold per turn (gross yield minus total maintenance), as the top panel
-- computes it, for the gameplay austerity latch. nil on any failure.
function RoseGetNetGoldIncome(iPlayerID)
	local bOk, iIncome = pcall(function()
		local pPlayer = Players[iPlayerID];
		if pPlayer == nil then return nil; end
		local pTreasury = pPlayer:GetTreasury();
		if pTreasury == nil then return nil; end
		return pTreasury:GetGoldYield() - pTreasury:GetTotalMaintenance();
	end);
	if not bOk or type(iIncome) ~= "number" then return nil; end
	return iIncome;
end

RoseAI.GetNetGoldIncome = RoseGetNetGoldIncome;

-- Envoys iMajorID has in city-state iMinorID and its suzerain (-1 for none),
-- as Firaxis UI scripts read them; false when iMinorID cannot receive envoys
-- (such as the Free Cities); nil on any failure.
function RoseGetEnvoyInfo(iMinorID, iMajorID)
	local bOk, iTokens, iSuzerain = pcall(function()
		local pMinor = Players[iMinorID];
		if pMinor == nil then return nil; end
		local pInfluence = pMinor:GetInfluence();
		if pInfluence == nil then return nil; end
		if not pInfluence:CanReceiveInfluence() then return false; end
		return pInfluence:GetTokensReceived(iMajorID), pInfluence:GetSuzerain();
	end);
	if not bOk then return nil; end
	if iTokens == false then return false; end
	if type(iTokens) ~= "number" then return nil; end
	return iTokens, iSuzerain;
end

RoseAI.GetEnvoyInfo = RoseGetEnvoyInfo;

-- Stuck Trader diagnostic details, from route and unit queries Firaxis calls
-- in UI scripts. Each part is queried separately; a failed part prints "?".
function RoseGetTraderDiagnostics(iPlayerID, iUnitID, iX, iY)
	local function Try(fn)
		local bOk, value = pcall(fn);
		if not bOk then return "?"; end
		return tostring(value);
	end
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return "player n/a"; end
	local pUnit = UnitManager.GetUnit(iPlayerID, iUnitID);

	local sPlayerRoutes = Try(function()
		local pTrade = pPlayer:GetTrade();
		return pTrade:GetNumOutgoingRoutes() .. "/" .. pTrade:GetOutgoingRouteCapacity();
	end);
	local sCityRoutes = Try(function()
		local pCity = CityManager.GetCityAt(iX, iY);
		if pCity == nil then return "none"; end
		return #pCity:GetTrade():GetOutgoingRoutes();
	end);
	-- A Trader's route starts in one of its owner's cities.
	local sUnitRoute = Try(function()
		local sFound = "none";
		for _, pCity in pPlayer:GetCities():Members() do
			for _, kRoute in ipairs(pCity:GetTrade():GetOutgoingRoutes()) do
				if kRoute.TraderUnitID == iUnitID then
					sFound = tostring(pCity:GetID()) .. "->"
						.. tostring(kRoute.DestinationCityPlayer) .. "/"
						.. tostring(kRoute.DestinationCityID);
				end
			end
		end
		return sFound;
	end);
	local sActivity = Try(function()
		local iActivity = UnitManager.GetActivityType(pUnit);
		for sName, iValue in pairs(ActivityTypes) do
			if iValue == iActivity then return sName; end
		end
		return iActivity;
	end);
	local sReady = Try(function() return pUnit:IsReadyToMove(); end);
	local sQueued = Try(function() return UnitManager.GetQueuedDestination(pUnit); end);
	local sOperation = Try(function() return UnitManager.GetOperationTypeName(pUnit); end);
	return "playerRoutes " .. sPlayerRoutes
		.. " cityRoutes " .. sCityRoutes
		.. " unitRoute " .. sUnitRoute
		.. " activity " .. sActivity
		.. " readyToMove " .. sReady
		.. " queuedDest " .. sQueued
		.. " uiOperation " .. sOperation;
end

RoseAI.GetTraderDiagnostics = RoseGetTraderDiagnostics;

-- ============================================================================
-- Policy-modifier audit: for each major, every modifier row of its slotted
-- policies and government (except Rose's ROSE_CHOICE_* signals) is matched by
-- ModifierId and owner against live instances: OK (active with subjects), NOSUBJ
-- (active, no subjects), INACTIVE or MISSING (no instance). It records the dead
-- slots (a card with a MISSING modifier) for RoseAI.GetDeadPolicySlots; with
-- ROSE_VERBOSE_LOGS it prints deck changes and class changes. AGENTS.md
-- "Policy-modifier audit".
-- ============================================================================
local AUDIT_SIGNAL_PREFIX = "ROSE_CHOICE_";
local tAuditModsBySource = nil;
local tAuditRelevant = nil;
local tAuditDeck = {};
local tAuditClass = {};
local tAuditDirty = {};
-- player ID -> { Turn, Slots = { { Slot, PolicyType, Missing } } } from the
-- latest audit of that player; read by RoseAI.GetDeadPolicySlots.
local tDeadPolicySlots = {};

local function BuildAuditTables()
	if tAuditModsBySource ~= nil then return; end
	-- The signals' ModifierIds are the RoseChoiceBiases BiasIds, all prefixed
	-- ROSE_CHOICE_ (the belief and policy signal SQL). Read the table when it is
	-- visible here and keep the prefix as a fallback.
	local tSignals = {};
	pcall(function()
		if GameInfo.RoseChoiceBiases ~= nil then
			for row in GameInfo.RoseChoiceBiases() do tSignals[row.BiasId] = true; end
		end
	end);
	local tBySource = {};
	local tRelevant = {};
	local function Add(sSource, sModifierId)
		if sSource == nil or sModifierId == nil then return; end
		if tSignals[sModifierId]
			or string.sub(sModifierId, 1, #AUDIT_SIGNAL_PREFIX) == AUDIT_SIGNAL_PREFIX then
			return;
		end
		local tMods = tBySource[sSource];
		if tMods == nil then
			tMods = {};
			tBySource[sSource] = tMods;
		end
		table.insert(tMods, sModifierId);
		tRelevant[sModifierId] = true;
	end
	for row in GameInfo.PolicyModifiers() do Add(row.PolicyType, row.ModifierId); end
	for row in GameInfo.GovernmentModifiers() do Add(row.GovernmentType, row.ModifierId); end
	tAuditModsBySource = tBySource;
	tAuditRelevant = tRelevant;
end

-- Returns the printable deck and the audited sources (government first).
local function ReadDeck(pPlayer)
	local pCulture = pPlayer:GetCulture();
	local tSources = {};
	local tPolicies = {};
	local sGovernment = "NONE";
	local iGovernment = pCulture:GetCurrentGovernment();
	local kGovernment = iGovernment ~= nil and iGovernment >= 0
		and GameInfo.Governments[iGovernment] or nil;
	if kGovernment ~= nil then
		sGovernment = kGovernment.GovernmentType;
		table.insert(tSources, sGovernment);
	end
	-- Slot check: each slot's type against its card's, and whether the card is
	-- obsolete, to tell a card the engine will not attach from one it lost.
	-- Printed as a separate "Policy slots" line with the deck.
	local tSlots = {};
	local tSlotPolicies = {};
	for iSlot = 0, pCulture:GetNumPolicySlots() - 1 do
		local iPolicy = pCulture:GetSlotPolicy(iSlot);
		local kPolicy = iPolicy ~= nil and iPolicy >= 0 and GameInfo.Policies[iPolicy] or nil;
		local sSlotType = "?";
		pcall(function()
			local kSlot = GameInfo.GovernmentSlots[pCulture:GetSlotType(iSlot)];
			if kSlot ~= nil then sSlotType = kSlot.GovernmentSlotType; end
		end);
		if kPolicy ~= nil then
			table.insert(tPolicies, kPolicy.PolicyType);
			table.insert(tSources, kPolicy.PolicyType);
			table.insert(tSlotPolicies, { Slot = iSlot, PolicyType = kPolicy.PolicyType });
			local sFlags = "";
			if sSlotType ~= "?" and sSlotType ~= "SLOT_WILDCARD"
				and sSlotType ~= kPolicy.GovernmentSlotType then
				sFlags = sFlags .. "!MISMATCH";
			end
			pcall(function()
				if pCulture:IsPolicyObsolete(kPolicy.Hash) then sFlags = sFlags .. "!OBSOLETE"; end
			end);
			table.insert(tSlots, iSlot .. "=" .. sSlotType .. ":" .. kPolicy.PolicyType .. sFlags);
		else
			table.insert(tSlots, iSlot .. "=" .. sSlotType .. ":EMPTY");
		end
	end
	return "government " .. sGovernment .. " policies " .. table.concat(tPolicies, ","), tSources,
		table.concat(tSlots, " "), tSlotPolicies;
end

local function ClassifyAudit(tStat)
	if tStat == nil then return "MISSING"; end
	if tStat.Active == 0 then return "INACTIVE"; end
	if tStat.ActiveWithSubjects == 0 then return "NOSUBJ"; end
	return "OK";
end

local function GlobalSummary(tG)
	if tG == nil then return "0"; end
	local tParts = {};
	for sOwner, iCount in pairs(tG.Owners) do table.insert(tParts, sOwner .. "=" .. iCount); end
	table.sort(tParts);
	return tG.Total .. " (" .. table.concat(tParts, " ") .. ")";
end

-- ============================================================================
-- Adjacency signal values (verbose only, print-only): what the AI card scorer
-- is shown for each adjacency card. The signals are ten inactive +5 tiers per
-- card (ROSE_CHOICE_POLICY_<CARD>_ADJ<n>, each gated by a
-- REQUIREMENT_CITY_HAS_HIGH_ADJACENCY_DISTRICT of adjacency n or more), so a
-- card's value is 5 per adjacency point per city, up to 10 points. The gates
-- name base districts and a unique replacement counts as its base, as in the
-- scorer. Read from the player's completed districts, as value/qualifying
-- cities per card (cards at 0 left out), printed when the text changes.
-- AGENTS.md "Adjacency cards".
-- ============================================================================
local ADJACENCY_TIER_PATTERN = "^ROSE_CHOICE_POLICY_(.+)_ADJ(%d+)$";
local ADJACENCY_REQUIREMENT_TYPE = "REQUIREMENT_CITY_HAS_HIGH_ADJACENCY_DISTRICT";
-- Built once from GameInfo: card name -> { Tiers = { { Amount, Gates = { { District, Yield, Amount } } } } },
-- the district types and the yield indices the gates read.
local tAdjacencyCards = nil;
local tAdjacencyDistricts = nil;
local tAdjacencyYields = nil;
-- Unique district type -> the base type it replaces.
local tAdjacencyBase = nil;
local tAdjacencyText = {};
local bAdjacencyErrorPrinted = false;

local function BuildAdjacencyTables()
	if tAdjacencyCards ~= nil then return; end
	local tTiers = {};
	local tPolicyOf = {};
	for row in GameInfo.PolicyModifiers() do
		if string.match(row.ModifierId, ADJACENCY_TIER_PATTERN) ~= nil then
			tPolicyOf[row.ModifierId] = row.PolicyType;
		end
	end
	local tTiersOfSet = {};
	for row in GameInfo.Modifiers() do
		local sCard = string.match(row.ModifierId, ADJACENCY_TIER_PATTERN);
		if sCard ~= nil and row.SubjectRequirementSetId ~= nil then
			local sPolicy = tPolicyOf[row.ModifierId];
			if sPolicy ~= nil then sCard = string.gsub(sPolicy, "^POLICY_", ""); end
			local kTier = { Card = sCard, Amount = 0, Gates = {} };
			tTiers[row.ModifierId] = kTier;
			tTiersOfSet[row.SubjectRequirementSetId] = tTiersOfSet[row.SubjectRequirementSetId] or {};
			table.insert(tTiersOfSet[row.SubjectRequirementSetId], kTier);
		end
	end
	for row in GameInfo.ModifierArguments() do
		local kTier = tTiers[row.ModifierId];
		if kTier ~= nil and row.Name == "Amount" then kTier.Amount = tonumber(row.Value) or 0; end
	end
	-- Requirement ID -> { Tiers, District, Yield, Amount } for the high-adjacency requirements.
	local tGates = {};
	for row in GameInfo.RequirementSetRequirements() do
		local tSetTiers = tTiersOfSet[row.RequirementSetId];
		if tSetTiers ~= nil then
			local kRequirement = GameInfo.Requirements[row.RequirementId];
			if kRequirement ~= nil and kRequirement.RequirementType == ADJACENCY_REQUIREMENT_TYPE then
				tGates[row.RequirementId] = { Tiers = tSetTiers };
			end
		end
	end
	for row in GameInfo.RequirementArguments() do
		local kGate = tGates[row.RequirementId];
		if kGate ~= nil then
			if row.Name == "DistrictType" then kGate.District = row.Value; end
			if row.Name == "YieldType" then kGate.Yield = row.Value; end
			if row.Name == "Amount" then kGate.Amount = tonumber(row.Value); end
		end
	end
	local tCards = {};
	local tDistricts = {};
	local tYields = {};
	for _, kGate in pairs(tGates) do
		local kYield = kGate.Yield ~= nil and GameInfo.Yields[kGate.Yield] or nil;
		if kGate.District ~= nil and kGate.Amount ~= nil and kYield ~= nil then
			-- The yield index is the Yields row's own (Food 0), as GetAdjacencyYield takes it.
			for _, kTier in ipairs(kGate.Tiers) do
				table.insert(kTier.Gates, { District = kGate.District, Yield = kYield.Index, Amount = kGate.Amount });
			end
			tDistricts[kGate.District] = true;
			tYields[kYield.Index] = true;
		end
	end
	for _, kTier in pairs(tTiers) do
		if #kTier.Gates > 0 and kTier.Amount > 0 then
			local kCard = tCards[kTier.Card];
			if kCard == nil then
				kCard = { Tiers = {} };
				tCards[kTier.Card] = kCard;
			end
			table.insert(kCard.Tiers, kTier);
		end
	end
	local tBase = {};
	for row in GameInfo.DistrictReplaces() do tBase[row.CivUniqueDistrictType] = row.ReplacesDistrictType; end
	tAdjacencyDistricts = tDistricts;
	tAdjacencyYields = tYields;
	tAdjacencyBase = tBase;
	tAdjacencyCards = tCards;
end

-- "CARD value/cities ..." in card name order; "none" when every card is at 0.
local function ReadAdjacencySignals(pPlayer)
	BuildAdjacencyTables();
	local tValue = {};
	local tCities = {};
	for _, pCity in pPlayer:GetCities():Members() do
		-- Best adjacency of a completed district of each gate type (a unique
		-- replacement as its base), per yield.
		local tAdjacency = {};
		for _, pDistrict in pCity:GetDistricts():Members() do
			local kDistrict = GameInfo.Districts[pDistrict:GetType()];
			local bComplete = true;
			if pDistrict.IsComplete ~= nil then bComplete = pDistrict:IsComplete(); end
			local sType = kDistrict ~= nil
				and (tAdjacencyBase[kDistrict.DistrictType] or kDistrict.DistrictType) or nil;
			if bComplete and sType ~= nil and tAdjacencyDistricts[sType] then
				local tByYield = tAdjacency[sType];
				if tByYield == nil then
					tByYield = {};
					tAdjacency[sType] = tByYield;
				end
				for iYield in pairs(tAdjacencyYields) do
					local iAdjacency = pDistrict:GetAdjacencyYield(iYield) or 0;
					if iAdjacency > (tByYield[iYield] or 0) then tByYield[iYield] = iAdjacency; end
				end
			end
		end
		for sCard, kCard in pairs(tAdjacencyCards) do
			local iCityValue = 0;
			for _, kTier in ipairs(kCard.Tiers) do
				for _, kGate in ipairs(kTier.Gates) do
					local tByYield = tAdjacency[kGate.District];
					if tByYield ~= nil and (tByYield[kGate.Yield] or 0) >= kGate.Amount then
						iCityValue = iCityValue + kTier.Amount;
						break;
					end
				end
			end
			if iCityValue > 0 then
				tValue[sCard] = (tValue[sCard] or 0) + iCityValue;
				tCities[sCard] = (tCities[sCard] or 0) + 1;
			end
		end
	end
	local tNames = {};
	for sCard in pairs(tValue) do table.insert(tNames, sCard); end
	table.sort(tNames);
	local tParts = {};
	for _, sCard in ipairs(tNames) do
		table.insert(tParts, sCard .. " " .. tValue[sCard] .. "/" .. tCities[sCard]);
	end
	if #tParts == 0 then return "none"; end
	return table.concat(tParts, " ");
end

local function ReportAdjacencySignals(iPlayerID, iTurn)
	local bOk, sText = pcall(function()
		local pPlayer = Players[iPlayerID];
		if pPlayer == nil or pPlayer:IsHuman() then return nil; end
		return ReadAdjacencySignals(pPlayer);
	end);
	if not bOk then
		if not bAdjacencyErrorPrinted then
			bAdjacencyErrorPrinted = true;
			print("Rose_AI_InGame: Rose AI ERROR: Adjacency signals: " .. tostring(sText));
		end
		return;
	end
	if sText == nil or tAdjacencyText[iPlayerID] == sText then return; end
	-- Nothing to report until a card first rises above 0.
	if tAdjacencyText[iPlayerID] == nil and sText == "none" then
		tAdjacencyText[iPlayerID] = sText;
		return;
	end
	tAdjacencyText[iPlayerID] = sText;
	print("Rose_AI_InGame: Rose AI: Adjacency signals turn " .. iTurn
		.. " player " .. iPlayerID .. ": " .. sText);
end

-- Era score (verbose only, print-only): a line per AI major whenever its era
-- score changes. Game.GetEras():GetPlayerCurrentScore is a UI-context getter
-- (Firaxis' EraProgressPanel.lua); the gameplay Eras table lacks it. It shows
-- whether a granted building's historic moment gave era score. No saved state;
-- a failed read prints one error line per session. AGENTS.md "Era score line".
local tEraScore = {};
local bEraScoreErrorPrinted = false;

local function ReportEraScores()
	local bOk, sError = pcall(function()
		local iTurn = Game.GetCurrentGameTurn();
		local pEras = Game.GetEras();
		for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
			if not pPlayer:IsHuman() then
				local iPlayerID = pPlayer:GetID();
				local iScore = pEras:GetPlayerCurrentScore(iPlayerID);
				if iScore ~= nil and tEraScore[iPlayerID] ~= iScore then
					tEraScore[iPlayerID] = iScore;
					print("Rose_AI_InGame: Rose AI: Era score turn " .. iTurn
						.. " player " .. iPlayerID .. " score " .. tostring(iScore));
				end
			end
		end
	end);
	if not bOk and not bEraScoreErrorPrinted then
		bEraScoreErrorPrinted = true;
		print("Rose_AI_InGame: Rose AI ERROR: Era score read failed (" .. tostring(sError) .. ")");
	end
end

-- Strategic resource line (verbose only): every RESOURCE_REPORT_TURNS turns, and
-- on a turn an AI major's set of short resources changes, one line per alive AI
-- major with each strategic resource it holds, gains or spends: stockpile/cap,
-- net per turn and its parts as the top panel adds them, the turns the stockpile
-- lasts at a negative net, and SHORT when it cannot cover the next turn's net
-- (units then lose combat strength and cannot heal). AGENTS.md "Strategic
-- resource line".
local RESOURCE_REPORT_TURNS = 5;
local tStrategicResources = nil;
local tResourceShort = {}; -- player ID -> short resource names, as last printed
local bResourceErrorPrinted = false;

local function ReadStrategicResources(pPlayer)
	local pResources = pPlayer:GetResources();
	local tParts = {};
	local tShort = {};
	for _, sType in ipairs(tStrategicResources) do
		local iStock = pResources:GetResourceAmount(sType);
		local iCap = pResources:GetResourceStockpileCap(sType);
		local iGain = pResources:GetResourceAccumulationPerTurn(sType);
		local iImport = pResources:GetResourceImportPerTurn(sType);
		local iBonus = pResources:GetBonusResourcePerTurn(sType);
		local iUnits = pResources:GetUnitResourceDemandPerTurn(sType);
		local iPower = pResources:GetPowerResourceDemandPerTurn(sType);
		if iStock ~= 0 or iGain ~= 0 or iImport ~= 0 or iBonus ~= 0 or iUnits ~= 0 or iPower ~= 0 then
			local sName = string.gsub(sType, "^RESOURCE_", "");
			local iNet = iGain + iImport + iBonus - iUnits - iPower;
			local sPart = sName .. " " .. iStock .. "/" .. iCap .. " net " .. iNet
				.. " (gain " .. iGain .. " import " .. iImport .. " bonus " .. iBonus
				.. " units " .. iUnits .. " power " .. iPower .. ")";
			if iNet < 0 then
				sPart = sPart .. " turns " .. math.floor(iStock / -iNet);
				if iStock + iNet < 0 then
					sPart = sPart .. " SHORT";
					table.insert(tShort, sName);
				end
			end
			table.insert(tParts, sPart);
		end
	end
	if #tParts == 0 then return "none", ""; end
	return table.concat(tParts, "; "), table.concat(tShort, ",");
end

local function ReportStrategicResources()
	local bOk, sError = pcall(function()
		if tStrategicResources == nil then
			local tTypes = {};
			for kRow in GameInfo.Resources() do
				if kRow.ResourceClassType == "RESOURCECLASS_STRATEGIC" then table.insert(tTypes, kRow.ResourceType); end
			end
			tStrategicResources = tTypes;
		end
		local iTurn = Game.GetCurrentGameTurn();
		local bInterval = iTurn % RESOURCE_REPORT_TURNS == 0;
		for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
			if not pPlayer:IsHuman() then
				local iPlayerID = pPlayer:GetID();
				local sLine, sShort = ReadStrategicResources(pPlayer);
				if bInterval or sShort ~= (tResourceShort[iPlayerID] or "") then
					tResourceShort[iPlayerID] = sShort;
					print("Rose_AI_InGame: Rose AI: Strategic resources turn " .. iTurn
						.. " player " .. iPlayerID .. ": " .. sLine);
				end
			end
		end
	end);
	if not bOk and not bResourceErrorPrinted then
		bResourceErrorPrinted = true;
		print("Rose_AI_InGame: Rose AI ERROR: Strategic resource read failed (" .. tostring(sError) .. ")");
	end
end

-- Magnus hub line (verbose only, print-only): per AI major, its governor titles,
-- where Magnus and Pingala sit (established, or turns left in transit) and their
-- promotions, its Government Plaza cities, its domestic trade routes, and the
-- routes into Magnus's city and into a Plaza city with their origin Food and
-- Production and the Food from modifiers alone (Surplus Logistics and the Plaza
-- add theirs there). Printed when the text changes and every MAGNUS_REPORT_TURNS
-- turns. Governors and city routes are UI-context reads; nothing prints without
-- the Governors table. Unreadable modifier Food reads "?". AGENTS.md "Magnus hub
-- line".
local MAGNUS_REPORT_TURNS = 10;
local MAGNUS_GOVERNOR = "GOVERNOR_THE_RESOURCE_MANAGER";
local PINGALA_GOVERNOR = "GOVERNOR_THE_EDUCATOR";
-- Built once: governor type -> { { Hash, Name } } in GovernorPromotionSets order,
-- the Plaza district index (false without the row) and the yield indices.
local tHubPromotions = nil;
local iHubPlaza = nil;
local iHubFood = nil;
local iHubProduction = nil;
local tMagnusHubText = {}; -- player ID -> the line without its turn, as last printed
local bMagnusHubErrorPrinted = false;

local function MagnusHubError(sError)
	if bMagnusHubErrorPrinted then return; end
	bMagnusHubErrorPrinted = true;
	print("Rose_AI_InGame: Rose AI ERROR: Magnus hub read failed (" .. tostring(sError) .. ")");
end

local function BuildMagnusHubTables()
	if tHubPromotions ~= nil then return; end
	local tPromotions = { [MAGNUS_GOVERNOR] = {}, [PINGALA_GOVERNOR] = {} };
	for row in GameInfo.GovernorPromotionSets() do
		local tList = tPromotions[row.GovernorType];
		if tList ~= nil then
			local sName = string.gsub(row.GovernorPromotion, "^GOVERNOR_PROMOTION_", "");
			sName = string.gsub(sName, "^RESOURCE_MANAGER_", "");
			sName = string.gsub(sName, "^EDUCATOR_", "");
			table.insert(tList, { Hash = DB.MakeHash(row.GovernorPromotion), Name = sName });
		end
	end
	local kPlaza = GameInfo.Districts["DISTRICT_GOVERNMENT"];
	iHubPlaza = kPlaza ~= nil and kPlaza.Index or false;
	iHubFood = GameInfo.Yields["YIELD_FOOD"].Index;
	iHubProduction = GameInfo.Yields["YIELD_PRODUCTION"].Index;
	tHubPromotions = tPromotions;
end

-- At most one decimal, without a trailing ".0".
local function FormatHubAmount(n)
	local s = string.gsub(string.format("%.1f", n), "%.0$", "");
	if s == "-0" then return "0"; end
	return s;
end

-- The raw name key without LOC_CITY_NAME_ (as Game_TradeManager.csv has it),
-- spaces as "_" and no "%" (the engine print reads it as a format string).
local function HubCityName(pCity)
	local s = string.gsub(tostring(pCity:GetName()), "^LOC_CITY_NAME_", "");
	s = string.gsub(s, "%%", "");
	return (string.gsub(s, "%s", "_"));
end

-- "<city> established|transit N promos <list>", "unassigned promos <list>" or
-- "none promos -", and the assigned city's ID (nil when none).
local function DescribeHubGovernor(pGovernor, sType)
	if pGovernor == nil then return "none promos -", nil; end
	local tNames = {};
	for _, kPromotion in ipairs(tHubPromotions[sType]) do
		if pGovernor:HasPromotion(kPromotion.Hash) then table.insert(tNames, kPromotion.Name); end
	end
	local sPromotions = #tNames > 0 and table.concat(tNames, ",") or "-";
	local pCity = pGovernor:GetAssignedCity();
	if pCity == nil then return "unassigned promos " .. sPromotions, nil; end
	local sState = "established";
	if not pGovernor:IsEstablished() then
		sState = "transit " .. (pGovernor:GetTurnsToEstablish() - pGovernor:GetTurnsOnSite());
	end
	return HubCityName(pCity) .. " " .. sState .. " promos " .. sPromotions, pCity:GetID();
end

local function HubRoutePart(sLabel, kHub)
	return "into " .. sLabel .. " " .. kHub.Count .. " food " .. FormatHubAmount(kHub.Food)
		.. " prod " .. FormatHubAmount(kHub.Production)
		.. " modfood " .. (kHub.ModifierFood ~= nil and FormatHubAmount(kHub.ModifierFood) or "?");
end

local function ReadMagnusHub(pPlayer)
	local iPlayerID = pPlayer:GetID();
	local pGovernors = pPlayer:GetGovernors();
	-- GetGovernorList answers (has governors, list), as Firaxis' GovernorSupport.lua reads it.
	local _, tGovernorList = pGovernors:GetGovernorList();
	local tByType = {};
	for _, pGovernor in ipairs(tGovernorList or {}) do
		local kGovernor = GameInfo.Governors[pGovernor:GetType()];
		if kGovernor ~= nil then tByType[kGovernor.GovernorType] = pGovernor; end
	end
	local sMagnus, iMagnusCity = DescribeHubGovernor(tByType[MAGNUS_GOVERNOR], MAGNUS_GOVERNOR);
	local sPingala = DescribeHubGovernor(tByType[PINGALA_GOVERNOR], PINGALA_GOVERNOR);

	local tCities = {};
	local tPlazaNames = {};
	local tPlazaCities = {};
	for _, pCity in pPlayer:GetCities():Members() do
		table.insert(tCities, pCity);
		if iHubPlaza and pCity:GetDistricts():HasDistrict(iHubPlaza, true) then
			table.insert(tPlazaNames, HubCityName(pCity));
			tPlazaCities[pCity:GetID()] = true;
		end
	end

	local iDomestic = 0;
	local kIntoMagnus = { Count = 0, Food = 0, Production = 0, ModifierFood = 0 };
	local kIntoPlaza = { Count = 0, Food = 0, Production = 0, ModifierFood = 0 };
	for _, pCity in ipairs(tCities) do
		for _, kRoute in ipairs(pCity:GetTrade():GetOutgoingRoutes() or {}) do
			if kRoute.DestinationCityPlayer == iPlayerID then
				iDomestic = iDomestic + 1;
				local iDestination = kRoute.DestinationCityID;
				local bMagnus = iMagnusCity ~= nil and iDestination == iMagnusCity;
				local bPlaza = tPlazaCities[iDestination] == true;
				if bMagnus or bPlaza then
					local nFood, nProduction = 0, 0;
					for _, kYield in pairs(kRoute.OriginYields or {}) do
						if kYield.YieldIndex == iHubFood then nFood = nFood + (tonumber(kYield.Amount) or 0); end
						if kYield.YieldIndex == iHubProduction then
							nProduction = nProduction + (tonumber(kYield.Amount) or 0);
						end
					end
					-- A 1-based array by yield index + 1, as Firaxis' TradeSupport.lua reads it.
					local bOk, vYields = pcall(function()
						return Game.GetTradeManager():CalculateOriginYieldsFromModifiers(iPlayerID, pCity:GetID(),
							iPlayerID, iDestination);
					end);
					local nModifierFood = nil;
					if bOk and type(vYields) == "table" then
						nModifierFood = tonumber(vYields[iHubFood + 1]) or 0;
					else
						MagnusHubError("modifier yields: " .. tostring(vYields));
					end
					local tHubs = {};
					if bMagnus then table.insert(tHubs, kIntoMagnus); end
					if bPlaza then table.insert(tHubs, kIntoPlaza); end
					for _, kHub in ipairs(tHubs) do
						kHub.Count = kHub.Count + 1;
						kHub.Food = kHub.Food + nFood;
						kHub.Production = kHub.Production + nProduction;
						if kHub.ModifierFood ~= nil and nModifierFood ~= nil then
							kHub.ModifierFood = kHub.ModifierFood + nModifierFood;
						else
							kHub.ModifierFood = nil;
						end
					end
				end
			end
		end
	end
	return "titles " .. pGovernors:GetGovernorPointsSpent() .. "/" .. pGovernors:GetGovernorPoints()
		.. "; magnus " .. sMagnus .. "; pingala " .. sPingala
		.. "; plaza " .. (#tPlazaNames > 0 and table.concat(tPlazaNames, ",") or "none")
		.. "; domestic routes " .. iDomestic
		.. "; " .. HubRoutePart("magnus", kIntoMagnus) .. "; " .. HubRoutePart("plaza", kIntoPlaza);
end

local function ReportMagnusHub()
	local bOk, sError = pcall(function()
		if GameInfo.Governors == nil or GameInfo.GovernorPromotionSets == nil then return; end
		BuildMagnusHubTables();
		local iTurn = Game.GetCurrentGameTurn();
		local bInterval = iTurn % MAGNUS_REPORT_TURNS == 0;
		for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
			if not pPlayer:IsHuman() then
				local iPlayerID = pPlayer:GetID();
				local sText = ReadMagnusHub(pPlayer);
				if bInterval or sText ~= tMagnusHubText[iPlayerID] then
					tMagnusHubText[iPlayerID] = sText;
					print("Rose_AI_InGame: Rose AI: Magnus hub turn " .. iTurn
						.. " player " .. iPlayerID .. ": " .. sText);
				end
			end
		end
	end);
	if not bOk then MagnusHubError(sError); end
end

-- Purchase line (verbose only, print-only): every unit, building or district a
-- major buys, with its Gold and Faith balances and their change since the last
-- reading of that player (its turn start or its previous purchase), and the
-- currency when only one balance fell. Purchases published in one batch share the first
-- one's change, so the later ones read "unclear". The raw event numbers are
-- printed too, as the meaning of the object number is not documented. AGENTS.md
-- "Purchase and levy lines".
local tPurchaseBalance = {}; -- player ID -> { Gold, Faith }, as last read
local tPurchaseLevyErrors = {};

local function PurchaseLevyError(sWhat, sError)
	if tPurchaseLevyErrors[sWhat] then return; end
	tPurchaseLevyErrors[sWhat] = true;
	print("Rose_AI_InGame: Rose AI ERROR: " .. sWhat .. " failed (" .. tostring(sError) .. ")");
end

local function ReadBalances(pPlayer)
	return { Gold = pPlayer:GetTreasury():GetGoldBalance(), Faith = pPlayer:GetReligion():GetFaithBalance() };
end

local function StorePurchaseBalance(iPlayerID)
	local bOk, sError = pcall(function()
		local pPlayer = Players[iPlayerID];
		if pPlayer == nil or not pPlayer:IsMajor() then return; end
		tPurchaseBalance[iPlayerID] = ReadBalances(pPlayer);
	end);
	if not bOk then PurchaseLevyError("Purchase balance read", sError); end
end

-- The bought item's type name, or "?" when the event's numbers match no table row.
local function PurchaseItemName(iType, iObject)
	if EventSubTypes == nil then return "?"; end
	for _, kTable in ipairs({ { "UNIT", GameInfo.Units, "UnitType" },
		{ "BUILDING", GameInfo.Buildings, "BuildingType" }, { "DISTRICT", GameInfo.Districts, "DistrictType" } }) do
		if EventSubTypes[kTable[1]] ~= nil and iType == EventSubTypes[kTable[1]] then
			local kRow = kTable[2] ~= nil and kTable[2][iObject] or nil;
			return kRow ~= nil and kRow[kTable[3]] or "?";
		end
	end
	return "?";
end

local function ReportPurchase(iPlayerID, iCityID, iX, iY, iType, iObject)
	local bOk, sError = pcall(function()
		if EventSubTypes ~= nil and EventSubTypes.PLOT ~= nil and iType == EventSubTypes.PLOT then
			StorePurchaseBalance(iPlayerID);
			return;
		end
		local pPlayer = Players[iPlayerID];
		if pPlayer == nil or not pPlayer:IsMajor() then return; end
		local tOld = tPurchaseBalance[iPlayerID];
		local tNew = ReadBalances(pPlayer);
		tPurchaseBalance[iPlayerID] = tNew;
		local sPaid = "unclear";
		local sGold, sFaith = "?", "?";
		if tOld ~= nil then
			local nGold, nFaith = tNew.Gold - tOld.Gold, tNew.Faith - tOld.Faith;
			sGold, sFaith = string.format("%+.1f", nGold), string.format("%+.1f", nFaith);
			if nFaith < 0 and nGold >= 0 then sPaid = "FAITH";
			elseif nGold < 0 and nFaith >= 0 then sPaid = "GOLD"; end
		end
		print("Rose_AI_InGame: Rose AI: Purchase turn " .. Game.GetCurrentGameTurn() .. " player " .. iPlayerID
			.. (pPlayer:IsHuman() and " (human)" or "") .. " city " .. tostring(iCityID)
			.. ": " .. PurchaseItemName(iType, iObject) .. " paid " .. sPaid
			.. string.format("; gold %.1f (", tNew.Gold) .. sGold .. string.format(") faith %.1f (", tNew.Faith) .. sFaith
			.. "); event type " .. tostring(iType) .. " object " .. tostring(iObject));
	end);
	if not bOk then PurchaseLevyError("Purchase read", sError); end
end

-- Levy line (verbose only, print-only): a city-state's army going to its
-- suzerain, read each turn from the levy counter (-1 without a levy), with the
-- suzerain's units that came from that city-state; and the levy's end. A load
-- prints the running levies again. AGENTS.md "Purchase and levy lines".
local tLevyHolder = {}; -- city-state player ID -> suzerain ID while levied, as last printed

local function ReportLevies()
	local bOk, sError = pcall(function()
		local iTurn = Game.GetCurrentGameTurn();
		for _, pMinor in ipairs(PlayerManager.GetAliveMinors()) do
			local iMinorID = pMinor:GetID();
			local pInfluence = pMinor:GetInfluence();
			local iHolder, iCounter = nil, nil;
			if pInfluence ~= nil and pInfluence:CanReceiveInfluence() then
				iCounter = pInfluence:GetLevyTurnCounter();
				if iCounter >= 0 then iHolder = pInfluence:GetSuzerain(); end
			end
			if iHolder ~= tLevyHolder[iMinorID] then
				if tLevyHolder[iMinorID] ~= nil then
					print("Rose_AI_InGame: Rose AI: Levy ended turn " .. iTurn .. " city-state " .. iMinorID
						.. " player " .. tLevyHolder[iMinorID]);
				end
				tLevyHolder[iMinorID] = iHolder;
				if iHolder ~= nil then
					local pHolder = Players[iHolder];
					local nUnits = 0;
					if pHolder ~= nil then
						for _, pUnit in pHolder:GetUnits():Members() do
							if pUnit:GetOriginalOwner() == iMinorID then nUnits = nUnits + 1; end
						end
					end
					print("Rose_AI_InGame: Rose AI: Levy turn " .. iTurn .. " city-state " .. iMinorID
						.. " player " .. iHolder .. ((pHolder ~= nil and pHolder:IsHuman()) and " (human)" or "")
						.. " units " .. nUnits .. " counter " .. iCounter .. "/" .. pInfluence:GetLevyTurnLimit());
				end
			end
		end
	end);
	if not bOk then PurchaseLevyError("Levy read", sError); end
end

-- tOnly: set of player IDs to audit, or nil for every AI major.
local function AuditPolicyModifiers(tOnly)
	BuildAuditTables();
	local iTurn = Game.GetCurrentGameTurn();
	local tTargets = {};
	local tTargetIDs = {};
	for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
		local iPlayerID = pPlayer:GetID();
		if tOnly == nil or tOnly[iPlayerID] then
			local sDeck, tSources, sSlots, tSlotPolicies = ReadDeck(pPlayer);
			tTargets[iPlayerID] = { Deck = sDeck, Sources = tSources, Stats = {}, Slots = sSlots,
				SlotPolicies = tSlotPolicies };
			table.insert(tTargetIDs, iPlayerID);
		end
	end
	if #tTargetIDs == 0 then return; end
	table.sort(tTargetIDs);

	-- One pass over live instances, each in its own pcall. Every relevant
	-- instance is also counted game-wide by owner (printed on MISSING rows), so
	-- an instance under an unresolved owner points at the owner matching.
	local tGlobal = {};
	local function CountInstance(iInstance)
		local iOwnerObject = GameEffects.GetModifierOwner(iInstance);
		local iOwnerPlayer = GameEffects.GetObjectsPlayerId(iOwnerObject);
		local kDefinition = GameEffects.GetModifierDefinition(iInstance);
		local sModifierId = kDefinition ~= nil and kDefinition.Id or nil;
		if sModifierId ~= nil and tAuditRelevant[sModifierId] then
			local tG = tGlobal[sModifierId];
			if tG == nil then tG = { Total = 0, Owners = {} }; tGlobal[sModifierId] = tG; end
			tG.Total = tG.Total + 1;
			local sOwner = (iOwnerPlayer ~= nil and iOwnerPlayer >= 0) and ("p" .. iOwnerPlayer)
				or ("obj:" .. tostring(iOwnerObject));
			tG.Owners[sOwner] = (tG.Owners[sOwner] or 0) + 1;
		end
		local tTarget = iOwnerPlayer ~= nil and tTargets[iOwnerPlayer] or nil;
		if tTarget ~= nil then
			if sModifierId ~= nil and tAuditRelevant[sModifierId] then
				local tStat = tTarget.Stats[sModifierId];
				if tStat == nil then
					tStat = { Instances = 0, Active = 0, ActiveWithSubjects = 0, Subjects = 0 };
					tTarget.Stats[sModifierId] = tStat;
				end
				tStat.Instances = tStat.Instances + 1;
				if GameEffects.GetModifierActive(iInstance) then
					tStat.Active = tStat.Active + 1;
					local tSubjects = GameEffects.GetModifierSubjects(iInstance);
					local iSubjects = type(tSubjects) == "table" and #tSubjects or 0;
					tStat.Subjects = tStat.Subjects + iSubjects;
					if iSubjects > 0 then
						tStat.ActiveWithSubjects = tStat.ActiveWithSubjects + 1;
					end
				end
			end
		end
	end
	local iInstanceErrors = 0;
	for _, iInstance in ipairs(GameEffects.GetModifiers()) do
		if not pcall(CountInstance, iInstance) then
			iInstanceErrors = iInstanceErrors + 1;
		end
	end
	if iInstanceErrors > 0 then
		print("Rose_AI_InGame: Rose AI: Policy audit skipped " .. iInstanceErrors
			.. " modifier instances after query errors turn " .. iTurn);
	end

	for _, iPlayerID in ipairs(tTargetIDs) do
		local tTarget = tTargets[iPlayerID];
		if tAuditDeck[iPlayerID] ~= tTarget.Deck then
			tAuditDeck[iPlayerID] = tTarget.Deck;
			if ROSE_VERBOSE_LOGS then
				print("Rose_AI_InGame: Rose AI: Policy deck turn " .. iTurn
					.. " player " .. iPlayerID .. " " .. tTarget.Deck);
				print("Rose_AI_InGame: Rose AI: Policy slots turn " .. iTurn
					.. " player " .. iPlayerID .. " " .. tTarget.Slots);
			end
		end
		local tOld = tAuditClass[iPlayerID] or {};
		local tNew = {};
		for _, sSource in ipairs(tTarget.Sources) do
			for _, sModifierId in ipairs(tAuditModsBySource[sSource] or {}) do
				local tStat = tTarget.Stats[sModifierId];
				local sClass = ClassifyAudit(tStat);
				local sKey = sSource .. " " .. sModifierId;
				local sOld = tOld[sKey];
				tNew[sKey] = sClass;
				if ROSE_VERBOSE_LOGS
					and ((sOld == nil and sClass ~= "OK") or (sOld ~= nil and sOld ~= sClass)) then
					local kModifier = GameInfo.Modifiers[sModifierId];
					print("Rose_AI_InGame: Rose AI: Policy audit turn " .. iTurn
						.. " player " .. iPlayerID
						.. " source " .. sSource
						.. " modifier " .. sModifierId
						.. " type " .. tostring(kModifier ~= nil and kModifier.ModifierType or nil)
						.. " class " .. sClass
						.. " was " .. tostring(sOld or "NEW")
						.. " instances " .. (tStat ~= nil and tStat.Instances or 0)
						.. " subjects " .. (tStat ~= nil and tStat.Subjects or 0)
						.. (sClass == "MISSING" and (" global " .. GlobalSummary(tGlobal[sModifierId])) or ""));
				end
			end
		end
		tAuditClass[iPlayerID] = tNew;

		-- Dead cards for the repair: a slotted policy with an audited modifier
		-- that has no instance at all. After instance query errors an uncounted
		-- modifier would read MISSING, so that audit publishes no dead list.
		local tDead = {};
		for _, kSlot in ipairs(tTarget.SlotPolicies) do
			local iMissing = 0;
			for _, sModifierId in ipairs(tAuditModsBySource[kSlot.PolicyType] or {}) do
				if tTarget.Stats[sModifierId] == nil then iMissing = iMissing + 1; end
			end
			if iMissing > 0 then
				table.insert(tDead, { Slot = kSlot.Slot, PolicyType = kSlot.PolicyType, Missing = iMissing });
			end
		end
		tDeadPolicySlots[iPlayerID] = { Turn = iTurn, Slots = iInstanceErrors == 0 and tDead or nil };

		if ROSE_VERBOSE_LOGS then ReportAdjacencySignals(iPlayerID, iTurn); end
	end
end

local function RunPolicyAudit(tOnly)
	local bOk, sError = pcall(AuditPolicyModifiers, tOnly);
	if not bOk then print("Rose_AI_InGame: Rose AI ERROR: Policy audit: " .. tostring(sError)); end
end

-- Dead policy slots of one player, a fresh array of { Slot, PolicyType, Missing },
-- from this turn's audit (one audit of every major first when there is none);
-- nil when the audit could not run or skipped instances after query errors.
function RoseGetDeadPolicySlots(iPlayerID)
	local iTurn = Game.GetCurrentGameTurn();
	local kEntry = tDeadPolicySlots[iPlayerID];
	if kEntry == nil or kEntry.Turn ~= iTurn then
		RunPolicyAudit(nil);
		kEntry = tDeadPolicySlots[iPlayerID];
		if kEntry == nil or kEntry.Turn ~= iTurn then return nil; end
	end
	if kEntry.Slots == nil then return nil; end
	local tCopy = {};
	for i, kSlot in ipairs(kEntry.Slots) do
		tCopy[i] = { Slot = kSlot.Slot, PolicyType = kSlot.PolicyType, Missing = kSlot.Missing };
	end
	return tCopy;
end

RoseAI.GetDeadPolicySlots = RoseGetDeadPolicySlots;

-- ============================================================================
-- Bridge relay: the machine that sends (the host, or the only machine) reads
-- strength and net income for every alive major and the dead policy slots of
-- every AI major, and sends them to all machines as one EXECUTE_SCRIPT player
-- operation; the gameplay RoseBridgeRelay handler stores them, so every machine
-- decides from the same numbers. Sent at the local player's turn start, after a
-- load, and again when a later audit this turn changes the dead slots. Other
-- machines skip the audit unless ROSE_VERBOSE_LOGS. AGENTS.md "Bridge relay".
-- ============================================================================
local RELAY_EVENT = "RoseBridgeRelay";
local iRelaySentTurn = nil;
local sRelaySentDead = nil;

-- Whether this is a network game; nil when unreadable. The game configuration
-- is the same on every machine, so gameplay may read it from here.
function RoseIsNetworkGame()
	local bOk, bNetwork = pcall(function() return GameConfiguration.IsNetworkMultiplayer(); end);
	if not bOk or type(bNetwork) ~= "boolean" then return nil; end
	return bNetwork;
end

RoseAI.IsNetworkGame = RoseIsNetworkGame;

-- The host of a network game, or the only machine; false when unreadable.
local function IsRelaySender()
	local bOk, bSender = pcall(function()
		local iLocal = Game.GetLocalPlayer();
		if type(iLocal) ~= "number" or iLocal < 0 then return false; end
		local bNetwork = RoseIsNetworkGame();
		if bNetwork == nil then return false; end
		return not bNetwork or Network.IsGameHost() == true;
	end);
	return bOk and bSender == true;
end

local function JoinSorted(tParts)
	table.sort(tParts);
	return table.concat(tParts, ";");
end

-- An integer as an integer, anything else to two places; nil for NaN or infinity.
local function FormatRelayNumber(n)
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then return nil; end
	if n == math.floor(n) then return string.format("%d", n); end
	return string.format("%.2f", n);
end

-- "id=slot:POLICY:missing,..." for each AI major with a valid audit this turn.
local function BuildRelayDead()
	local tParts = {};
	for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
		if not pPlayer:IsHuman() then
			local iPlayerID = pPlayer:GetID();
			local tDead = RoseGetDeadPolicySlots(iPlayerID);
			if tDead ~= nil then
				local tSlots = {};
				for _, kSlot in ipairs(tDead) do
					table.insert(tSlots, kSlot.Slot .. ":" .. kSlot.PolicyType .. ":" .. kSlot.Missing);
				end
				table.sort(tSlots);
				table.insert(tParts, iPlayerID .. "=" .. table.concat(tSlots, ","));
			end
		end
	end
	return JoinSorted(tParts);
end

local function SendBridgeRelay(sWhy)
	if not IsRelaySender() then return; end
	local iTurn = Game.GetCurrentGameTurn();
	local tStrength = {};
	local tIncome = {};
	for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
		local iPlayerID = pPlayer:GetID();
		local bOk, iStrength = pcall(RoseGetMilitaryStrength, iPlayerID);
		local sStrength = bOk and FormatRelayNumber(iStrength) or nil;
		if sStrength ~= nil then table.insert(tStrength, iPlayerID .. "=" .. sStrength); end
		local sIncome = FormatRelayNumber(RoseGetNetGoldIncome(iPlayerID));
		if sIncome ~= nil then table.insert(tIncome, iPlayerID .. "=" .. sIncome); end
	end
	local sStrength = JoinSorted(tStrength);
	local sIncome = JoinSorted(tIncome);
	local sDead = BuildRelayDead();
	local iLocal = Game.GetLocalPlayer();
	UI.RequestPlayerOperation(iLocal, PlayerOperations.EXECUTE_SCRIPT, {
		OnStart = RELAY_EVENT,
		Turn = iTurn,
		Strength = sStrength,
		Income = sIncome,
		Dead = sDead,
		-- The byte lengths of the three fields, so a message cut short is rejected.
		Check = string.format("%d:%d:%d", #sStrength, #sIncome, #sDead)
	});
	iRelaySentTurn = iTurn;
	sRelaySentDead = sDead;
	if ROSE_VERBOSE_LOGS then
		-- A player whose turn has ended may not have its operations processed.
		local bOk, bActive = pcall(function() return Players[iLocal]:IsTurnActive(); end);
		print("Rose_AI_InGame: Rose AI: Bridge relay sent turn " .. iTurn .. " (" .. sWhy .. ")"
			.. ((not bOk) and " (turn activity unreadable)" or (bActive and "" or " while the local turn is not active")));
	end
end

-- ============================================================================
-- Victory relay: the victory pick's UI-only inputs for every alive major
-- (tourism, diplomatic victory points, space race projects done, the Flat
-- Earther agenda), sent by the same machine at the same times as the bridge
-- relay but as their own player operation, so neither message can reject the
-- other. AGENTS.md "Victory relay".
-- ============================================================================
local VICTORY_RELAY_EVENT = "RoseVictoryRelay";

-- Printed text must not hold "%": the engine print reads it as a format string.
local function NoPercent(v) return (string.gsub(tostring(v), "%%", " percent ")); end

-- Each field's first failed read is printed once, so the log shows which reads
-- this UI context lacks; a read answering a non-number counts as failed.
local tVictoryReadWarned = {};
local function ReadVictoryField(sField, fn)
	local bOk, vValue = pcall(fn);
	local bValid = bOk and (type(vValue) == "number" and vValue == vValue or type(vValue) == "boolean");
	if not bValid and not tVictoryReadWarned[sField] then
		tVictoryReadWarned[sField] = true;
		print("Rose_AI_InGame: Rose AI: Victory relay read " .. sField .. " failed; left out: " .. NoPercent(vValue));
	end
	if not bValid then return nil; end
	return vValue;
end

-- The player's agendas, historical first: GetAgendaTypes (base game UI), else
-- the Agenda field of GetAgendasAndVisibilities (Gathering Storm UI).
local function ReadAgendaTypes(pPlayer)
	local bOk, tAgendas = pcall(function() return pPlayer:GetAgendaTypes(); end);
	if bOk and type(tAgendas) == "table" then return tAgendas; end
	local tTypes = {};
	for _, kEntry in ipairs(pPlayer:GetAgendasAndVisibilities()) do table.insert(tTypes, kEntry.Agenda); end
	return tTypes;
end

-- One player's inputs; a field is nil when its read fails.
function RoseGetVictoryInputs(iPlayerID)
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return nil; end
	local bFlat = ReadVictoryField("agendas", function()
		for _, vAgenda in ipairs(ReadAgendaTypes(pPlayer)) do
			local kAgenda = GameInfo.Agendas[vAgenda];
			if kAgenda ~= nil and kAgenda.AgendaType == "AGENDA_FLAT_EARTHER" then return true; end
		end
		return false;
	end);
	return {
		Tourism = ReadVictoryField("tourism", function() return pPlayer:GetStats():GetTourism(); end),
		DiplomaticPoints = ReadVictoryField("diplomatic victory points", function()
			return pPlayer:GetStats():GetDiplomaticVictoryPoints();
		end),
		SpaceProjects = ReadVictoryField("space projects", function()
			local pStats = pPlayer:GetStats();
			local iCount = 0;
			for row in GameInfo.Projects() do
				if row.SpaceRace and row.MaxPlayerInstances == 1 and pStats:GetNumProjectsAdvanced(row.Index) > 0 then
					iCount = iCount + 1;
				end
			end
			return iCount;
		end),
		FlatEarther = bFlat,
	};
end

RoseAI.GetVictoryInputs = RoseGetVictoryInputs;

local function SendVictoryRelay(sWhy)
	if not IsRelaySender() then return; end
	local iTurn = Game.GetCurrentGameTurn();
	local tTourism, tPoints, tProjects, tFlat = {}, {}, {}, {};
	for _, pPlayer in ipairs(PlayerManager.GetAliveMajors()) do
		local iPlayerID = pPlayer:GetID();
		local kInputs = RoseGetVictoryInputs(iPlayerID) or {};
		local sTourism = FormatRelayNumber(kInputs.Tourism);
		if sTourism ~= nil then table.insert(tTourism, iPlayerID .. "=" .. sTourism); end
		local sPoints = FormatRelayNumber(kInputs.DiplomaticPoints);
		if sPoints ~= nil then table.insert(tPoints, iPlayerID .. "=" .. sPoints); end
		local sProjects = FormatRelayNumber(kInputs.SpaceProjects);
		if sProjects ~= nil then table.insert(tProjects, iPlayerID .. "=" .. sProjects); end
		if kInputs.FlatEarther ~= nil then
			table.insert(tFlat, iPlayerID .. "=" .. (kInputs.FlatEarther and "1" or "0"));
		end
	end
	local sTourism, sPoints = JoinSorted(tTourism), JoinSorted(tPoints);
	local sProjects, sFlat = JoinSorted(tProjects), JoinSorted(tFlat);
	UI.RequestPlayerOperation(Game.GetLocalPlayer(), PlayerOperations.EXECUTE_SCRIPT, {
		OnStart = VICTORY_RELAY_EVENT,
		Turn = iTurn,
		Tourism = sTourism,
		Points = sPoints,
		Projects = sProjects,
		Flat = sFlat,
		-- The byte lengths of the four fields, so a message cut short is rejected.
		Check = string.format("%d:%d:%d:%d", #sTourism, #sPoints, #sProjects, #sFlat)
	});
	if ROSE_VERBOSE_LOGS then
		print("Rose_AI_InGame: Rose AI: Victory relay sent turn " .. iTurn .. " (" .. sWhy .. ")");
	end
end

local sVictoryRelayLastError = nil;
local function TrySendVictoryRelay(sWhy)
	local bOk, sError = pcall(SendVictoryRelay, sWhy);
	if not bOk and tostring(sError) ~= sVictoryRelayLastError then
		sVictoryRelayLastError = tostring(sError);
		print("Rose_AI_InGame: Rose AI ERROR: Victory relay: " .. NoPercent(sVictoryRelayLastError));
	end
end

-- A failure is printed once per distinct error.
local sRelayLastError = nil;
local function TrySendBridgeRelay(sWhy)
	local bOk, sError = pcall(SendBridgeRelay, sWhy);
	if not bOk and tostring(sError) ~= sRelayLastError then
		sRelayLastError = tostring(sError);
		print("Rose_AI_InGame: Rose AI ERROR: Bridge relay: " .. sRelayLastError);
	end
end

-- After a later audit this turn: resend when the dead slots changed.
local function ResendIfDeadChanged()
	if iRelaySentTurn ~= Game.GetCurrentGameTurn() or not IsRelaySender() then return; end
	local bOk, sDead = pcall(BuildRelayDead);
	if bOk and sDead ~= sRelaySentDead then TrySendBridgeRelay("dead slots changed"); end
end

local function ShouldAudit()
	return ROSE_VERBOSE_LOGS or IsRelaySender();
end

for sEvent, sWhy in pairs({ LocalPlayerTurnBegin = "turn start", LoadScreenClose = "load" }) do
	if Events[sEvent] ~= nil then
		Events[sEvent].Add(function() TrySendBridgeRelay(sWhy); TrySendVictoryRelay(sWhy); end);
	else
		print("Rose_AI_InGame: Rose AI ERROR: Bridge relay hook " .. sEvent .. " is missing");
	end
end

Events.TurnBegin.Add(function()
	tAuditDirty = {};
	if ShouldAudit() then RunPolicyAudit(nil); end
	if ROSE_VERBOSE_LOGS then
		ReportEraScores();
		ReportStrategicResources();
		ReportMagnusHub();
		ReportLevies();
	end
end);

-- These UI events carry the player ID first (Firaxis handlers filter it to the
-- local player). TurnBegin still audits everyone if they skip AI players.
local function MarkAuditDirty(iPlayerID)
	if type(iPlayerID) == "number" and iPlayerID >= 0 then tAuditDirty[iPlayerID] = true; end
end
for _, sEvent in ipairs({ "CivicCompleted", "GovernmentChanged",
	"GovernmentPolicyChanged", "GovernmentPolicyObsoleted" }) do
	local bOk, sError = pcall(function()
		if Events[sEvent] ~= nil then Events[sEvent].Add(MarkAuditDirty); end
	end);
	if not bOk then
		print("Rose_AI_InGame: Rose AI ERROR: Policy audit hook " .. sEvent .. ": " .. tostring(sError));
	end
end

if ROSE_VERBOSE_LOGS then
	for sEvent, fHandler in pairs({ CityMadePurchase = ReportPurchase, PlayerTurnActivated = StorePurchaseBalance }) do
		if Events[sEvent] ~= nil then
			Events[sEvent].Add(fHandler);
		else
			print("Rose_AI_InGame: Rose AI ERROR: Purchase line hook " .. sEvent .. " is missing");
		end
	end
end

-- Raised after each batch of game-core events, so a deck change is audited
-- once the batch that made it has been published.
if Events.GameCoreEventPublishComplete ~= nil then
	Events.GameCoreEventPublishComplete.Add(function()
		if next(tAuditDirty) == nil then return; end
		local tOnly = tAuditDirty;
		tAuditDirty = {};
		if not ShouldAudit() then return; end
		RunPolicyAudit(tOnly);
		ResendIfDeadChanged();
	end);
end

print("Rose_AI_InGame: Rose AI: InGame military-strength bridge loaded");
