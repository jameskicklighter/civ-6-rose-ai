-- ============================================================================
-- Rose AI: lists attached to the war and austerity strategies, and
-- the base Rapid Expansion lists
-- (defined in Rose_Strategies.sql). Values are percent changes of the defaults.
-- AGENTS.md "## Current Features", "### strategies/ (Rose_Strategies.sql, Rose_Strategy_Lists.sql)".
-- ============================================================================

-- At War: more Production and Gold for replacement units; AGENTS.md "STRATEGY_ROSE_AT_WAR"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAtWarYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAtWarYields',                    'Yields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AT_WAR',            'RoseAtWarYields');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseAtWarYields',       'YIELD_PRODUCTION',                    1,  10),
('RoseAtWarYields',       'YIELD_GOLD',                          1,  10);

-- At War: army demand up, wonders down, enemy cities valued higher (a
-- higher CITY_BASE also weakens the frontier-first defense terms); districts
-- and improvements keep their peacetime weight;
-- AGENTS.md "STRATEGY_ROSE_AT_WAR", "Army size: militaristic leaders and wars"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAtWarPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAtWarPseudoYields',              'PseudoYields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AT_WAR',            'RoseAtWarPseudoYields');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseAtWarPseudoYields', 'PSEUDOYIELD_UNIT_COMBAT',             1,  50),
('RoseAtWarPseudoYields', 'PSEUDOYIELD_UNIT_NAVAL_COMBAT',       1,  15),
('RoseAtWarPseudoYields', 'PSEUDOYIELD_STANDING_ARMY_NUMBER',    1,  30),
('RoseAtWarPseudoYields', 'PSEUDOYIELD_STANDING_ARMY_VALUE',     1,  25),
('RoseAtWarPseudoYields', 'PSEUDOYIELD_WONDER',                  1, -15),
('RoseAtWarPseudoYields', 'PSEUDOYIELD_CITY_DEFENDING_UNITS',    1, -40),
('RoseAtWarPseudoYields', 'PSEUDOYIELD_CITY_BASE',               1,  75);

-- Military Recovery: no planned slot (the wartime slot stays), two more
-- City Defense slots; AGENTS.md "STRATEGY_ROSE_MILITARY_RECOVERY"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseMilitaryRecoveryOperations');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseMilitaryRecoveryOperations',     'AiOperationTypes');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_MILITARY_RECOVERY', 'RoseMilitaryRecoveryOperations');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseMilitaryRecoveryOperations',   'CITY_ASSAULT',                         1,  -1),
('RoseMilitaryRecoveryOperations',   'OP_DEFENSE',                           1,   2);

-- Military Recovery: stronger Production and Gold; AGENTS.md "STRATEGY_ROSE_MILITARY_RECOVERY"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseMilitaryRecoveryYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseMilitaryRecoveryYields',         'Yields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_MILITARY_RECOVERY', 'RoseMilitaryRecoveryYields');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseMilitaryRecoveryYields',       'YIELD_PRODUCTION',                     1,  25),
('RoseMilitaryRecoveryYields',       'YIELD_GOLD',                           1,  25);

-- Military Recovery: rebuild the army, suppress optional infrastructure (the
-- district and improvement cuts offset most of the Medieval-onward +100);
-- AGENTS.md "STRATEGY_ROSE_MILITARY_RECOVERY"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseMilitaryRecoveryPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseMilitaryRecoveryPseudoYields',   'PseudoYields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_MILITARY_RECOVERY', 'RoseMilitaryRecoveryPseudoYields');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseMilitaryRecoveryPseudoYields', 'PSEUDOYIELD_UNIT_COMBAT',              1,  50),
('RoseMilitaryRecoveryPseudoYields', 'PSEUDOYIELD_UNIT_NAVAL_COMBAT',        1,  40),
('RoseMilitaryRecoveryPseudoYields', 'PSEUDOYIELD_STANDING_ARMY_NUMBER',     1,  10),
('RoseMilitaryRecoveryPseudoYields', 'PSEUDOYIELD_STANDING_ARMY_VALUE',      1,  20),
('RoseMilitaryRecoveryPseudoYields', 'PSEUDOYIELD_DISTRICT',                 1, -75),
('RoseMilitaryRecoveryPseudoYields', 'PSEUDOYIELD_IMPROVEMENT',              1, -75),
('RoseMilitaryRecoveryPseudoYields', 'PSEUDOYIELD_WONDER',                   1, -75);

-- The lists below keep the order they always loaded in: the engine reads the
-- lists of one system (Diplomatic actions, operation slots) in database order.

