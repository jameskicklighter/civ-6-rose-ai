-- ============================================================================
-- Rose AI: strategy definitions (Types, Strategies, StrategyConditions).
-- Their lists live in Rose_Strategy_Lists.sql (war and austerity strategies)
-- and with their subject under Economy/ (the era-onward strategies).
-- AGENTS.md "## Current Features", "### strategies/ (Rose_Strategies.sql, Rose_Strategy_Lists.sql)".
-- ============================================================================

-- Information era strategy, which the base game omits; kept; inert while no
-- list is attached to it; AGENTS.md "STRATEGY_INFORMATION_CHANGES"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('STRATEGY_INFORMATION_CHANGES', 'KIND_VICTORY_STRATEGY');

INSERT OR IGNORE INTO Strategies (StrategyType, NumConditionsNeeded) VALUES
('STRATEGY_INFORMATION_CHANGES', 1);

INSERT OR IGNORE INTO StrategyConditions (StrategyType, ConditionFunction, Disqualifier) VALUES
('STRATEGY_INFORMATION_CHANGES', 'Is Not Major', 1);

INSERT OR IGNORE INTO StrategyConditions (StrategyType, ConditionFunction) VALUES
('STRATEGY_INFORMATION_CHANGES', 'Is Information');

-- Cumulative "this era or later" strategies: an era condition never turns
-- false once reached, so once adopted they never end and their lists add up;
-- AGENTS.md 'Cumulative "era or later" strategies'
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('STRATEGY_ROSE_MEDIEVAL_ONWARD',    'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_RENAISSANCE_ONWARD', 'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_INDUSTRIAL_ONWARD',  'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_MODERN_ONWARD',      'KIND_VICTORY_STRATEGY');

INSERT OR IGNORE INTO Strategies (StrategyType, NumConditionsNeeded) VALUES
('STRATEGY_ROSE_MEDIEVAL_ONWARD',    1),
('STRATEGY_ROSE_RENAISSANCE_ONWARD', 1),
('STRATEGY_ROSE_INDUSTRIAL_ONWARD',  1),
('STRATEGY_ROSE_MODERN_ONWARD',      1);

INSERT OR IGNORE INTO StrategyConditions (StrategyType, ConditionFunction, Disqualifier) VALUES
('STRATEGY_ROSE_MEDIEVAL_ONWARD',    'Is Not Major', 1),
('STRATEGY_ROSE_RENAISSANCE_ONWARD', 'Is Not Major', 1),
('STRATEGY_ROSE_INDUSTRIAL_ONWARD',  'Is Not Major', 1),
('STRATEGY_ROSE_MODERN_ONWARD',      'Is Not Major', 1);

INSERT OR IGNORE INTO StrategyConditions (StrategyType, ConditionFunction, ThresholdValue) VALUES
('STRATEGY_ROSE_MEDIEVAL_ONWARD',    'Is Medieval',    1),
('STRATEGY_ROSE_RENAISSANCE_ONWARD', 'Is Renaissance', 1),
('STRATEGY_ROSE_INDUSTRIAL_ONWARD',  'Is Industrial',  1),
('STRATEGY_ROSE_MODERN_ONWARD',      'Is Modern',      1);

-- War strategies (major wars only): At War, Military Recovery (below 70% of
-- the combined enemy strength), War Advantage (125% or more while an attack
-- of ours runs), its peace block (War Advantage until we take a major's
-- city in the current wars) and Recovery's peace favor (Military Recovery
-- except leaders whose agenda never makes peace); AGENTS.md
-- "STRATEGY_ROSE_AT_WAR", "STRATEGY_ROSE_MILITARY_RECOVERY", "STRATEGY_ROSE_WAR_ADVANTAGE"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('STRATEGY_ROSE_AT_WAR',            'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_MILITARY_RECOVERY', 'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_WAR_ADVANTAGE',      'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_WAR_ADVANTAGE_NO_PEACE', 'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_MILITARY_RECOVERY_PEACE', 'KIND_VICTORY_STRATEGY');

