-- ============================================================================
-- Rose AI: the pantheon markers, then the opener markers (their own section
-- below). The pantheon choice scorer reads
-- CITY_HAS_BUILDING, so the Holy Site pantheons carry an inactive Faith
-- signal that hidden marker buildings in the capital cancel or adjust. Sacred
-- Path, Desert Folklore and Dance of the Aurora read a terrain marker (plus a
-- strong one) for rainforest, desert and tundra; River Goddess reads the Khmer
-- marker the same way. A marker is placed in the capital of a religious AI (the
-- religious leader trait) that has no pantheon yet and is due it, and removed
-- everywhere else: after the pantheon, once no longer due, from another city,
-- from a non-religious AI, from a human, city-state or barbarian owner (a
-- captured or taken-over player), and when pillaged (then placed again). Runs
-- from PlayerTurnStarted through UpdatePantheonMarker; everything is read from
-- synchronized game state and re-derived each call, so no machine differs and
-- nothing is saved.
-- AGENTS.md "Holy Site pantheon signals".
-- ============================================================================

local IsEligibleAIPlayer = RoseMod.IsEligibleAIPlayer;
local PlayerHasLeaderTrait = RoseMod.PlayerHasLeaderTrait;

-- A terrain marker needs at least this many matching plots within this many rings of one city; the
-- strong marker needs the larger count.
local PANTHEON_TERRAIN_MIN = 3;
local PANTHEON_TERRAIN_STRONG = 6;
local PANTHEON_TERRAIN_RANGE = 2;

local HOLY_SITE_DISTRICT = "DISTRICT_HOLY_SITE";
local KHMER_CIVILIZATION = "CIVILIZATION_KHMER";
local tReligiousTraits = { "TRAIT_LEADER_RELIGIOUS_MAJOR_CIV" };

-- The terrains a terrain marker counts, by terrain type or by feature (rainforest is a feature; the
-- hills variants count, the mountains do not).
local tTerrainGroups = {
	{ Group = "JUNGLE", Features = { "FEATURE_JUNGLE" } },
	{ Group = "DESERT", Terrains = { "TERRAIN_DESERT", "TERRAIN_DESERT_HILLS" } },
	{ Group = "TUNDRA", Terrains = { "TERRAIN_TUNDRA", "TERRAIN_TUNDRA_HILLS" } },
};

-- The markers, in the order they are placed: a terrain marker is due when the best city has at
-- least Min matching plots of its Group; Khmer has a rule of its own.
local tMarkerDefs = {
	{ Label = "JUNGLE", Building = "BUILDING_ROSE_PANTHEON_MARKER_JUNGLE", Group = "JUNGLE", Min = PANTHEON_TERRAIN_MIN },
	{ Label = "JUNGLE_STRONG", Building = "BUILDING_ROSE_PANTHEON_MARKER_JUNGLE_STRONG", Group = "JUNGLE", Min = PANTHEON_TERRAIN_STRONG },
	{ Label = "DESERT", Building = "BUILDING_ROSE_PANTHEON_MARKER_DESERT", Group = "DESERT", Min = PANTHEON_TERRAIN_MIN },
	{ Label = "DESERT_STRONG", Building = "BUILDING_ROSE_PANTHEON_MARKER_DESERT_STRONG", Group = "DESERT", Min = PANTHEON_TERRAIN_STRONG },
	{ Label = "TUNDRA", Building = "BUILDING_ROSE_PANTHEON_MARKER_TUNDRA", Group = "TUNDRA", Min = PANTHEON_TERRAIN_MIN },
	{ Label = "TUNDRA_STRONG", Building = "BUILDING_ROSE_PANTHEON_MARKER_TUNDRA_STRONG", Group = "TUNDRA", Min = PANTHEON_TERRAIN_STRONG },
	{ Label = "KHMER", Building = "BUILDING_ROSE_PANTHEON_MARKER_KHMER", Kind = "KHMER" },
};

local tMarkers = nil; -- tMarkerDefs with Index (the building index, false when the row is missing)
local tTerrainSets = nil; -- tTerrainGroups resolved: { Group, tTerrains, tFeatures }
local tHolySiteDistricts = nil;
local tExcludingTraits = nil; -- district type -> the traits that exclude it (ExcludedDistricts)
local tCivilizationTraits = nil; -- civilization type -> { trait type -> true }
local bMarkerPantheonWarned = false;
local bMarkerTerrainWarned = false;

