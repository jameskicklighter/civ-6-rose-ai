-- ============================================================================
-- Rose AI: policy, government and Government Plaza entries of the inactive choice-signal
-- registry (Rose_Belief_Signals.sql), then every registered signal's
-- requirements, modifier and attachment, then the opener district signals
-- and their markers. The AI choice scorer reads only
-- SubjectRequirementSetId and only its registered requirement types; the
-- impossible owner gates keep every signal inactive in gameplay.
-- AGENTS.md "### choices/Rose_Policy_Signals.sql", "AI scorer requirement rule".
-- ============================================================================

-- Adjacency cards: +5 of the card's yield per point of the district's
-- adjacency yield in each city, up to 10 points, as ten +5 tiers (adjacency
-- 1 or more, 2 or more, ... 10 or more; the tier is GateValue); combined
-- cards get tiers per district (both add up);
-- AGENTS.md "Adjacency cards", "Inclusive OR replacements"
WITH AdjacencyCards (CardId, SourceType, YieldType) AS (VALUES
('ROSE_CHOICE_POLICY_NATURAL_PHILOSOPHY', 'POLICY_NATURAL_PHILOSOPHY', 'YIELD_SCIENCE'),
('ROSE_CHOICE_POLICY_SCRIPTURE', 'POLICY_SCRIPTURE', 'YIELD_FAITH'),
('ROSE_CHOICE_POLICY_AESTHETICS', 'POLICY_AESTHETICS', 'YIELD_CULTURE'),
('ROSE_CHOICE_POLICY_TOWN_CHARTERS', 'POLICY_TOWN_CHARTERS', 'YIELD_GOLD'),
('ROSE_CHOICE_POLICY_NAVAL_INFRASTRUCTURE', 'POLICY_NAVAL_INFRASTRUCTURE', 'YIELD_GOLD'),
('ROSE_CHOICE_POLICY_CRAFTSMEN', 'POLICY_CRAFTSMEN', 'YIELD_PRODUCTION'),
('ROSE_CHOICE_POLICY_FIVE_YEAR_PLAN_SCIENCE', 'POLICY_FIVE_YEAR_PLAN', 'YIELD_SCIENCE'),
('ROSE_CHOICE_POLICY_FIVE_YEAR_PLAN_PRODUCTION', 'POLICY_FIVE_YEAR_PLAN', 'YIELD_PRODUCTION'),
('ROSE_CHOICE_POLICY_ECONOMIC_UNION_COMMERCIAL', 'POLICY_ECONOMIC_UNION', 'YIELD_GOLD'),
('ROSE_CHOICE_POLICY_ECONOMIC_UNION_HARBOR', 'POLICY_ECONOMIC_UNION', 'YIELD_GOLD')
),
Tiers (Tier) AS (VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9), (10))
INSERT INTO RoseChoiceBiases (BiasId, SourceKind, SourceType, Amount, GateType, GateValue, YieldType)
SELECT c.CardId || '_ADJ' || t.Tier, 'POLICY', c.SourceType, 5, 'ADJACENCY', t.Tier, c.YieldType
FROM AdjacencyCards c
CROSS JOIN Tiers t
JOIN Policies source ON source.PolicyType = c.SourceType;

-- Serfdom and Public Works: one player envoy signal each, sized to keep the
-- Builder charge card slotted against the adjacency cards;
-- AGENTS.md "Serfdom/Public Works"
WITH ChoiceSources (BiasId, SourceType, Amount, GateType, YieldType) AS (VALUES
('ROSE_CHOICE_POLICY_SERFDOM', 'POLICY_SERFDOM', 3, 'ALWAYS', NULL),
('ROSE_CHOICE_POLICY_PUBLIC_WORKS', 'POLICY_PUBLIC_WORKS', 5, 'ALWAYS', NULL)
)
INSERT INTO RoseChoiceBiases (BiasId, SourceKind, SourceType, Amount, GateType, YieldType)
SELECT b.BiasId, 'POLICY', b.SourceType, b.Amount, b.GateType, b.YieldType
FROM ChoiceSources b
JOIN Policies source ON source.PolicyType = b.SourceType;