-- No positive condition and one Forbidden Lua check each: the engine keeps an
-- adopted strategy 20 turns unless a Forbidden condition turns true, so this
-- ends it the turn after its state ends; AGENTS.md "Engine strategy hold"
INSERT OR IGNORE INTO Strategies (StrategyType, NumConditionsNeeded) VALUES
('STRATEGY_ROSE_AT_WAR',            0),
('STRATEGY_ROSE_MILITARY_RECOVERY', 0),
('STRATEGY_ROSE_WAR_ADVANTAGE',     0),
('STRATEGY_ROSE_WAR_ADVANTAGE_NO_PEACE', 0),
('STRATEGY_ROSE_MILITARY_RECOVERY_PEACE', 0);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, Disqualifier) VALUES
('STRATEGY_ROSE_AT_WAR',            'Is Not Major', 1),
('STRATEGY_ROSE_MILITARY_RECOVERY', 'Is Not Major', 1),
('STRATEGY_ROSE_WAR_ADVANTAGE',     'Is Not Major', 1),
('STRATEGY_ROSE_WAR_ADVANTAGE_NO_PEACE', 'Is Not Major', 1),
('STRATEGY_ROSE_MILITARY_RECOVERY_PEACE', 'Is Not Major', 1);

-- ThresholdValue is documentation only: the entry/release percentages are Lua
-- constants in the gameplay scripts (70/85 and 125/110). Change them there.
INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, StringValue, ThresholdValue, Forbidden) VALUES
('STRATEGY_ROSE_AT_WAR',            'Call Lua Function', 'RoseForbidStrategyAtWar',            0,   1),
('STRATEGY_ROSE_MILITARY_RECOVERY', 'Call Lua Function', 'RoseForbidStrategyMilitaryRecovery', 70,  1),
('STRATEGY_ROSE_WAR_ADVANTAGE',     'Call Lua Function', 'RoseForbidStrategyWarAdvantage',     125, 1),
('STRATEGY_ROSE_WAR_ADVANTAGE_NO_PEACE', 'Call Lua Function', 'RoseForbidStrategyWarAdvantageNoPeace', 125, 1),
('STRATEGY_ROSE_MILITARY_RECOVERY_PEACE', 'Call Lua Function', 'RoseForbidStrategyMilitaryRecoveryPeace', 70, 1);

-- Austerity (a broke AI) and Austerity At War (also at war with a major), latched
-- by the gameplay scripts; same Forbidden layout, ThresholdValue documentation only;
-- AGENTS.md "STRATEGY_ROSE_AUSTERITY / _AT_WAR"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('STRATEGY_ROSE_AUSTERITY',        'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_AUSTERITY_AT_WAR', 'KIND_VICTORY_STRATEGY');

INSERT OR IGNORE INTO Strategies (StrategyType, NumConditionsNeeded) VALUES
('STRATEGY_ROSE_AUSTERITY',        0),
('STRATEGY_ROSE_AUSTERITY_AT_WAR', 0);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, Disqualifier) VALUES
('STRATEGY_ROSE_AUSTERITY',        'Is Not Major', 1),
('STRATEGY_ROSE_AUSTERITY_AT_WAR', 'Is Not Major', 1);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, StringValue, ThresholdValue, Forbidden) VALUES
('STRATEGY_ROSE_AUSTERITY',        'Call Lua Function', 'RoseForbidStrategyAusterity',      30, 1),
('STRATEGY_ROSE_AUSTERITY_AT_WAR', 'Call Lua Function', 'RoseForbidStrategyAusterityAtWar', 30, 1);

-- "This era only" windows (and one Medieval-to-Industrial range, kept; inert
-- while no list is attached to it): the base era strategies never end, so
-- per-era lists go here; same Forbidden layout, the Lua check reads the
-- player's era; AGENTS.md "Era window strategies"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('STRATEGY_ROSE_ANCIENT_ERA',     'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_CLASSICAL_ERA',   'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_MEDIEVAL_ERA',    'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_RENAISSANCE_ERA', 'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_MEDIEVAL_TO_INDUSTRIAL', 'KIND_VICTORY_STRATEGY');