-- The markers with their building indices, resolved once. Prints one line for each missing row;
-- that marker alone is then skipped.
local function GetMarkers()
	if tMarkers == nil then
		tMarkers = {};
		for _, kDef in ipairs(tMarkerDefs) do
			local kBuilding = GameInfo.Buildings[kDef.Building];
			local kMarker = { Label = kDef.Label, Group = kDef.Group, Min = kDef.Min, Kind = kDef.Kind, Index = false };
			if kBuilding == nil then
				print("Rose AI: Pantheon marker: no " .. kDef.Building .. " in GameInfo");
			else
				kMarker.Index = kBuilding.Index;
			end
			table.insert(tMarkers, kMarker);
		end
	end
	return tMarkers;
end

local function GetTerrainSets()
	if tTerrainSets == nil then
		tTerrainSets = {};
		for _, kDef in ipairs(tTerrainGroups) do
			local kSet = { Group = kDef.Group, tTerrains = {}, tFeatures = {} };
			for _, sTerrain in ipairs(kDef.Terrains or {}) do
				local kTerrain = GameInfo.Terrains[sTerrain];
				if kTerrain ~= nil then kSet.tTerrains[kTerrain.Index] = true; end
			end
			for _, sFeature in ipairs(kDef.Features or {}) do
				local kFeature = GameInfo.Features[sFeature];
				if kFeature ~= nil then kSet.tFeatures[kFeature.Index] = true; end
			end
			table.insert(tTerrainSets, kSet);
		end
	end
	return tTerrainSets;
end

-- District indices that count as a Holy Site: the district and its unique replacements.
local function GetHolySiteDistricts()
	if tHolySiteDistricts == nil then
		tHolySiteDistricts = {};
		local kHolySite = GameInfo.Districts[HOLY_SITE_DISTRICT];
		if kHolySite ~= nil then tHolySiteDistricts[kHolySite.Index] = true; end
		for kRow in GameInfo.DistrictReplaces() do
			if kRow.ReplacesDistrictType == HOLY_SITE_DISTRICT then
				local kUnique = GameInfo.Districts[kRow.CivUniqueDistrictType];
				if kUnique ~= nil then tHolySiteDistricts[kUnique.Index] = true; end
			end
		end
	end
	return tHolySiteDistricts;
end

-- The traits of the player's civilization (a set), read once for every civilization.
local function GetCivilizationTraits(iPlayerID)
	if tCivilizationTraits == nil then
		tCivilizationTraits = {};
		if GameInfo.CivilizationTraits ~= nil then
			for kRow in GameInfo.CivilizationTraits() do
				local tSet = tCivilizationTraits[kRow.CivilizationType] or {};
				tSet[kRow.TraitType] = true;
				tCivilizationTraits[kRow.CivilizationType] = tSet;
			end
		end
	end
	local pConfig = PlayerConfigurations[iPlayerID];
	return pConfig ~= nil and tCivilizationTraits[pConfig:GetCivilizationTypeName()] or nil;
end

-- Whether the player can build the district: no ExcludedDistricts row for it names a trait of its
-- leader (following InheritFrom) or of its civilization.
local function CanBuildDistrict(iPlayerID, sDistrict)
	if tExcludingTraits == nil then
		tExcludingTraits = {};
		if GameInfo.ExcludedDistricts ~= nil then
			for kRow in GameInfo.ExcludedDistricts() do
				local tList = tExcludingTraits[kRow.DistrictType] or {};
				table.insert(tList, kRow.TraitType);
				tExcludingTraits[kRow.DistrictType] = tList;
			end
		end
	end
	local tExcluding = tExcludingTraits[sDistrict];
	if tExcluding == nil then return true; end
	if PlayerHasLeaderTrait(iPlayerID, tExcluding) then return false; end
	local tSet = GetCivilizationTraits(iPlayerID);
	if tSet ~= nil then
		for _, sTrait in ipairs(tExcluding) do
			if tSet[sTrait] then return false; end
		end
	end
	return true;
end

-- Whether the player can build Holy Sites.
local function CanBuildHolySites(iPlayerID)
	return CanBuildDistrict(iPlayerID, HOLY_SITE_DISTRICT);
end

