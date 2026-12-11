-- AI City Bonus by Era: flat food, production and amenities in every AI city, growing each game era
-- (AGENTS.md "AI city bonus by era").

-- Food and production: 0.5 per city per difficulty step for each game era from the Classical era.
CREATE TABLE RoseCityBonusYields (YieldType TEXT NOT NULL PRIMARY KEY);
INSERT INTO RoseCityBonusYields (YieldType) VALUES ('YIELD_FOOD'), ('YIELD_PRODUCTION');

CREATE TABLE RoseCityBonusEras (EraType TEXT NOT NULL PRIMARY KEY);
INSERT INTO RoseCityBonusEras (EraType)
SELECT EraType FROM Eras WHERE ChronologyIndex >= (SELECT ChronologyIndex FROM Eras WHERE EraType = 'ERA_CLASSICAL');

INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
SELECT 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType,
       'MODIFIER_PLAYER_CITIES_ADJUST_CITY_YIELD_CHANGE', 'ROSE_AI_' || d.DifficultyType || '_' || e.EraType
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType, 'YieldType', y.YieldType
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType, 'Amount', 0.5
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

INSERT INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_LEADER_MAJOR_CIV', 'ROSE_AI_CITY_' || y.YieldType || '_' || d.DifficultyType || '_' || e.EraType
FROM RoseCityBonusYields y, RoseBonusDifficulties d, RoseCityBonusEras e;

-- Amenities: 1 per city every other game era from the Medieval era (Medieval, Industrial, Atomic,
-- Future), the same at every difficulty from King.
CREATE TABLE RoseCityAmenityEras (EraType TEXT NOT NULL PRIMARY KEY);
INSERT INTO RoseCityAmenityEras (EraType)
SELECT EraType FROM Eras
WHERE ChronologyIndex >= (SELECT ChronologyIndex FROM Eras WHERE EraType = 'ERA_MEDIEVAL')
  AND (ChronologyIndex - (SELECT ChronologyIndex FROM Eras WHERE EraType = 'ERA_MEDIEVAL')) % 2 = 0;

INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
SELECT 'ROSE_AI_CITY_AMENITY_' || EraType, 'MODIFIER_PLAYER_CITIES_ADJUST_POLICY_AMENITY', 'ROSE_AI_DIFFICULTY_KING_' || EraType
FROM RoseCityAmenityEras;

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_CITY_AMENITY_' || EraType, 'Amount', 1 FROM RoseCityAmenityEras;

INSERT INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_LEADER_MAJOR_CIV', 'ROSE_AI_CITY_AMENITY_' || EraType FROM RoseCityAmenityEras;
