-- AI Yield Scaling: from King up, replaces the game's flat AI yield bonus (a percent per difficulty
-- level for the whole game) with one that grows each game era; Prince keeps the game's bonus
-- (AGENTS.md "AI yield scaling").

-- The game's five yield bonus modifiers now hold only for an AI at Prince (at or above Prince, not at
-- or above King), so Prince keeps exactly the game's values. They are attached only to the major-civ
-- trait; combat strength, experience and the free era boosts keep the game's values.
INSERT INTO Requirements (RequirementId, RequirementType, Inverse)
VALUES ('ROSE_REQUIRES_BELOW_DIFFICULTY_KING', 'REQUIREMENT_PLAYER_HANDICAP_AT_OR_ABOVE', 1);
INSERT INTO RequirementArguments (RequirementId, Name, Value)
VALUES ('ROSE_REQUIRES_BELOW_DIFFICULTY_KING', 'Handicap', 'DIFFICULTY_KING');
INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
VALUES ('ROSE_AI_DIFFICULTY_PRINCE_ONLY', 'REQUIREMENTSET_TEST_ALL');
INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
VALUES ('ROSE_AI_DIFFICULTY_PRINCE_ONLY', 'REQUIRES_PLAYER_IS_AI'),
       ('ROSE_AI_DIFFICULTY_PRINCE_ONLY', 'REQUIRES_HIGH_DIFFICULTY'),
       ('ROSE_AI_DIFFICULTY_PRINCE_ONLY', 'ROSE_REQUIRES_BELOW_DIFFICULTY_KING');

UPDATE Modifiers SET OwnerRequirementSetId = 'ROSE_AI_DIFFICULTY_PRINCE_ONLY'
WHERE ModifierId IN ('HIGH_DIFFICULTY_SCIENCE_SCALING', 'HIGH_DIFFICULTY_CULTURE_SCALING', 'HIGH_DIFFICULTY_FAITH_SCALING',
                     'HIGH_DIFFICULTY_PRODUCTION_SCALING', 'HIGH_DIFFICULTY_GOLD_SCALING');

-- Percent per difficulty step from King: Start in the first era, then Step more for each later era.
-- Each difficulty starts one level below the game's bonus and passes it mid-game.
CREATE TABLE RoseYieldScaling (YieldType TEXT NOT NULL PRIMARY KEY, Start INTEGER NOT NULL, Step INTEGER NOT NULL);
INSERT INTO RoseYieldScaling (YieldType, Start, Step)
VALUES ('YIELD_SCIENCE', 8, 4), ('YIELD_CULTURE', 8, 4), ('YIELD_FAITH', 8, 4),
       ('YIELD_PRODUCTION', 20, 3), ('YIELD_GOLD', 20, 3);

-- One modifier per yield, difficulty step and era; the steps and eras an AI has reached add up.
INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
SELECT 'ROSE_AI_YIELD_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType,
       'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_MODIFIER', 'ROSE_AI_' || d.DifficultyType || '_' || e.EraType
FROM RoseYieldScaling y, RoseBonusDifficulties d, Eras e;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_YIELD_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType, 'YieldType', y.YieldType
FROM RoseYieldScaling y, RoseBonusDifficulties d, Eras e;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_YIELD_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType, 'Amount',
       CASE WHEN e.ChronologyIndex = (SELECT MIN(ChronologyIndex) FROM Eras) THEN y.Start ELSE y.Step END
FROM RoseYieldScaling y, RoseBonusDifficulties d, Eras e;

INSERT INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_LEADER_MAJOR_CIV', 'ROSE_AI_YIELD_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType
FROM RoseYieldScaling y, RoseBonusDifficulties d, Eras e;
