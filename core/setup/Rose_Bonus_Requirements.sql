-- Requirements shared by the AI bonus options (yield scaling, city bonus, free strategic resources):
-- one requirement set per difficulty step and game era, true for an AI at or above that difficulty
-- once the game has reached that era (AGENTS.md "AI bonus options"). Every bonus component loads
-- this file, so every row is INSERT OR IGNORE.

-- The difficulty steps: each one an AI meets adds one step of a bonus (King 1, Emperor 2, Immortal 3, Deity 4).
CREATE TABLE IF NOT EXISTS RoseBonusDifficulties (DifficultyType TEXT NOT NULL PRIMARY KEY);
INSERT OR IGNORE INTO RoseBonusDifficulties (DifficultyType)
VALUES ('DIFFICULTY_KING'), ('DIFFICULTY_EMPEROR'), ('DIFFICULTY_IMMORTAL'), ('DIFFICULTY_DEITY');

INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_REQUIRES_' || DifficultyType, 'REQUIREMENT_PLAYER_HANDICAP_AT_OR_ABOVE' FROM RoseBonusDifficulties;
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_REQUIRES_' || DifficultyType, 'Handicap', DifficultyType FROM RoseBonusDifficulties;

-- The game era, not the player's own, so an AI that falls behind still gets each era's bonus.
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_REQUIRES_GAME_' || EraType, 'REQUIREMENT_GAME_ERA_ATLEAST_EXPANSION' FROM Eras;
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_REQUIRES_GAME_' || EraType, 'EraType', EraType FROM Eras;

INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_AI_' || d.DifficultyType || '_' || e.EraType, 'REQUIREMENTSET_TEST_ALL'
FROM RoseBonusDifficulties d, Eras e;
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_' || d.DifficultyType || '_' || e.EraType, 'REQUIRES_PLAYER_IS_AI'
FROM RoseBonusDifficulties d, Eras e;
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_' || d.DifficultyType || '_' || e.EraType, 'ROSE_REQUIRES_' || d.DifficultyType
FROM RoseBonusDifficulties d, Eras e;
-- The first era needs no era requirement.
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_' || d.DifficultyType || '_' || e.EraType, 'ROSE_REQUIRES_GAME_' || e.EraType
FROM RoseBonusDifficulties d, Eras e
WHERE e.ChronologyIndex > (SELECT MIN(ChronologyIndex) FROM Eras);