-- Government envoy signals, by tier: +5 each in tier 2, +10 in tier 3 (generic
-- 9 plus the leader-specific 1: the scorer reads no owner condition, so every
-- AI sees both), +15 in tier 4; AGENTS.md "Government signals", "Government scorer"
WITH ChoiceSources (BiasId, SourceKind, SourceType, Amount, GateType, GateValue) AS (VALUES
('ROSE_CHOICE_GOV_MONARCHY_NON_FOUNDER',
 'GOVERNMENT', 'GOVERNMENT_MONARCHY', 5, 'NON_FOUNDER', NULL),
('ROSE_CHOICE_GOV_MERCHANT_REPUBLIC_NON_FOUNDER',
 'GOVERNMENT', 'GOVERNMENT_MERCHANT_REPUBLIC', 5, 'NON_FOUNDER', NULL),
('ROSE_CHOICE_GOV_THEOCRACY_FOUNDER',
 'GOVERNMENT', 'GOVERNMENT_THEOCRACY', 5, 'FOUNDER', NULL),
('ROSE_CHOICE_GOV_COMMUNISM_GENERIC',
 'GOVERNMENT', 'GOVERNMENT_COMMUNISM', 9, 'ALWAYS', NULL),
('ROSE_CHOICE_GOV_DEMOCRACY_GENERIC',
 'GOVERNMENT', 'GOVERNMENT_DEMOCRACY', 9, 'ALWAYS', NULL),
('ROSE_CHOICE_GOV_FASCISM_GENERIC',
 'GOVERNMENT', 'GOVERNMENT_FASCISM', 9, 'ALWAYS', NULL),
('ROSE_CHOICE_GOV_COMMUNISM_SCIENCE',
 'GOVERNMENT', 'GOVERNMENT_COMMUNISM', 1, 'LEADER_TRAIT',
 'TRAIT_LEADER_SCIENCE_MAJOR_CIV'),
('ROSE_CHOICE_GOV_DEMOCRACY_CULTURE',
 'GOVERNMENT', 'GOVERNMENT_DEMOCRACY', 1, 'LEADER_TRAIT',
 'TRAIT_LEADER_CULTURAL_MAJOR_CIV'),
('ROSE_CHOICE_GOV_FASCISM_MILITARY',
 'GOVERNMENT', 'GOVERNMENT_FASCISM', 1, 'LEADER_TRAIT',
 'TRAIT_LEADER_AGGRESSIVE_MILITARY'),
('ROSE_CHOICE_GOV_CORPORATE_LIBERTARIANISM',
 'GOVERNMENT', 'GOVERNMENT_CORPORATE_LIBERTARIANISM', 15, 'ALWAYS', NULL),
('ROSE_CHOICE_GOV_DIGITAL_DEMOCRACY',
 'GOVERNMENT', 'GOVERNMENT_DIGITAL_DEMOCRACY', 15, 'ALWAYS', NULL),
('ROSE_CHOICE_GOV_SYNTHETIC_TECHNOCRACY',
 'GOVERNMENT', 'GOVERNMENT_SYNTHETIC_TECHNOCRACY', 15, 'ALWAYS', NULL)
)
INSERT INTO RoseChoiceBiases
    (BiasId, SourceKind, SourceType, Amount, GateType, GateValue)
SELECT b.* FROM ChoiceSources b
WHERE ((b.SourceKind = 'POLICY' AND EXISTS
        (SELECT 1 FROM Policies WHERE PolicyType = b.SourceType))
    OR (b.SourceKind = 'GOVERNMENT' AND EXISTS
        (SELECT 1 FROM Governments WHERE GovernmentType = b.SourceType)))
  AND (b.GateType <> 'LEADER_TRAIT' OR EXISTS
       (SELECT 1 FROM Traits WHERE TraitType = b.GateValue));

-- Minimum adjacency of an adjacency gate without a tier of its own (Work
-- Ethic); AGENTS.md "Follower-belief yield signals"
INSERT INTO GlobalParameters (Name, Value) VALUES
('ROSE_CHOICE_MIN_ADJACENCY', '3');

-- District gates of the cards (the yield is the adjacency to test), one per
-- tier, then resolved to the districts present; AGENTS.md "Adjacency cards"
WITH DistrictGates (CardId, DistrictType, YieldType) AS (VALUES
('ROSE_CHOICE_POLICY_NATURAL_PHILOSOPHY', 'DISTRICT_CAMPUS', 'YIELD_SCIENCE'),
('ROSE_CHOICE_POLICY_SCRIPTURE', 'DISTRICT_HOLY_SITE', 'YIELD_FAITH'),
('ROSE_CHOICE_POLICY_AESTHETICS', 'DISTRICT_THEATER', 'YIELD_CULTURE'),
('ROSE_CHOICE_POLICY_TOWN_CHARTERS', 'DISTRICT_COMMERCIAL_HUB', 'YIELD_GOLD'),
('ROSE_CHOICE_POLICY_NAVAL_INFRASTRUCTURE', 'DISTRICT_HARBOR', 'YIELD_GOLD'),
('ROSE_CHOICE_POLICY_CRAFTSMEN', 'DISTRICT_INDUSTRIAL_ZONE', 'YIELD_PRODUCTION'),
('ROSE_CHOICE_POLICY_FIVE_YEAR_PLAN_SCIENCE', 'DISTRICT_CAMPUS', 'YIELD_SCIENCE'),
('ROSE_CHOICE_POLICY_FIVE_YEAR_PLAN_PRODUCTION', 'DISTRICT_INDUSTRIAL_ZONE', 'YIELD_PRODUCTION'),
('ROSE_CHOICE_POLICY_ECONOMIC_UNION_COMMERCIAL', 'DISTRICT_COMMERCIAL_HUB', 'YIELD_GOLD'),
('ROSE_CHOICE_POLICY_ECONOMIC_UNION_HARBOR', 'DISTRICT_HARBOR', 'YIELD_GOLD')
)
INSERT INTO RoseChoiceDistricts (BiasId, DistrictType, YieldType)
SELECT b.BiasId, d.DistrictType, d.YieldType FROM DistrictGates d
JOIN RoseChoiceBiases b ON b.BiasId = d.CardId || '_ADJ' || b.GateValue;