-- The player's pantheon as a belief index, or nil when it has none. A failed read counts as none
-- and warns once.
local function ReadPantheon(pPlayer)
	local bRead, vBelief = pcall(function()
		local pReligion = pPlayer:GetReligion();
		return pReligion:GetPantheon();
	end);
	if not bRead then
		if not bMarkerPantheonWarned then
			bMarkerPantheonWarned = true;
			print("Rose AI: Pantheon marker cannot read the pantheon (" .. tostring(vBelief)
				.. "); treated as none");
		end
		return nil;
	end
	if type(vBelief) == "number" and vBelief >= 0 then return vBelief; end
	return nil;
end

-- For each terrain group (JUNGLE, DESERT, TUNDRA), the most matching plots any one of the player's
-- cities has: plots one to PANTHEON_TERRAIN_RANGE away, unowned or the player's own. Not a sum over
-- the cities. Plot terrain, feature and owner are synchronized game state.
local function GetPantheonTerrainCounts(pPlayer)
	local iPlayerID = pPlayer:GetID();
	local tSets = GetTerrainSets();
	local tCounts = {};
	for _, kSet in ipairs(tSets) do tCounts[kSet.Group] = 0; end
	for _, pCity in pPlayer:GetCities():Members() do
		local iX, iY = pCity:GetX(), pCity:GetY();
		local tHere = {};
		for _, kSet in ipairs(tSets) do tHere[kSet.Group] = 0; end
		for iDX = -PANTHEON_TERRAIN_RANGE, PANTHEON_TERRAIN_RANGE do
			for iDY = -PANTHEON_TERRAIN_RANGE, PANTHEON_TERRAIN_RANGE do
				local pPlot = Map.GetPlotXY(iX, iY, iDX, iDY);
				if pPlot ~= nil then
					local iDistance = Map.GetPlotDistance(iX, iY, pPlot:GetX(), pPlot:GetY());
					local iOwner = pPlot:GetOwner();
					if iDistance >= 1 and iDistance <= PANTHEON_TERRAIN_RANGE and (iOwner == -1 or iOwner == iPlayerID) then
						local iTerrain, iFeature = pPlot:GetTerrainType(), pPlot:GetFeatureType();
						for _, kSet in ipairs(tSets) do
							if kSet.tTerrains[iTerrain] == true or kSet.tFeatures[iFeature] == true then
								tHere[kSet.Group] = tHere[kSet.Group] + 1;
							end
						end
					end
				end
			end
		end
		for sGroup, iCount in pairs(tHere) do
			if iCount > tCounts[sGroup] then tCounts[sGroup] = iCount; end
		end
	end
	return tCounts;
end

-- Whether the marker is due in the capital of a player that passed the common base (a religious
-- eligible AI with a capital and no pantheon). bCanHolySite and bKhmer describe the player; tCounts is the
-- terrain counts, nil when they could not be read.
local function IsMarkerDue(kMarker, bCanHolySite, bKhmer, tCounts)
	if not bCanHolySite then return false; end
	if kMarker.Kind == "KHMER" then return bKhmer; end
	return tCounts ~= nil and tCounts[kMarker.Group] >= kMarker.Min;
end