-- War Advantage: a clearly stronger AI pressing an attack does not propose or
-- make peace until it has taken a major's city in the current wars (the peace
-- block strategy); AGENTS.md "STRATEGY_ROSE_WAR_ADVANTAGE"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseWarAdvantageDiplomacy');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseWarAdvantageDiplomacy',          'DiplomaticActions');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_WAR_ADVANTAGE_NO_PEACE', 'RoseWarAdvantageDiplomacy');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseWarAdvantageDiplomacy', 'DIPLOACTION_PROPOSE_PEACE_DEAL', 0, 0),
('RoseWarAdvantageDiplomacy', 'DIPLOACTION_MAKE_PEACE',         0, 0);

-- Military Recovery: a clearly weaker AI seeks peace (a favored action beats
-- every other), except leaders whose agenda never makes peace (the Recovery
-- peace strategy); AGENTS.md "STRATEGY_ROSE_MILITARY_RECOVERY"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseMilitaryRecoveryDiplomacy');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseMilitaryRecoveryDiplomacy',      'DiplomaticActions');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_MILITARY_RECOVERY_PEACE', 'RoseMilitaryRecoveryDiplomacy');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseMilitaryRecoveryDiplomacy', 'DIPLOACTION_PROPOSE_PEACE_DEAL', 1, 0),
('RoseMilitaryRecoveryDiplomacy', 'DIPLOACTION_MAKE_PEACE',         1, 0);

-- At War: no new city-state wars (diplomacy skips a disfavored action);
-- AGENTS.md "STRATEGY_ROSE_AT_WAR"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAtWarDiplomacy');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAtWarDiplomacy',                 'DiplomaticActions');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AT_WAR',            'RoseAtWarDiplomacy');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseAtWarDiplomacy', 'DIPLOACTION_DECLARE_WAR_MINOR_CIV',      0,   0);

-- At War: no planned (CITY_ASSAULT) slot during a major war, leaving the one
-- wartime slot; a limit below zero blocks like zero, and running operations
-- are not cut (the limit is checked at start); AGENTS.md "City-assault concentration"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAtWarOperations');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAtWarOperations',                'AiOperationTypes');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AT_WAR',            'RoseAtWarOperations');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseAtWarOperations', 'CITY_ASSAULT',                          1,  -1);

-- War Advantage: a second wartime assault slot; AGENTS.md "STRATEGY_ROSE_WAR_ADVANTAGE"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseWarAdvantageOperations');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseWarAdvantageOperations',         'AiOperationTypes');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_WAR_ADVANTAGE',     'RoseWarAdvantageOperations');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseWarAdvantageOperations', 'ROSE_WARTIME_ASSAULT',          1, 1);

-- Austerity: Gold weight up; AGENTS.md "STRATEGY_ROSE_AUSTERITY / _AT_WAR"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAusterityYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAusterityYields',            'Yields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AUSTERITY',        'RoseAusterityYields');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseAusterityYields',            'YIELD_GOLD',                       1,  30);

-- Austerity: Traders up, wonders down; AGENTS.md "STRATEGY_ROSE_AUSTERITY / _AT_WAR"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAusterityPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAusterityPseudoYields',      'PseudoYields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AUSTERITY',        'RoseAusterityPseudoYields');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored, Value) VALUES
('RoseAusterityPseudoYields',      'PSEUDOYIELD_UNIT_TRADE',           1,  50),
('RoseAusterityPseudoYields',      'PSEUDOYIELD_WONDER',               1, -25);

-- Austerity: Commercial Hub and Harbor favored; AGENTS.md "STRATEGY_ROSE_AUSTERITY / _AT_WAR"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAusterityDistricts');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAusterityDistricts',         'Districts');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AUSTERITY',        'RoseAusterityDistricts');
INSERT OR REPLACE INTO AiFavoredItems
    (ListType, Item, Favored) VALUES
('RoseAusterityDistricts',         'DISTRICT_COMMERCIAL_HUB',          1),
('RoseAusterityDistricts',         'DISTRICT_HARBOR',                  1);

-- Austerity At War: no list (it no longer trims At War's unit demand: a broke
-- AI at war still needs its army); the strategy is kept; inert while no list
-- is attached; AGENTS.md "STRATEGY_ROSE_AUSTERITY / _AT_WAR"

-- Rapid Expansion (base): its Settler weight only (the base +25, on top of the
-- era windows' +25); no cut to combat units and no pull toward distant sites
-- (the site thresholds stay); AGENTS.md "Rapid Expansion revamp"
DELETE FROM AiFavoredItems
WHERE ListType = 'ExpansionUnitPreferences'
  AND Item IN ('PSEUDOYIELD_UNIT_COMBAT', 'PSEUDOYIELD_UNIT_NAVAL_COMBAT');
DELETE FROM Strategy_Priorities
WHERE StrategyType = 'STRATEGY_RAPID_EXPANSION' AND ListType = 'ExpansionSettlementPreferences';