-- Base districts only: the scorer's district requirements also match their
-- unique replacements; AGENTS.md "Card value shown by Extended Policy Cards"
INSERT INTO RoseChoiceResolvedDistricts (BiasId, DistrictType, YieldType)
SELECT gate.* FROM RoseChoiceDistricts gate
JOIN Districts d ON d.DistrictType = gate.DistrictType;

-- A district signal without its district would have a gate the scorer sees
-- empty, which passes every city: drop it; AGENTS.md "AI scorer requirement rule"
DELETE FROM RoseChoiceBiases
WHERE GateType IN ('ADJACENCY', 'HOLY_SITE')
  AND BiasId NOT IN (SELECT BiasId FROM RoseChoiceResolvedDistricts);

-- A capital penalty stands only with its Palace, its marker and the marker
-- signal that cancels it (a CAPITAL signal needs only the Palace);
-- AGENTS.md "Holy Site pantheon signals"
DELETE FROM RoseChoiceBiases
WHERE GateType IN ('PALACE', 'CAPITAL', 'CAPITAL_MARKER')
  AND NOT EXISTS (SELECT 1 FROM Buildings WHERE BuildingType = 'BUILDING_PALACE');
DELETE FROM RoseChoiceBiases
WHERE GateType = 'CAPITAL_MARKER'
  AND (GateValue IS NULL
    OR NOT EXISTS (SELECT 1 FROM Buildings WHERE BuildingType = RoseChoiceBiases.GateValue));
DELETE FROM RoseChoiceBiases
WHERE GateType = 'PALACE'
  AND (NOT EXISTS (SELECT 1 FROM RoseChoiceBiases cancel
                   WHERE cancel.SourceType = RoseChoiceBiases.SourceType
                     AND cancel.GateType = 'CAPITAL_MARKER'
                     AND cancel.Amount = -RoseChoiceBiases.Amount
                     AND cancel.YieldType = RoseChoiceBiases.YieldType));