-- Brings every city of the player in line: each marker the player is due in the capital, none in any
-- other city or for a player not due it.
local function UpdatePantheonMarker(iPlayerID)
	local tMarkerList = GetMarkers();
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return; end
	local pCities = pPlayer:GetCities();
	if pCities == nil then return; end
	local pCapital = pCities:GetCapitalCity();
	local bBase = pCapital ~= nil and IsEligibleAIPlayer(pPlayer) and ReadPantheon(pPlayer) == nil
		and PlayerHasLeaderTrait(iPlayerID, tReligiousTraits);
	local iCapitalID = pCapital ~= nil and pCapital:GetID() or nil;
	local bCanHolySite, bKhmer, tCounts = false, false, nil;
	if bBase then
		bCanHolySite = CanBuildHolySites(iPlayerID);
		local pConfig = PlayerConfigurations[iPlayerID];
		bKhmer = pConfig ~= nil and pConfig:GetCivilizationTypeName() == KHMER_CIVILIZATION;
		if bCanHolySite then
			for _, kMarker in ipairs(tMarkerList) do
				if kMarker.Group ~= nil and kMarker.Index ~= false then
					-- A failed count leaves the terrain markers out; the others carry on.
					local bCounted, vCounts = pcall(GetPantheonTerrainCounts, pPlayer);
					if bCounted then
						tCounts = vCounts;
					elseif not bMarkerTerrainWarned then
						bMarkerTerrainWarned = true;
						print("Rose AI: Pantheon marker cannot count terrain (" .. tostring(vCounts)
							.. "); terrain markers not placed");
					end
					break;
				end
			end
		end
	end
	for _, pCity in pCities:Members() do
		local iCityID = pCity:GetID();
		local pBuildings = pCity:GetBuildings();
		for _, kMarker in ipairs(tMarkerList) do
			local iIndex = kMarker.Index;
			if iIndex ~= false then
				local bDue = bBase and IsMarkerDue(kMarker, bCanHolySite, bKhmer, tCounts);
				local bHere = bDue and iCityID == iCapitalID;
				local bPresent = pBuildings:HasBuilding(iIndex);
				local bPillaged = bPresent and pBuildings:IsPillaged(iIndex);
				if bPresent and (not bHere or bPillaged) then
					pBuildings:RemoveBuilding(iIndex);
					pCity:GetBuildQueue():RemoveBuilding(iIndex);
					bPresent = false;
					print("Rose AI: Removed pantheon marker " .. kMarker.Label .. " player " .. iPlayerID .. " city " .. iCityID
						.. (bPillaged and " (pillaged)" or (bDue and " (not the capital)" or " (not due)")));
				end
				if bHere and not bPresent then
					-- Ordinary district buildings use (building, percent); only placed buildings need a plot.
					pCity:GetBuildQueue():CreateIncompleteBuilding(iIndex, 100);
					if pBuildings:HasBuilding(iIndex) then
						print("Rose AI: Added pantheon marker " .. kMarker.Label .. " player " .. iPlayerID .. " city " .. iCityID);
					else
						print("Rose AI ERROR: Pantheon marker " .. kMarker.Label .. " creation failed player " .. iPlayerID
							.. " city " .. iCityID);
					end
				end
			end
		end
	end
end

-- ============================================================================
-- Opener markers. The district chooser scores a district's own modifiers and
-- reads CITY_HAS_BUILDING, so the Holy Site, the Harbor and the Commercial Hub
-- (and their unique replacements) carry an inactive Food and Production signal
-- that counts only in a city holding that district's opener marker
-- (choices/Rose_Policy_Signals.sql). Each AI has one opener: Holy Site for a
-- religious AI that can build it, else Harbor for a naval one (the naval-bias
-- leader trait, or a civilization whose unique district replaces the Harbor)
-- whose capital has sea, not a lake, within OPENER_SEA_RANGE plots, else
-- Commercial Hub. Its marker is in every city of the AI while the game
-- era is at most OPENER_LAST_ERA and the AI has placed fewer than
-- OPENER_DISTRICT_CAP of the opener's districts (unique replacements, unfinished
-- and pillaged ones included), and removed everywhere else: after that era or
-- that count, from another opener's AI, from a human, city-state or barbarian
-- owner, and when pillaged (then placed again). The opener's tech carries the
-- same signal for each city holding both the opener marker and the tech marker;
-- the tech marker is in at most OPENER_TECH_CITIES cities (the capital, then
-- the lowest city ids) while the opener marker is due and the tech is
-- unresearched. Runs from PlayerTurnStarted through UpdateOpenerMarkers on
-- synchronized game state only, re-derived each call.
-- AGENTS.md "Opener district signals".
-- ============================================================================

local OPENER_LAST_ERA = "ERA_MEDIEVAL";
local OPENER_DISTRICT_CAP = 3;
local OPENER_TECH_CITIES = 3;
local OPENER_TECH_MARKER = "BUILDING_ROSE_OPENER_TECH_MARKER";
local OPENER_SEA_RANGE = 2;
local HARBOR_DISTRICT = "DISTRICT_HARBOR";
local COMMERCIAL_HUB_DISTRICT = "DISTRICT_COMMERCIAL_HUB";
local tNavalTraits = { "TRAIT_LEADER_ROSE_NAVAL_BIAS" };

local tOpenerDefs = {
	{ Label = "HOLY_SITE", Building = "BUILDING_ROSE_OPENER_MARKER_HOLY_SITE", District = HOLY_SITE_DISTRICT, Tech = "TECH_ASTROLOGY" },
	{ Label = "HARBOR", Building = "BUILDING_ROSE_OPENER_MARKER_HARBOR", District = HARBOR_DISTRICT, Tech = "TECH_CELESTIAL_NAVIGATION" },
	{ Label = "COMMERCIAL_HUB", Building = "BUILDING_ROSE_OPENER_MARKER_COMMERCIAL_HUB", District = COMMERCIAL_HUB_DISTRICT, Tech = "TECH_CURRENCY" },
};

