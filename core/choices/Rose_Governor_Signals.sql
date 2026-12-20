-- ============================================================================
-- Rose AI: governor promotion entries of the inactive choice-signal registry
-- and their modifiers. The governor tables exist only in the Rise and Fall
-- and Gathering Storm rulesets, so the manifest loads this file in its own
-- component after the main one, whose files define the registry and the
-- never-active requirements reused here.
-- AGENTS.md "### choices/Rose_Governor_Signals.sql".
-- ============================================================================

-- Magnus first: flat Food and Production in his city on his base ability,
-- which the appointment score reads, and on Surplus Logistics, each above
-- Pingala's signals, so the first two titles go to the trade hub; the PLAZA
-- rows count only in a city with a Government Plaza, so he is appointed to
-- or moved into that city once it is built; AGENTS.md "Magnus trade hub signals"
-- Pingala next: flat Science and Culture on his base ability and his two
-- citizen promotions, Connoisseur's above Researcher's so Culture comes
-- first; flat, so his native per-city scores still choose where he goes,
-- except the negative PLAZA rows: the Plaza's own title goes to him on the
-- turn it is built, and in the Plaza city he would block Magnus for good;
-- AGENTS.md "Pingala signals"
-- Both the owner and the subject set contradict themselves, so none applies in play.
WITH Signals (Suffix, SourceType, Amount, YieldType, GateType) AS (VALUES
('_FOOD',             'GOVERNOR_PROMOTION_RESOURCE_MANAGER_GROUNDBREAKER',     12, 'YIELD_FOOD',       'ALWAYS'),
('_PRODUCTION',       'GOVERNOR_PROMOTION_RESOURCE_MANAGER_GROUNDBREAKER',     12, 'YIELD_PRODUCTION', 'ALWAYS'),
('_PLAZA_FOOD',       'GOVERNOR_PROMOTION_RESOURCE_MANAGER_GROUNDBREAKER',      6, 'YIELD_FOOD',       'GOV_PLAZA'),
('_PLAZA_PRODUCTION', 'GOVERNOR_PROMOTION_RESOURCE_MANAGER_GROUNDBREAKER',      6, 'YIELD_PRODUCTION', 'GOV_PLAZA'),
('_FOOD',             'GOVERNOR_PROMOTION_RESOURCE_MANAGER_SURPLUS_LOGISTICS', 12, 'YIELD_FOOD',       'ALWAYS'),
('_PRODUCTION',       'GOVERNOR_PROMOTION_RESOURCE_MANAGER_SURPLUS_LOGISTICS', 12, 'YIELD_PRODUCTION', 'ALWAYS'),
('_PLAZA_FOOD',       'GOVERNOR_PROMOTION_RESOURCE_MANAGER_SURPLUS_LOGISTICS',  6, 'YIELD_FOOD',       'GOV_PLAZA'),
('_PLAZA_PRODUCTION', 'GOVERNOR_PROMOTION_RESOURCE_MANAGER_SURPLUS_LOGISTICS',  6, 'YIELD_PRODUCTION', 'GOV_PLAZA'),
('_SCIENCE',          'GOVERNOR_PROMOTION_EDUCATOR_LIBRARIAN',                 10, 'YIELD_SCIENCE',    'ALWAYS'),
('_CULTURE',          'GOVERNOR_PROMOTION_EDUCATOR_LIBRARIAN',                 10, 'YIELD_CULTURE',    'ALWAYS'),
('_PLAZA_SCIENCE',    'GOVERNOR_PROMOTION_EDUCATOR_LIBRARIAN',                -20, 'YIELD_SCIENCE',    'GOV_PLAZA'),
('_PLAZA_CULTURE',    'GOVERNOR_PROMOTION_EDUCATOR_LIBRARIAN',                -20, 'YIELD_CULTURE',    'GOV_PLAZA'),
('',                  'GOVERNOR_PROMOTION_EDUCATOR_CONNOISSEUR',               10, 'YIELD_CULTURE',    'ALWAYS'),
('',                  'GOVERNOR_PROMOTION_EDUCATOR_RESEARCHER',                 4, 'YIELD_SCIENCE',    'ALWAYS')
)
INSERT INTO RoseChoiceBiases (BiasId, SourceKind, SourceType, Amount, GateType, YieldType)
SELECT 'ROSE_CHOICE_' || s.SourceType || s.Suffix, 'GOVERNOR_PROMOTION', s.SourceType, s.Amount, s.GateType, s.YieldType
FROM Signals s
JOIN GovernorPromotions source ON source.GovernorPromotionType = s.SourceType;