INSERT OR IGNORE INTO Strategies (StrategyType, NumConditionsNeeded) VALUES
('STRATEGY_ROSE_ANCIENT_ERA',     0),
('STRATEGY_ROSE_CLASSICAL_ERA',   0),
('STRATEGY_ROSE_MEDIEVAL_ERA',    0),
('STRATEGY_ROSE_RENAISSANCE_ERA', 0),
('STRATEGY_ROSE_MEDIEVAL_TO_INDUSTRIAL', 0);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, Disqualifier) VALUES
('STRATEGY_ROSE_ANCIENT_ERA',     'Is Not Major', 1),
('STRATEGY_ROSE_CLASSICAL_ERA',   'Is Not Major', 1),
('STRATEGY_ROSE_MEDIEVAL_ERA',    'Is Not Major', 1),
('STRATEGY_ROSE_RENAISSANCE_ERA', 'Is Not Major', 1),
('STRATEGY_ROSE_MEDIEVAL_TO_INDUSTRIAL', 'Is Not Major', 1);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, StringValue, ThresholdValue, Forbidden) VALUES
('STRATEGY_ROSE_ANCIENT_ERA',     'Call Lua Function', 'RoseForbidStrategyAncientEra',     0, 1),
('STRATEGY_ROSE_CLASSICAL_ERA',   'Call Lua Function', 'RoseForbidStrategyClassicalEra',   0, 1),
('STRATEGY_ROSE_MEDIEVAL_ERA',    'Call Lua Function', 'RoseForbidStrategyMedievalEra',    0, 1),
('STRATEGY_ROSE_RENAISSANCE_ERA', 'Call Lua Function', 'RoseForbidStrategyRenaissanceEra', 0, 1),
('STRATEGY_ROSE_MEDIEVAL_TO_INDUSTRIAL', 'Call Lua Function', 'RoseForbidStrategyMedievalToIndustrial', 0, 1);

-- Leader windows: a trait and an era range together, which no list can express
-- (a strategy's lists reach every player, a trait's lists every era); same
-- layout; AGENTS.md "Leader era window strategies"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('STRATEGY_ROSE_RELIGIOUS_EARLY',        'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_RELIGIOUS_HOLY_SITE',    'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_SALADIN_HOLY_SITE',      'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_AVOID_HOLY_SITES_EARLY', 'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_SCIENCE_LEADER_LATE',    'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_CULTURE_LEADER_LATE',    'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_GOLDEN_CLASSICAL',       'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_GOLDEN_MEDIEVAL',        'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_GOLDEN_RENAISSANCE',     'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_RELIGIOUS_FOUNDED',       'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_FAITH_NEUTRAL_CLASSICAL',  'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_FAITH_NEUTRAL_MEDIEVAL',   'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_LOW_RELIGION_NEUTRAL',    'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_RELIGIOUS_FAITH_ANCIENT', 'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_NON_RELIGIOUS_PROPHET',  'KIND_VICTORY_STRATEGY');