-- tOpenerDefs with Index (the building index, false when the row is missing), tDistricts (the
-- district and its unique replacements, by index) and TechIndex (false when the row is missing)
local tOpenerMarkers = nil;
local iOpenerTechMarker = nil; -- the tech marker's building index, false when the row is missing
local tHarborTraits = nil; -- civilization traits whose unique district replaces the Harbor
local iOpenerLastEra = nil;
local sOpenerEraSource = nil;
local bOpenerEraWarned = false;
local bOpenerDistrictsWarned = false;
local bOpenerTechWarned = false;
local bOpenerSeaWarned = false;

-- The opener markers with their building indices, districts and techs, resolved once. Prints one
-- line for each missing row; that marker, or its tech signal, alone is then skipped.
local function GetOpenerMarkers()
	if tOpenerMarkers == nil then
		tOpenerMarkers = {};
		for _, kDef in ipairs(tOpenerDefs) do
			local kBuilding = GameInfo.Buildings[kDef.Building];
			local kMarker = { Label = kDef.Label, Index = false, tDistricts = {}, TechIndex = false };
			if kBuilding == nil then
				print("Rose AI: Opener marker: no " .. kDef.Building .. " in GameInfo");
			else
				kMarker.Index = kBuilding.Index;
			end
			local kDistrict = GameInfo.Districts[kDef.District];
			if kDistrict ~= nil then kMarker.tDistricts[kDistrict.Index] = true; end
			for kRow in GameInfo.DistrictReplaces() do
				if kRow.ReplacesDistrictType == kDef.District then
					local kUnique = GameInfo.Districts[kRow.CivUniqueDistrictType];
					if kUnique ~= nil then kMarker.tDistricts[kUnique.Index] = true; end
				end
			end
			local kTech = GameInfo.Technologies ~= nil and GameInfo.Technologies[kDef.Tech] or nil;
			if kTech == nil then
				print("Rose AI: Opener marker: no " .. kDef.Tech .. " in GameInfo");
			else
				kMarker.TechIndex = kTech.Index;
			end
			table.insert(tOpenerMarkers, kMarker);
		end
		local kTechMarker = GameInfo.Buildings[OPENER_TECH_MARKER];
		iOpenerTechMarker = kTechMarker ~= nil and kTechMarker.Index or false;
		if kTechMarker == nil then print("Rose AI: Opener marker: no " .. OPENER_TECH_MARKER .. " in GameInfo"); end
	end
	return tOpenerMarkers;
end

-- How many of the marker's districts the player has placed, unfinished and pillaged ones included;
-- nil when they cannot be read (warned once).
local function CountOpenerDistricts(pPlayer, kMarker)
	local bOk, vCount = pcall(function()
		local iCount = 0;
		for _, pDistrict in pPlayer:GetDistricts():Members() do
			if kMarker.tDistricts[pDistrict:GetType()] then iCount = iCount + 1; end
		end
		return iCount;
	end);
	if bOk then return vCount; end
	if not bOpenerDistrictsWarned then
		bOpenerDistrictsWarned = true;
		print("Rose AI: Opener marker cannot count districts (" .. tostring(vCount) .. "); no cap applied");
	end
	return nil;
end

-- Whether the player has researched the tech; nil when it cannot be read (warned once).
local function HasOpenerTech(pPlayer, iTech)
	local bOk, vHas = pcall(function() return pPlayer:GetTechs():HasTech(iTech); end);
	if bOk then return vHas == true; end
	if not bOpenerTechWarned then
		bOpenerTechWarned = true;
		print("Rose AI: Opener marker cannot read techs (" .. tostring(vHas) .. "); tech marker not placed");
	end
	return nil;
end

