-- Requirements shared by the AI bonus options (yield scaling, city bonus, free strategic resources):
-- one requirement set per difficulty and game era, true for an AI at that difficulty (Deity's also
-- covers any above it) while the game is in exactly that era, so each bonus is one modifier carrying its full amount and an AI city
-- holds at most one per yield (AGENTS.md "AI bonus options"). Every bonus component loads this file,
-- so every row is INSERT OR IGNORE.

-- The difficulties from King, with their step count (King 1, Emperor 2, Immortal 3, Deity 4).
CREATE TABLE IF NOT EXISTS RoseBonusDifficulties (DifficultyType TEXT NOT NULL PRIMARY KEY, Level INTEGER NOT NULL);
INSERT OR IGNORE INTO RoseBonusDifficulties (DifficultyType, Level)
VALUES ('DIFFICULTY_KING', 1), ('DIFFICULTY_EMPEROR', 2), ('DIFFICULTY_IMMORTAL', 3), ('DIFFICULTY_DEITY', 4);

-- At or above a difficulty, and below it (the same test inverted).
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_REQUIRES_' || DifficultyType, 'REQUIREMENT_PLAYER_HANDICAP_AT_OR_ABOVE' FROM RoseBonusDifficulties;
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_REQUIRES_' || DifficultyType, 'Handicap', DifficultyType FROM RoseBonusDifficulties;
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
SELECT 'ROSE_REQUIRES_BELOW_' || DifficultyType, 'REQUIREMENT_PLAYER_HANDICAP_AT_OR_ABOVE', 1 FROM RoseBonusDifficulties;
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_REQUIRES_BELOW_' || DifficultyType, 'Handicap', DifficultyType FROM RoseBonusDifficulties;

-- The game era, not the player's own, so an AI that falls behind still gets each era's bonus: at least
-- an era, and before it (the same test inverted).
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_REQUIRES_GAME_' || EraType, 'REQUIREMENT_GAME_ERA_ATLEAST_EXPANSION' FROM Eras;
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_REQUIRES_GAME_' || EraType, 'EraType', EraType FROM Eras;
INSERT OR IGNORE INTO Requirements (RequirementId, RequirementType, Inverse)
SELECT 'ROSE_REQUIRES_GAME_BEFORE_' || EraType, 'REQUIREMENT_GAME_ERA_ATLEAST_EXPANSION', 1 FROM Eras;
INSERT OR IGNORE INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_REQUIRES_GAME_BEFORE_' || EraType, 'EraType', EraType FROM Eras;

-- 'ROSE_AI_AT_<difficulty>_IN_<era>': an AI, at or above the difficulty and below the next one (none
-- above Deity), with the game at or past the era (none for the first) and before the next (none for the last).
INSERT OR IGNORE INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType, 'REQUIREMENTSET_TEST_ALL'
FROM RoseBonusDifficulties d, Eras e;
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType, 'REQUIRES_PLAYER_IS_AI'
FROM RoseBonusDifficulties d, Eras e;
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType, 'ROSE_REQUIRES_' || d.DifficultyType
FROM RoseBonusDifficulties d, Eras e;
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType, 'ROSE_REQUIRES_BELOW_' || n.DifficultyType
FROM RoseBonusDifficulties d, Eras e, RoseBonusDifficulties n
WHERE n.Level = d.Level + 1;
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType, 'ROSE_REQUIRES_GAME_' || e.EraType
FROM RoseBonusDifficulties d, Eras e
WHERE e.ChronologyIndex > (SELECT MIN(ChronologyIndex) FROM Eras);
INSERT OR IGNORE INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType, 'ROSE_REQUIRES_GAME_BEFORE_' || n.EraType
FROM RoseBonusDifficulties d, Eras e, Eras n
WHERE n.ChronologyIndex = (SELECT MIN(ChronologyIndex) FROM Eras WHERE ChronologyIndex > e.ChronologyIndex);