INSERT OR IGNORE INTO Strategies (StrategyType, NumConditionsNeeded) VALUES
('STRATEGY_ROSE_GOLDEN_CLASSICAL',       0),
('STRATEGY_ROSE_GOLDEN_MEDIEVAL',        0),
('STRATEGY_ROSE_GOLDEN_RENAISSANCE',     0),
('STRATEGY_ROSE_RELIGIOUS_FOUNDED',       0),
('STRATEGY_ROSE_RELIGIOUS_EARLY',        0),
('STRATEGY_ROSE_RELIGIOUS_HOLY_SITE',    0),
('STRATEGY_ROSE_SALADIN_HOLY_SITE',      0),
('STRATEGY_ROSE_AVOID_HOLY_SITES_EARLY', 0),
('STRATEGY_ROSE_SCIENCE_LEADER_LATE',    0),
('STRATEGY_ROSE_CULTURE_LEADER_LATE',    0),
('STRATEGY_ROSE_FAITH_NEUTRAL_CLASSICAL',  0),
('STRATEGY_ROSE_FAITH_NEUTRAL_MEDIEVAL',   0),
('STRATEGY_ROSE_LOW_RELIGION_NEUTRAL',    0),
('STRATEGY_ROSE_RELIGIOUS_FAITH_ANCIENT', 0),
('STRATEGY_ROSE_NON_RELIGIOUS_PROPHET',  0);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, Disqualifier) VALUES
('STRATEGY_ROSE_RELIGIOUS_EARLY',        'Is Not Major', 1),
('STRATEGY_ROSE_RELIGIOUS_HOLY_SITE',    'Is Not Major', 1),
('STRATEGY_ROSE_SALADIN_HOLY_SITE',      'Is Not Major', 1),
('STRATEGY_ROSE_AVOID_HOLY_SITES_EARLY', 'Is Not Major', 1),
('STRATEGY_ROSE_SCIENCE_LEADER_LATE',    'Is Not Major', 1),
('STRATEGY_ROSE_CULTURE_LEADER_LATE',    'Is Not Major', 1),
('STRATEGY_ROSE_GOLDEN_CLASSICAL',       'Is Not Major', 1),
('STRATEGY_ROSE_GOLDEN_MEDIEVAL',        'Is Not Major', 1),
('STRATEGY_ROSE_GOLDEN_RENAISSANCE',     'Is Not Major', 1),
('STRATEGY_ROSE_RELIGIOUS_FOUNDED',       'Is Not Major', 1),
('STRATEGY_ROSE_FAITH_NEUTRAL_CLASSICAL',  'Is Not Major', 1),
('STRATEGY_ROSE_FAITH_NEUTRAL_MEDIEVAL',   'Is Not Major', 1),
('STRATEGY_ROSE_LOW_RELIGION_NEUTRAL',    'Is Not Major', 1),
('STRATEGY_ROSE_RELIGIOUS_FAITH_ANCIENT', 'Is Not Major', 1),
('STRATEGY_ROSE_NON_RELIGIOUS_PROPHET',  'Is Not Major', 1);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, StringValue, ThresholdValue, Forbidden) VALUES
('STRATEGY_ROSE_RELIGIOUS_EARLY',        'Call Lua Function', 'RoseForbidStrategyReligiousEarly',      0, 1),
('STRATEGY_ROSE_RELIGIOUS_HOLY_SITE',    'Call Lua Function', 'RoseForbidStrategyReligiousHolySite',   0, 1),
('STRATEGY_ROSE_SALADIN_HOLY_SITE',      'Call Lua Function', 'RoseForbidStrategySaladinHolySite',     0, 1),
('STRATEGY_ROSE_AVOID_HOLY_SITES_EARLY', 'Call Lua Function', 'RoseForbidStrategyAvoidHolySitesEarly', 0, 1),
('STRATEGY_ROSE_SCIENCE_LEADER_LATE',    'Call Lua Function', 'RoseForbidStrategyScienceLeaderLate',   0, 1),
('STRATEGY_ROSE_CULTURE_LEADER_LATE',    'Call Lua Function', 'RoseForbidStrategyCultureLeaderLate',   0, 1),
('STRATEGY_ROSE_GOLDEN_CLASSICAL',       'Call Lua Function', 'RoseForbidStrategyGoldenClassical',     0, 1),
('STRATEGY_ROSE_GOLDEN_MEDIEVAL',        'Call Lua Function', 'RoseForbidStrategyGoldenMedieval',      0, 1),
('STRATEGY_ROSE_GOLDEN_RENAISSANCE',     'Call Lua Function', 'RoseForbidStrategyGoldenRenaissance',   0, 1),
('STRATEGY_ROSE_RELIGIOUS_FOUNDED',       'Call Lua Function', 'RoseForbidStrategyReligiousFounded',    0, 1),
('STRATEGY_ROSE_FAITH_NEUTRAL_CLASSICAL',  'Call Lua Function', 'RoseForbidStrategyFaithNeutralClassical', 0, 1),
('STRATEGY_ROSE_FAITH_NEUTRAL_MEDIEVAL',   'Call Lua Function', 'RoseForbidStrategyFaithNeutralMedieval',  0, 1),
('STRATEGY_ROSE_LOW_RELIGION_NEUTRAL',    'Call Lua Function', 'RoseForbidStrategyLowReligionNeutral',    0, 1),
('STRATEGY_ROSE_RELIGIOUS_FAITH_ANCIENT', 'Call Lua Function', 'RoseForbidStrategyReligiousFaithAncient', 0, 1),
('STRATEGY_ROSE_NON_RELIGIOUS_PROPHET',  'Call Lua Function', 'RoseForbidStrategyNonReligiousProphet',   0, 1);