-- The ids of the cities that get the tech marker (a set): the capital, then the lowest city ids,
-- OPENER_TECH_CITIES in all.
local function GetOpenerTechCities(pCities)
	local pCapital = pCities:GetCapitalCity();
	local iCapitalID = pCapital ~= nil and pCapital:GetID() or nil;
	local tIDs = {};
	for _, pCity in pCities:Members() do table.insert(tIDs, pCity:GetID()); end
	table.sort(tIDs, function(a, b)
		if a == iCapitalID then return b ~= iCapitalID; end
		if b == iCapitalID then return false; end
		return a < b;
	end);
	local tSet = {};
	for i = 1, math.min(OPENER_TECH_CITIES, #tIDs) do tSet[tIDs[i]] = true; end
	return tSet;
end

-- Whether the openers still run: the game era (the player's era where the game has none) is at
-- most OPENER_LAST_ERA. An unreadable era or a missing era row counts as past it (warned once).
local function IsOpenerEra(pPlayer)
	if iOpenerLastEra == nil then
		local kEra = GameInfo.Eras[OPENER_LAST_ERA];
		iOpenerLastEra = kEra ~= nil and kEra.Index or false;
	end
	local bOk, iEra = pcall(function() return Game.GetEras():GetCurrentEra(); end);
	local sSource = "game";
	if not bOk or type(iEra) ~= "number" then
		bOk, iEra = pcall(function() return pPlayer:GetEra(); end);
		sSource = "player";
	end
	if iOpenerLastEra == false or not bOk or type(iEra) ~= "number" then
		if not bOpenerEraWarned then
			bOpenerEraWarned = true;
			print("Rose AI: Opener marker cannot read the era"
				.. (iOpenerLastEra == false and (" (no " .. OPENER_LAST_ERA .. ")") or (" (" .. tostring(iEra) .. ")"))
				.. "; markers not placed");
		end
		return false;
	end
	if sOpenerEraSource ~= sSource then
		sOpenerEraSource = sSource;
		print("Rose AI: Opener markers read the " .. sSource .. " era");
	end
	return iEra <= iOpenerLastEra;
end

-- Whether the player is naval: a naval-bias leader, or a civilization whose unique district
-- replaces the Harbor.
local function IsNavalPlayer(iPlayerID)
	if PlayerHasLeaderTrait(iPlayerID, tNavalTraits) then return true; end
	if tHarborTraits == nil then
		tHarborTraits = {};
		for kRow in GameInfo.DistrictReplaces() do
			if kRow.ReplacesDistrictType == HARBOR_DISTRICT then
				local kUnique = GameInfo.Districts[kRow.CivUniqueDistrictType];
				if kUnique ~= nil and kUnique.TraitType ~= nil then tHarborTraits[kUnique.TraitType] = true; end
			end
		end
	end
	local tSet = GetCivilizationTraits(iPlayerID);
	if tSet ~= nil then
		for sTrait in pairs(tHarborTraits) do
			if tSet[sTrait] then return true; end
		end
	end
	return false;
end

-- Whether the city has sea (water that is not a lake) within OPENER_SEA_RANGE plots. A failed read
-- counts as sea, the rule before the check (warned once).
local function HasSeaNear(pCity)
	local bOk, vSea = pcall(function()
		local iX, iY = pCity:GetX(), pCity:GetY();
		for iDX = -OPENER_SEA_RANGE, OPENER_SEA_RANGE do
			for iDY = -OPENER_SEA_RANGE, OPENER_SEA_RANGE do
				local pPlot = Map.GetPlotXY(iX, iY, iDX, iDY);
				if pPlot ~= nil and pPlot:IsWater() and not pPlot:IsLake() then
					local iDistance = Map.GetPlotDistance(iX, iY, pPlot:GetX(), pPlot:GetY());
					if iDistance >= 1 and iDistance <= OPENER_SEA_RANGE then return true; end
				end
			end
		end
		return false;
	end);
	if bOk then return vSea; end
	if not bOpenerSeaWarned then
		bOpenerSeaWarned = true;
		print("Rose AI: Opener marker cannot read the sea (" .. tostring(vSea) .. "); naval AIs keep the Harbor");
	end
	return true;
end

-- The player's opener label: HOLY_SITE, HARBOR (a naval AI whose capital has sea nearby) or
-- COMMERCIAL_HUB, or nil when it can build none.
local function GetOpenerLabel(iPlayerID, pCapital)
	if PlayerHasLeaderTrait(iPlayerID, tReligiousTraits) and CanBuildDistrict(iPlayerID, HOLY_SITE_DISTRICT) then
		return "HOLY_SITE";
	end
	if IsNavalPlayer(iPlayerID) and CanBuildDistrict(iPlayerID, HARBOR_DISTRICT)
		and pCapital ~= nil and HasSeaNear(pCapital) then
		return "HARBOR";
	end
	if CanBuildDistrict(iPlayerID, COMMERCIAL_HUB_DISTRICT) then return "COMMERCIAL_HUB"; end
	return nil;
end

-- Removes the marker when present but not wanted here or pillaged, and places it when wanted and
-- missing; sWhy is the removal reason when not pillaged.
local function SyncOpenerMarker(pCity, iPlayerID, sLabel, iIndex, bWant, sWhy)
	local iCityID = pCity:GetID();
	local pBuildings = pCity:GetBuildings();
	local bPresent = pBuildings:HasBuilding(iIndex);
	local bPillaged = bPresent and pBuildings:IsPillaged(iIndex);
	if bPresent and (not bWant or bPillaged) then
		pBuildings:RemoveBuilding(iIndex);
		pCity:GetBuildQueue():RemoveBuilding(iIndex);
		bPresent = false;
		print("Rose AI: Removed opener marker " .. sLabel .. " player " .. iPlayerID .. " city " .. iCityID
			.. " (" .. (bPillaged and "pillaged" or sWhy) .. ")");
	end
	if bWant and not bPresent then
		pCity:GetBuildQueue():CreateIncompleteBuilding(iIndex, 100);
		if pBuildings:HasBuilding(iIndex) then
			print("Rose AI: Added opener marker " .. sLabel .. " player " .. iPlayerID .. " city " .. iCityID);
		else
			print("Rose AI ERROR: Opener marker " .. sLabel .. " creation failed player " .. iPlayerID
				.. " city " .. iCityID);
		end
	end
end

-- Brings every city of the player in line: its opener's marker in every city while the openers run
-- and the cap is not reached, the tech marker in the tech cities while the opener's tech is
-- unresearched, no other marker, and none for a player not due one.
local function UpdateOpenerMarkers(iPlayerID)
	local tMarkerList = GetOpenerMarkers();
	local pPlayer = Players[iPlayerID];
	if pPlayer == nil then return; end
	local pCities = pPlayer:GetCities();
	if pCities == nil then return; end
	local sDue, sCapped = nil, nil;
	if IsEligibleAIPlayer(pPlayer) and IsOpenerEra(pPlayer) then sDue = GetOpenerLabel(iPlayerID, pCities:GetCapitalCity()); end
	local kDue = nil;
	for _, kMarker in ipairs(tMarkerList) do
		if kMarker.Label == sDue then kDue = kMarker; end
	end
	if kDue ~= nil then
		local iPlaced = CountOpenerDistricts(pPlayer, kDue);
		if iPlaced ~= nil and iPlaced >= OPENER_DISTRICT_CAP then
			sCapped, sDue, kDue = sDue, nil, nil;
		end
	end
	local tTechCities, sTechWhy = nil, sCapped ~= nil and ("cap " .. OPENER_DISTRICT_CAP) or "not due";
	if kDue ~= nil and kDue.Index ~= false and kDue.TechIndex ~= false and iOpenerTechMarker ~= false then
		local bHasTech = HasOpenerTech(pPlayer, kDue.TechIndex);
		if bHasTech == false then
			tTechCities, sTechWhy = GetOpenerTechCities(pCities), "not a tech city";
		elseif bHasTech == true then
			sTechWhy = "researched";
		end
	end
	for _, pCity in pCities:Members() do
		for _, kMarker in ipairs(tMarkerList) do
			if kMarker.Index ~= false then
				SyncOpenerMarker(pCity, iPlayerID, kMarker.Label, kMarker.Index, kMarker.Label == sDue,
					kMarker.Label == sCapped and ("cap " .. OPENER_DISTRICT_CAP) or "not due");
			end
		end
		if iOpenerTechMarker ~= false then
			SyncOpenerMarker(pCity, iPlayerID, "TECH", iOpenerTechMarker,
				tTechCities ~= nil and tTechCities[pCity:GetID()] == true, sTechWhy);
		end
	end
end

RoseMod.GetHolySiteDistricts = GetHolySiteDistricts;
RoseMod.CanBuildHolySites = CanBuildHolySites;
RoseMod.UpdateOpenerMarkers = UpdateOpenerMarkers;
RoseMod.GetPantheonMarkers = GetMarkers;
RoseMod.GetPantheonTerrainCounts = GetPantheonTerrainCounts;
RoseMod.UpdatePantheonMarker = UpdatePantheonMarker;
