-- AI Free Strategic Resources: 4 of each strategic resource per turn, except Horses and Iron, for an AI on
-- King or above once it has the technology that reveals that resource (AGENTS.md "AI free strategic resources").

INSERT INTO Requirements (RequirementId, RequirementType)
SELECT DISTINCT 'ROSE_REQUIRES_' || PrereqTech, 'REQUIREMENT_PLAYER_HAS_TECHNOLOGY'
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');
INSERT INTO RequirementArguments (RequirementId, Name, Value)
SELECT DISTINCT 'ROSE_REQUIRES_' || PrereqTech, 'TechnologyType', PrereqTech
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');

INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_AI_FREE_' || ResourceType, 'REQUIREMENTSET_TEST_ALL'
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');
INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_FREE_' || ResourceType, r.RequirementId
FROM Resources,
     (SELECT 'REQUIRES_PLAYER_IS_AI' AS RequirementId UNION ALL SELECT 'ROSE_REQUIRES_DIFFICULTY_KING') r
WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');
INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_AI_FREE_' || ResourceType, 'ROSE_REQUIRES_' || PrereqTech
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');

INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId)
SELECT 'ROSE_AI_FREE_' || ResourceType, 'MODIFIER_PLAYER_ADJUST_FREE_RESOURCE_IMPORT_EXTRACTION', 'ROSE_AI_FREE_' || ResourceType
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_FREE_' || ResourceType, 'ResourceType', ResourceType
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');
INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT 'ROSE_AI_FREE_' || ResourceType, 'Amount', 4
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');

INSERT INTO TraitModifiers (TraitType, ModifierId)
SELECT 'TRAIT_LEADER_MAJOR_CIV', 'ROSE_AI_FREE_' || ResourceType
FROM Resources WHERE ResourceClassType = 'RESOURCECLASS_STRATEGIC' AND PrereqTech IS NOT NULL
  AND ResourceType NOT IN ('RESOURCE_HORSES', 'RESOURCE_IRON');