-- Golden Age flag: the player property ROSE_GOLDEN_AGE, held while the base
-- PLAYER_HAS_GOLDEN_AGE requirement is (Heroic Ages included), for the Golden
-- Age windows to read, since gameplay Lua has no age read; AGENTS.md "Dedication preferences"
INSERT OR IGNORE INTO Modifiers (ModifierId, ModifierType, SubjectRequirementSetId)
SELECT 'ROSE_GOLDEN_AGE_FLAG', 'MODIFIER_PLAYER_ADJUST_PROPERTY', 'PLAYER_HAS_GOLDEN_AGE'
WHERE EXISTS (SELECT 1 FROM RequirementSets WHERE RequirementSetId = 'PLAYER_HAS_GOLDEN_AGE');

INSERT OR IGNORE INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_GOLDEN_AGE_FLAG', 'Key', 'ROSE_GOLDEN_AGE'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'ROSE_GOLDEN_AGE_FLAG')
UNION ALL
SELECT 'ROSE_GOLDEN_AGE_FLAG', 'Amount', 1
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'ROSE_GOLDEN_AGE_FLAG');

INSERT OR IGNORE INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_LEADER_MAJOR_CIV', 'ROSE_GOLDEN_AGE_FLAG'
WHERE EXISTS (SELECT 1 FROM Modifiers WHERE ModifierId = 'ROSE_GOLDEN_AGE_FLAG');

-- Victory strategies, one at a time: the gameplay scripts pick at most one per
-- player (Rose_AI_Victory.lua). No positive condition, no Exclusive row (one
-- would stop the pick) and one Forbidden Lua check each, so a victory strategy
-- runs exactly while it is the pick; the base disqualifiers stay; AGENTS.md
-- "One victory strategy at a time"
UPDATE Strategies SET NumConditionsNeeded = 0
WHERE StrategyType IN ('VICTORY_STRATEGY_SCIENCE_VICTORY', 'VICTORY_STRATEGY_CULTURAL_VICTORY',
    'VICTORY_STRATEGY_RELIGIOUS_VICTORY', 'VICTORY_STRATEGY_MILITARY_VICTORY',
    'VICTORY_STRATEGY_DIPLOMATIC_VICTORY');

DELETE FROM StrategyConditions
WHERE StrategyType IN ('VICTORY_STRATEGY_SCIENCE_VICTORY', 'VICTORY_STRATEGY_CULTURAL_VICTORY',
    'VICTORY_STRATEGY_RELIGIOUS_VICTORY', 'VICTORY_STRATEGY_MILITARY_VICTORY',
    'VICTORY_STRATEGY_DIPLOMATIC_VICTORY')
  AND Disqualifier = 0;

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, StringValue, ThresholdValue, Forbidden)
SELECT s.StrategyType, 'Call Lua Function', v.Callback, 0, 1
FROM (SELECT 'VICTORY_STRATEGY_SCIENCE_VICTORY' AS StrategyType, 'RoseForbidStrategyScienceVictory' AS Callback
      UNION ALL SELECT 'VICTORY_STRATEGY_CULTURAL_VICTORY',   'RoseForbidStrategyCultureVictory'
      UNION ALL SELECT 'VICTORY_STRATEGY_RELIGIOUS_VICTORY',  'RoseForbidStrategyReligiousVictory'
      UNION ALL SELECT 'VICTORY_STRATEGY_MILITARY_VICTORY',   'RoseForbidStrategyMilitaryVictory'
      UNION ALL SELECT 'VICTORY_STRATEGY_DIPLOMATIC_VICTORY', 'RoseForbidStrategyDiplomaticVictory') v