-- City subject gates: TEST_ALL of the high-adjacency, presence or Palace
-- requirement (the capital marker gate holds the Palace and the marker) and
-- "has Future Civic" (added below). The scorer drops the unregistered civic
-- requirement and sees the city tests alone; Real Modifier Analysis (Extended
-- Policy Cards' card values) fails it and leaves the signal out;
-- AGENTS.md "Adjacency cards", "Follower-belief yield signals",
-- "Card value shown by Extended Policy Cards", "Holy Site pantheon signals"
INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'REQUIREMENTSET_TEST_ALL'
FROM RoseChoiceBiases WHERE GateType IN ('ADJACENCY', 'HOLY_SITE', 'CAPITAL_MARKER', 'PALACE', 'CAPITAL');

INSERT INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_CHOICE_REQ_DISTRICT_' || gate.BiasId || '_' || gate.DistrictType,
       CASE WHEN b.GateType = 'ADJACENCY' THEN 'REQUIREMENT_CITY_HAS_HIGH_ADJACENCY_DISTRICT'
            ELSE 'REQUIREMENT_CITY_HAS_DISTRICT' END
FROM RoseChoiceResolvedDistricts gate
JOIN RoseChoiceBiases b ON b.BiasId = gate.BiasId;

INSERT INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_CHOICE_REQ_DISTRICT_' || gate.BiasId || '_' || gate.DistrictType,
       'DistrictType', gate.DistrictType
FROM RoseChoiceResolvedDistricts gate
UNION ALL
SELECT 'ROSE_CHOICE_REQ_DISTRICT_' || gate.BiasId || '_' || gate.DistrictType,
       'YieldType', gate.YieldType
FROM RoseChoiceResolvedDistricts gate
JOIN RoseChoiceBiases b ON b.BiasId = gate.BiasId WHERE b.GateType = 'ADJACENCY'
UNION ALL
SELECT 'ROSE_CHOICE_REQ_DISTRICT_' || gate.BiasId || '_' || gate.DistrictType,
       'Amount', COALESCE(b.GateValue,
           (SELECT Value FROM GlobalParameters WHERE Name = 'ROSE_CHOICE_MIN_ADJACENCY'))
FROM RoseChoiceResolvedDistricts gate
JOIN RoseChoiceBiases b ON b.BiasId = gate.BiasId WHERE b.GateType = 'ADJACENCY';

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId,
       'ROSE_CHOICE_REQ_DISTRICT_' || BiasId || '_' || DistrictType
FROM RoseChoiceResolvedDistricts;

-- The capital test of the Palace, capital and capital marker gates;
-- AGENTS.md "Holy Site pantheon signals"
INSERT INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_CHOICE_REQ_PALACE', 'REQUIREMENT_CITY_HAS_BUILDING'
WHERE EXISTS (SELECT 1 FROM RoseChoiceBiases WHERE GateType IN ('PALACE', 'CAPITAL', 'CAPITAL_MARKER'));

INSERT INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_CHOICE_REQ_PALACE', 'BuildingType', 'BUILDING_PALACE'
WHERE EXISTS (SELECT 1 FROM RoseChoiceBiases WHERE GateType IN ('PALACE', 'CAPITAL', 'CAPITAL_MARKER'));

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'ROSE_CHOICE_REQ_PALACE'
FROM RoseChoiceBiases WHERE GateType IN ('PALACE', 'CAPITAL', 'CAPITAL_MARKER');

-- The marker test of each capital marker gate: its own marker building
-- (GateValue; defined in Rose_Belief_Signals.sql and placed by
-- scripts/Rose_AI_Choices.lua); AGENTS.md "Holy Site pantheon signals"
INSERT INTO Requirements (RequirementId, RequirementType)
SELECT DISTINCT 'ROSE_CHOICE_REQ_HAS_' || GateValue, 'REQUIREMENT_CITY_HAS_BUILDING'
FROM RoseChoiceBiases WHERE GateType = 'CAPITAL_MARKER';

INSERT INTO RequirementArguments (RequirementId, Name, Value)
SELECT DISTINCT 'ROSE_CHOICE_REQ_HAS_' || GateValue, 'BuildingType', GateValue
FROM RoseChoiceBiases WHERE GateType = 'CAPITAL_MARKER';

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'ROSE_CHOICE_REQ_HAS_' || GateValue
FROM RoseChoiceBiases WHERE GateType = 'CAPITAL_MARKER';

-- Government owner eligibility (founder, non-founder, leader trait), kept
-- although the scorer skips owner requirements; AGENTS.md "Government signals"
INSERT INTO Requirements (RequirementId, RequirementType, Inverse)
SELECT 'ROSE_CHOICE_REQ_GATE_' || BiasId, 'REQUIREMENT_PLAYER_IS_RELIGION_FOUNDER',
       CASE WHEN GateType = 'FOUNDER' THEN 0 ELSE 1 END
FROM RoseChoiceBiases WHERE GateType IN ('FOUNDER', 'NON_FOUNDER');

INSERT INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_CHOICE_REQ_GATE_' || BiasId, 'REQUIREMENT_PLAYER_HAS_CIVILIZATION_OR_LEADER_TRAIT'
FROM RoseChoiceBiases WHERE GateType = 'LEADER_TRAIT';

INSERT INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_CHOICE_REQ_GATE_' || BiasId, 'TraitType', GateValue
FROM RoseChoiceBiases WHERE GateType = 'LEADER_TRAIT';

-- Owner sets: AI only, the eligibility above, and for yield signals both
-- having and lacking Future Civic (TEST_ALL: no player passes);
-- AGENTS.md "Inactive preference signals"
INSERT INTO Requirements (RequirementId, RequirementType, Inverse) VALUES
('ROSE_CHOICE_REQ_AI', 'REQUIREMENT_PLAYER_IS_HUMAN', 1),
('ROSE_CHOICE_HAS_FUTURE_CIVIC', 'REQUIREMENT_PLAYER_HAS_CIVIC', 0),
('ROSE_CHOICE_LACKS_FUTURE_CIVIC', 'REQUIREMENT_PLAYER_HAS_CIVIC', 1);

INSERT INTO RequirementArguments (RequirementId, Name, Value) VALUES
('ROSE_CHOICE_HAS_FUTURE_CIVIC', 'CivicType', 'CIVIC_FUTURE_CIVIC'),
('ROSE_CHOICE_LACKS_FUTURE_CIVIC', 'CivicType', 'CIVIC_FUTURE_CIVIC');

INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'REQUIREMENTSET_TEST_ALL' FROM RoseChoiceBiases;

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_REQ_AI' FROM RoseChoiceBiases
UNION ALL
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_REQ_GATE_' || BiasId
FROM RoseChoiceBiases WHERE GateType IN ('FOUNDER', 'NON_FOUNDER', 'LEADER_TRAIT')
UNION ALL
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_HAS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE YieldType IS NOT NULL
UNION ALL
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_LACKS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE YieldType IS NOT NULL;

-- The same contradiction as a subject set for the envoy signals, whose
-- impossible gate sits on the subject (PLAYER_HAS_CIVIC is unregistered in the
-- scorer, so it still scores them); AGENTS.md "Government signals"
INSERT INTO RequirementSets (RequirementSetId, RequirementSetType) VALUES
('ROSE_CHOICE_NEVER_ACTIVE', 'REQUIREMENTSET_TEST_ALL');
INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId) VALUES
('ROSE_CHOICE_NEVER_ACTIVE', 'ROSE_CHOICE_HAS_FUTURE_CIVIC'),
('ROSE_CHOICE_NEVER_ACTIVE', 'ROSE_CHOICE_LACKS_FUTURE_CIVIC');

