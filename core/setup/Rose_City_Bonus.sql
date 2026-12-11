-- AI City Bonus by Era: flat food, production and amenities in every AI city, growing each game era
-- (AGENTS.md "AI city bonus by era"). One modifier per difficulty and era holds that era's whole amount.

-- Food and production: 0.5 per city per difficulty step for each game era from the Classical era
-- (the Classical era counts as one).
CREATE TABLE RoseCityBonusYields (YieldType TEXT NOT NULL PRIMARY KEY);
INSERT INTO RoseCityBonusYields (YieldType) VALUES ('YIELD_FOOD'), ('YIELD_PRODUCTION');

CREATE TABLE RoseCityBonusEras (EraType TEXT NOT NULL PRIMARY KEY, Amount REAL NOT NULL);
INSERT INTO RoseCityBonusEras (EraType, Amount)
SELECT e.EraType, 0.5 * (SELECT COUNT(*) FROM Eras p WHERE p.ChronologyIndex <= e.ChronologyIndex
                         AND p.ChronologyIndex >= (SELECT ChronologyIndex FROM Eras WHERE EraType = 'ERA_CLASSICAL'))
FROM Eras e WHERE e.ChronologyIndex >= (SELECT ChronologyIndex FROM Eras WHERE EraType = 'ERA_CLASSICAL');

INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
SELECT 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType,
       'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE', 'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType, 'YieldType', y.YieldType
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

-- Whole amounts are written without a decimal point (2, not 2.0).
INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType, 'Amount',
       CASE WHEN d.Level * e.Amount = CAST(d.Level * e.Amount AS INTEGER)
            THEN CAST(d.Level * e.Amount AS INTEGER) ELSE d.Level * e.Amount END
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

INSERT INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_LEADER_MAJOR_CIV', 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

-- Amenities: 1 per city from the Classical era, rising by 1 every other era (2 from the Renaissance era,
-- 3 from the Modern, 4 from the Information), the same at every difficulty from King.
CREATE TABLE RoseCityAmenityEras (EraType TEXT NOT NULL PRIMARY KEY, Amount INTEGER NOT NULL);
INSERT INTO RoseCityAmenityEras (EraType, Amount)
SELECT e.EraType, (SELECT COUNT(*) FROM Eras p WHERE p.ChronologyIndex < e.ChronologyIndex
                   AND p.ChronologyIndex >= (SELECT ChronologyIndex FROM Eras WHERE EraType = 'ERA_CLASSICAL')) / 2 + 1
FROM Eras e WHERE e.ChronologyIndex >= (SELECT ChronologyIndex FROM Eras WHERE EraType = 'ERA_CLASSICAL');

INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
SELECT 'ROSE_AI_CITY_AMENITY_' || d.DifficultyType || '_' || e.EraType, 'MODIFIER_PLAYER_CITIES_ADJUST_POLICY_AMENITY',
       'ROSE_AI_AT_' || d.DifficultyType || '_IN_' || e.EraType
FROM RoseBonusDifficulties d, RoseCityAmenityEras e;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_CITY_AMENITY_' || d.DifficultyType || '_' || e.EraType, 'Amount', e.Amount
FROM RoseBonusDifficulties d, RoseCityAmenityEras e;

INSERT INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_LEADER_MAJOR_CIV', 'ROSE_AI_CITY_AMENITY_' || d.DifficultyType || '_' || e.EraType
FROM RoseBonusDifficulties d, RoseCityAmenityEras e;