JOIN Strategies s ON s.StrategyType = v.StrategyType;

-- The leaders' victory preferences (negative Strategies values, which would
-- lower the conditions needed below 0) are the pick's leader lean instead; the
-- Flat Earther +5 stays and keeps Science off for good; AGENTS.md "One victory
-- strategy at a time"
DELETE FROM AiFavoredItems
WHERE Value < 0
  AND Item IN ('VICTORY_STRATEGY_SCIENCE_VICTORY', 'VICTORY_STRATEGY_CULTURAL_VICTORY',
    'VICTORY_STRATEGY_RELIGIOUS_VICTORY', 'VICTORY_STRATEGY_MILITARY_VICTORY',
    'VICTORY_STRATEGY_DIPLOMATIC_VICTORY')
  AND ListType IN (SELECT ListType FROM AiLists WHERE System = 'Strategies');

-- Focus strategies: on while the pick is Science (or Culture) from the
-- Renaissance era, since no list can be both strategy- and era-limited; same
-- Forbidden layout; AGENTS.md "Focus strategies"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('STRATEGY_ROSE_SCIENCE_FOCUS', 'KIND_VICTORY_STRATEGY'),
('STRATEGY_ROSE_CULTURE_FOCUS', 'KIND_VICTORY_STRATEGY');

INSERT OR IGNORE INTO Strategies (StrategyType, NumConditionsNeeded) VALUES
('STRATEGY_ROSE_SCIENCE_FOCUS', 0),
('STRATEGY_ROSE_CULTURE_FOCUS', 0);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, Disqualifier) VALUES
('STRATEGY_ROSE_SCIENCE_FOCUS', 'Is Not Major', 1),
('STRATEGY_ROSE_CULTURE_FOCUS', 'Is Not Major', 1);

INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, StringValue, ThresholdValue, Forbidden) VALUES
('STRATEGY_ROSE_SCIENCE_FOCUS', 'Call Lua Function', 'RoseForbidStrategyScienceFocus', 0, 1),
('STRATEGY_ROSE_CULTURE_FOCUS', 'Call Lua Function', 'RoseForbidStrategyCultureFocus', 0, 1);

-- Flat Earther agenda: the Science focus barred, as the base agenda list bars
-- Science Victory (a Strategies Value adds to the conditions needed);
-- AGENTS.md "Focus strategies"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseFlatEartherFocus');
INSERT OR IGNORE INTO AiLists (ListType, AgendaType, System) VALUES
('RoseFlatEartherFocus', 'TRAIT_AGENDA_FLAT_EARTHER', 'Strategies');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseFlatEartherFocus', 'STRATEGY_ROSE_SCIENCE_FOCUS', 1, 5);

-- Rapid Expansion (base): its conditions stay, and a Forbidden Lua check also
-- ends it from the Renaissance era and at once in a war with a major (the base
-- war condition is a counted row, so the engine's hold could keep it running);
-- AGENTS.md "Rapid Expansion revamp"
INSERT OR IGNORE INTO StrategyConditions
    (StrategyType, ConditionFunction, StringValue, ThresholdValue, Forbidden)
SELECT 'STRATEGY_RAPID_EXPANSION', 'Call Lua Function', 'RoseForbidStrategyRapidExpansion', 0, 1
WHERE EXISTS (SELECT 1 FROM Strategies WHERE StrategyType = 'STRATEGY_RAPID_EXPANSION');