-- The second requirement of the city district gates (above);
-- AGENTS.md "Card value shown by Extended Policy Cards"
INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'ROSE_CHOICE_HAS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE GateType IN ('ADJACENCY', 'HOLY_SITE', 'CAPITAL_MARKER', 'PALACE', 'CAPITAL');

-- One modifier per signal with its arguments, attached to its policy,
-- government or belief; AGENTS.md "Inactive choice registry"
INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT BiasId,
       CASE WHEN YieldType IS NOT NULL THEN 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE'
            ELSE 'MODIFIER_PLAYER_ADJUST_DUPLICATE_FIRST_INFLUENCE_TOKEN' END,
       'ROSE_CHOICE_OWNER_' || BiasId,
       CASE WHEN GateType IN ('ADJACENCY', 'HOLY_SITE', 'CAPITAL_MARKER', 'PALACE', 'CAPITAL') THEN 'ROSE_CHOICE_CITY_GATE_' || BiasId
            ELSE 'ROSE_CHOICE_NEVER_ACTIVE' END
FROM RoseChoiceBiases;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT BiasId, 'Amount', Amount FROM RoseChoiceBiases
UNION ALL
SELECT BiasId, 'YieldType', YieldType FROM RoseChoiceBiases WHERE YieldType IS NOT NULL;

INSERT INTO PolicyModifiers (PolicyType, ModifierId)
SELECT SourceType, BiasId FROM RoseChoiceBiases WHERE SourceKind = 'POLICY';
INSERT INTO GovernmentModifiers (GovernmentType, ModifierId)
SELECT SourceType, BiasId FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNMENT';
INSERT INTO BeliefModifiers (BeliefType, ModifierId)
SELECT SourceType, BiasId FROM RoseChoiceBiases WHERE SourceKind = 'BELIEF';