-- A Plaza signal without the Plaza district would have a gate the scorer sees
-- empty, which passes every city: drop it; AGENTS.md "AI scorer requirement rule"
DELETE FROM RoseChoiceBiases
WHERE SourceKind = 'GOVERNOR_PROMOTION' AND GateType = 'GOV_PLAZA'
  AND NOT EXISTS (SELECT 1 FROM Districts WHERE DistrictType = 'DISTRICT_GOVERNMENT');

-- Owner sets: having and lacking Future Civic (TEST_ALL: nothing passes);
-- the subject set is the same contradiction (Rose_Policy_Signals.sql), which
-- the scorer reads as empty; AGENTS.md "Pingala signals"
INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'REQUIREMENTSET_TEST_ALL'
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION';

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_HAS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION'
UNION ALL
SELECT 'ROSE_CHOICE_OWNER_' || BiasId, 'ROSE_CHOICE_LACKS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION';

-- Plaza subject gates: the city has a Government Plaza, plus the same
-- contradiction; the scorer drops the unregistered civic requirements and
-- sees the district test alone; AGENTS.md "Magnus trade hub signals"
INSERT INTO Requirements (RequirementId, RequirementType)
SELECT 'ROSE_CHOICE_REQ_HAS_GOV_PLAZA', 'REQUIREMENT_CITY_HAS_DISTRICT'
WHERE EXISTS (SELECT 1 FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION' AND GateType = 'GOV_PLAZA');

INSERT INTO RequirementArguments (RequirementId, Name, Value)
SELECT 'ROSE_CHOICE_REQ_HAS_GOV_PLAZA', 'DistrictType', 'DISTRICT_GOVERNMENT'
WHERE EXISTS (SELECT 1 FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION' AND GateType = 'GOV_PLAZA');

INSERT INTO RequirementSets (RequirementSetId, RequirementSetType)
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'REQUIREMENTSET_TEST_ALL'
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION' AND GateType = 'GOV_PLAZA';

INSERT INTO RequirementSetRequirements (RequirementSetId, RequirementId)
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'ROSE_CHOICE_REQ_HAS_GOV_PLAZA'
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION' AND GateType = 'GOV_PLAZA'
UNION ALL
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'ROSE_CHOICE_HAS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION' AND GateType = 'GOV_PLAZA'
UNION ALL
SELECT 'ROSE_CHOICE_CITY_GATE_' || BiasId, 'ROSE_CHOICE_LACKS_FUTURE_CIVIC'
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION' AND GateType = 'GOV_PLAZA';

-- One modifier per signal, a flat yield in the governor's city, attached to
-- its promotion; AGENTS.md "Pingala signals"
INSERT INTO Modifiers (ModifierId, ModifierType, OwnerRequirementSetId, SubjectRequirementSetId)
SELECT BiasId, 'MODIFIER_SINGLE_CITY_ADJUST_YIELD_CHANGE',
       'ROSE_CHOICE_OWNER_' || BiasId,
       CASE WHEN GateType = 'GOV_PLAZA' THEN 'ROSE_CHOICE_CITY_GATE_' || BiasId
            ELSE 'ROSE_CHOICE_NEVER_ACTIVE' END
FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION';

INSERT INTO ModifierArguments (ModifierId, Name, Value)
SELECT BiasId, 'Amount', Amount FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION'
UNION ALL
SELECT BiasId, 'YieldType', YieldType FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION';

INSERT INTO GovernorPromotionModifiers (GovernorPromotionType, ModifierId)
SELECT SourceType, BiasId FROM RoseChoiceBiases WHERE SourceKind = 'GOVERNOR_PROMOTION';