-- Government Plaza and its tier 1 and 2 buildings: the same flat Food and
-- Production on every building of a tier, so the district and the buildings
-- come earlier and the leader and agenda favor lists, which double or halve a
-- building's value after it is scored, decide within the tier. The Queen's
-- Bibliotheque takes a tier 2 slot. Never active (the owner sets below); the
-- scorer sees an empty subject set; AGENTS.md "Government Plaza signals"
WITH Signals (Suffix, SourceKind, SourceType, Amount, YieldType) AS (VALUES
('_FOOD',       'DISTRICT', 'DISTRICT_GOVERNMENT',         2, 'YIELD_FOOD'),
('_PRODUCTION', 'DISTRICT', 'DISTRICT_GOVERNMENT',         2, 'YIELD_PRODUCTION'),
('_FOOD',       'BUILDING', 'BUILDING_GOV_TALL',           5, 'YIELD_FOOD'),
('_PRODUCTION', 'BUILDING', 'BUILDING_GOV_TALL',           5, 'YIELD_PRODUCTION'),
('_FOOD',       'BUILDING', 'BUILDING_GOV_WIDE',           5, 'YIELD_FOOD'),
('_PRODUCTION', 'BUILDING', 'BUILDING_GOV_WIDE',           5, 'YIELD_PRODUCTION'),
('_FOOD',       'BUILDING', 'BUILDING_GOV_CONQUEST',       5, 'YIELD_FOOD'),
('_PRODUCTION', 'BUILDING', 'BUILDING_GOV_CONQUEST',       5, 'YIELD_PRODUCTION'),
('_FOOD',       'BUILDING', 'BUILDING_GOV_CITYSTATES',     5, 'YIELD_FOOD'),
('_PRODUCTION', 'BUILDING', 'BUILDING_GOV_CITYSTATES',     5, 'YIELD_PRODUCTION'),
('_FOOD',       'BUILDING', 'BUILDING_GOV_SPIES',          5, 'YIELD_FOOD'),
('_PRODUCTION', 'BUILDING', 'BUILDING_GOV_SPIES',          5, 'YIELD_PRODUCTION'),
('_FOOD',       'BUILDING', 'BUILDING_GOV_FAITH',          5, 'YIELD_FOOD'),
('_PRODUCTION', 'BUILDING', 'BUILDING_GOV_FAITH',          5, 'YIELD_PRODUCTION'),
('_FOOD',       'BUILDING', 'BUILDING_QUEENS_BIBLIOTHEQUE', 5, 'YIELD_FOOD'),
('_PRODUCTION', 'BUILDING', 'BUILDING_QUEENS_BIBLIOTHEQUE', 5, 'YIELD_PRODUCTION')
)
INSERT INTO RoseChoiceBiases (BiasId, SourceKind, SourceType, Amount, GateType, YieldType)
SELECT 'ROSE_CHOICE_' || s.SourceType || s.Suffix, s.SourceKind, s.SourceType, s.Amount, 'ALWAYS', s.YieldType
FROM Signals s
WHERE (s.SourceKind = 'BUILDING' AND EXISTS (SELECT 1 FROM Buildings b WHERE b.BuildingType = s.SourceType))
   OR (s.SourceKind = 'DISTRICT' AND EXISTS (SELECT 1 FROM Districts d WHERE d.DistrictType = s.SourceType));

-- Owner sets: having and lacking Future Civic (TEST_ALL: nothing passes);
-- AGENTS.md "Government Plaza signals"
INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'REQUIREMENTSET_TEST_ALL'
FROM RoseChoiceBiases WHERE SourceKind IN ('BUILDING', 'DISTRICT');

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_HAS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE SourceKind IN ('BUILDING', 'DISTRICT')
UNION ALL
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_LACKS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE SourceKind IN ('BUILDING', 'DISTRICT');

-- One modifier per signal: a flat yield in the city, the only form the
-- district chooser values (it scores with a city, never a district);
-- AGENTS.md "Government Plaza signals"
INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT BiasId, 'MODIFIER_SINGLE_CITY_ADJUST_YIELD_CHANGE',
       'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_NEVER_ACTIVE'
FROM RoseChoiceBiases WHERE SourceKind IN ('BUILDING', 'DISTRICT');

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT BiasId, 'Amount', Amount FROM RoseChoiceBiases WHERE SourceKind IN ('BUILDING', 'DISTRICT')
UNION ALL
SELECT BiasId, 'YieldType', YieldType FROM RoseChoiceBiases WHERE SourceKind IN ('BUILDING', 'DISTRICT');

INSERT INTO BuildingModifiers (BuildingType, ModifierId)
SELECT SourceType, BiasId FROM RoseChoiceBiases WHERE SourceKind = 'BUILDING';
INSERT INTO DistrictModifiers (DistrictType, ModifierId)
SELECT SourceType, BiasId FROM RoseChoiceBiases WHERE SourceKind = 'DISTRICT';

-- Opener districts in the first three eras: the Holy Site, the Harbor, the
-- Commercial Hub and each of their unique replacements +2 Food and +2
-- Production, scored only in a city that holds the opener's marker, which
-- scripts/Rose_AI_Choices.lua places in every city of an AI with that opener
-- (religious: Holy Site; naval: Harbor; the rest: Commercial Hub)
-- until the game era passes the Medieval or the AI has placed three of the
-- opener's districts. The opener's tech (Astrology, Celestial Navigation,
-- Currency) carries the same yields for each of the player's cities that
-- holds both the opener marker and the tech marker, which the script places
-- in at most three cities while the tech is unresearched. The markers are
-- hidden buildings with no effect, blocked like the pantheon markers by their
-- unassigned trait; AGENTS.md "Opener district signals"
CREATE TABLE RoseOpenerMarkers (
    BuildingType TEXT NOT NULL PRIMARY KEY,
    DistrictType TEXT NOT NULL,
    TechType TEXT,
    Name TEXT NOT NULL
);
INSERT INTO RoseOpenerMarkers (BuildingType, DistrictType, TechType, Name)
SELECT m.* FROM (
    SELECT 'BUILDING_ROSE_OPENER_MARKER_HOLY_SITE' AS BuildingType, 'DISTRICT_HOLY_SITE' AS DistrictType,
           'TECH_ASTROLOGY' AS TechType, 'Rose Opener Marker (Holy Site)' AS Name
    UNION ALL SELECT 'BUILDING_ROSE_OPENER_MARKER_HARBOR', 'DISTRICT_HARBOR',
           'TECH_CELESTIAL_NAVIGATION', 'Rose Opener Marker (Harbor)'
    UNION ALL SELECT 'BUILDING_ROSE_OPENER_MARKER_COMMERCIAL_HUB', 'DISTRICT_COMMERCIAL_HUB',
           'TECH_CURRENCY', 'Rose Opener Marker (Commercial Hub)'
) m
JOIN Districts d ON d.DistrictType = m.DistrictType;

INSERT INTO Types (Type, Kind)
SELECT BuildingType, 'KIND_BUILDING' FROM RoseOpenerMarkers
UNION ALL
SELECT 'BUILDING_ROSE_OPENER_TECH_MARKER', 'KIND_BUILDING' WHERE EXISTS (SELECT 1 FROM RoseOpenerMarkers);
INSERT INTO Buildings
    (BuildingType, Name, Cost, PrereqDistrict, InternalOnly, TraitType,
     Maintenance, Housing, Entertainment, CitizenSlots, Capital,
     DefenseModifier, OuterDefenseHitPoints, OuterDefenseStrength, RegionalRange)
SELECT BuildingType, Name, 1, 'DISTRICT_CITY_CENTER', 1, 'TRAIT_ROSE_CHOICE_MARKER',
       0, 0, 0, 0, 0, 0, 0, 0, 0
FROM (SELECT BuildingType, Name FROM RoseOpenerMarkers
      UNION ALL
      SELECT 'BUILDING_ROSE_OPENER_TECH_MARKER', 'Rose Opener Marker (Tech)' WHERE EXISTS (SELECT 1 FROM RoseOpenerMarkers));

-- The signals: each marker's district with its unique replacements, and its
-- tech, Food and Production; AGENTS.md "Opener district signals"
CREATE TABLE RoseOpenerSignals (
    ModifierId TEXT NOT NULL PRIMARY KEY,
    SourceKind TEXT NOT NULL,
    SourceType TEXT NOT NULL,
    BuildingType TEXT NOT NULL,
    YieldType TEXT NOT NULL
);
WITH Targets (SourceKind, SourceType, BaseType) AS (
    SELECT 'DISTRICT', DistrictType, DistrictType FROM RoseOpenerMarkers
    UNION
    SELECT 'DISTRICT', CivUniqueDistrictType, ReplacesDistrictType FROM DistrictReplaces
),
Yields (Suffix, YieldType) AS (VALUES ('_FOOD', 'YIELD_FOOD'), ('_PRODUCTION', 'YIELD_PRODUCTION'))
INSERT INTO RoseOpenerSignals (ModifierId, SourceKind, SourceType, BuildingType, YieldType)
SELECT 'ROSE_OPENER_' || t.SourceType || y.Suffix, t.SourceKind, t.SourceType, m.BuildingType, y.YieldType
FROM RoseOpenerMarkers m
JOIN Targets t ON t.BaseType = m.DistrictType
CROSS JOIN Yields y
WHERE EXISTS (SELECT 1 FROM Districts WHERE DistrictType = t.SourceType)
UNION ALL
SELECT 'ROSE_OPENER_' || m.TechType || y.Suffix, 'TECH', m.TechType, m.BuildingType, y.YieldType
FROM RoseOpenerMarkers m
JOIN Technologies tt ON tt.TechnologyType = m.TechType
CROSS JOIN Yields y;

-- The gate of each marker: the marker AND has Future Civic (TEST_ALL); the
-- tech gate adds the tech marker. The scorer drops the unregistered civic
-- test and reads the markers alone; AGENTS.md "Opener district signals"
INSERT INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_OPENER_REQ_HAS_' || BuildingType, 'REQUIREMENT_CITY_HAS_BUILDING'
FROM (SELECT BuildingType FROM RoseOpenerMarkers
      UNION ALL
      SELECT 'BUILDING_ROSE_OPENER_TECH_MARKER' WHERE EXISTS (SELECT 1 FROM RoseOpenerMarkers));

INSERT INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_OPENER_REQ_HAS_' || BuildingType, 'BuildingType', BuildingType
FROM (SELECT BuildingType FROM RoseOpenerMarkers
      UNION ALL
      SELECT 'BUILDING_ROSE_OPENER_TECH_MARKER' WHERE EXISTS (SELECT 1 FROM RoseOpenerMarkers));

INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_OPENER_GATE_' || BuildingType, 'REQUIREMENTSET_TEST_ALL'
FROM RoseOpenerMarkers
UNION ALL
SELECT 'ROSE_OPENER_TECH_GATE_' || BuildingType, 'REQUIREMENTSET_TEST_ALL'
FROM RoseOpenerMarkers;

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_OPENER_GATE_' || BuildingType, 'ROSE_OPENER_REQ_HAS_' || BuildingType
FROM RoseOpenerMarkers
UNION ALL
SELECT 'ROSE_OPENER_GATE_' || BuildingType, 'ROSE_CHOICE_HAS_FUTURE_CIVIC'
FROM RoseOpenerMarkers
UNION ALL
SELECT 'ROSE_OPENER_TECH_GATE_' || BuildingType, 'ROSE_OPENER_REQ_HAS_' || BuildingType
FROM RoseOpenerMarkers
UNION ALL
SELECT 'ROSE_OPENER_TECH_GATE_' || BuildingType, 'ROSE_OPENER_REQ_HAS_BUILDING_ROSE_OPENER_TECH_MARKER'
FROM RoseOpenerMarkers
UNION ALL
SELECT 'ROSE_OPENER_TECH_GATE_' || BuildingType, 'ROSE_CHOICE_HAS_FUTURE_CIVIC'
FROM RoseOpenerMarkers;

-- One flat city yield per signal (the only form the district chooser
-- values, as for the Plaza signals); a tech signal is scored with the player
-- alone, so it uses the player-cities form, whose collection makes each city
-- the subject. All with the owner set that never passes; AGENTS.md "Opener
-- district signals"
INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT ModifierId,
       CASE WHEN SourceKind = 'TECH' THEN 'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE'
            ELSE 'MODIFIER_SINGLE_CITY_ADJUST_YIELD_CHANGE' END,
       'ROSE_CHOICE_NEVER_ACTIVE',
       CASE WHEN SourceKind = 'TECH' THEN 'ROSE_OPENER_TECH_GATE_' ELSE 'ROSE_OPENER_GATE_' END || BuildingType
FROM RoseOpenerSignals;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT ModifierId, 'Amount', 2 FROM RoseOpenerSignals
UNION ALL
SELECT ModifierId, 'YieldType', YieldType FROM RoseOpenerSignals;

INSERT INTO DistrictModifiers (DistrictType, ModifierId)
SELECT SourceType, ModifierId FROM RoseOpenerSignals WHERE SourceKind = 'DISTRICT';
INSERT INTO TechnologyModifiers (TechnologyType, ModifierId)
SELECT SourceType, ModifierId FROM RoseOpenerSignals WHERE SourceKind = 'TECH';

-- The Market, the Lighthouse and each of their unique replacements +2 Food
-- and +2 Production for every AI in every era: the owner set that never
-- passes, and as the subject the same set, which the building scorer reads as
-- empty (the Government Plaza buildings' layout); AGENTS.md "Market and
-- Lighthouse signals"
CREATE TABLE RoseAlwaysBuildingSignals (
    ModifierId TEXT NOT NULL PRIMARY KEY,
    BuildingType TEXT NOT NULL,
    YieldType TEXT NOT NULL
);
WITH Targets (BuildingType) AS (
    SELECT 'BUILDING_MARKET' UNION SELECT 'BUILDING_LIGHTHOUSE'
    UNION
    SELECT CivUniqueBuildingType FROM BuildingReplaces
    WHERE ReplacesBuildingType IN ('BUILDING_MARKET', 'BUILDING_LIGHTHOUSE')
),
Yields (Suffix, YieldType) AS (VALUES ('_FOOD', 'YIELD_FOOD'), ('_PRODUCTION', 'YIELD_PRODUCTION'))
INSERT INTO RoseAlwaysBuildingSignals (ModifierId, BuildingType, YieldType)
SELECT 'ROSE_ALWAYS_' || t.BuildingType || y.Suffix, t.BuildingType, y.YieldType
FROM Targets t
JOIN Buildings b ON b.BuildingType = t.BuildingType
CROSS JOIN Yields y;

INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT ModifierId, 'MODIFIER_SINGLE_CITY_ADJUST_YIELD_CHANGE', 'ROSE_CHOICE_NEVER_ACTIVE', 'ROSE_CHOICE_NEVER_ACTIVE'
FROM RoseAlwaysBuildingSignals;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT ModifierId, 'Amount', 2 FROM RoseAlwaysBuildingSignals
UNION ALL
SELECT ModifierId, 'YieldType', YieldType FROM RoseAlwaysBuildingSignals;

INSERT INTO BuildingModifiers (BuildingType, ModifierId)
SELECT BuildingType, ModifierId FROM RoseAlwaysBuildingSignals;
