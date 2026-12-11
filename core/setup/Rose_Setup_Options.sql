-- City-State Starting Difficulty, picked by the host in the game setup (AGENTS.md "City-state starting difficulty").
-- A Game option, so it is saved with the game and is the same on every machine. Value 0 changes nothing;
-- 1 to 3 each load one InGame component of Rose_AI.modinfo, whose criteria match these values.
INSERT INTO Parameters (ParameterId, Name, Description, Domain, DefaultValue, ConfigurationGroup, ConfigurationId, GroupId, SortIndex)
VALUES ('RoseCityStateDifficulty', 'LOC_ROSE_CITY_STATE_DIFFICULTY_NAME', 'LOC_ROSE_CITY_STATE_DIFFICULTY_DESCRIPTION',
        'RoseCityStateDifficulties', 0, 'Game', 'ROSE_CITY_STATE_DIFFICULTY', 'AdvancedOptions', 2100);

-- King gives city-states nothing Prince does not, so it is not offered.
INSERT INTO DomainValues (Domain, Value, Name, Description, SortIndex)
VALUES ('RoseCityStateDifficulties', 0, 'LOC_ROSE_CITY_STATE_DIFFICULTY_PRINCE', 'LOC_ROSE_CITY_STATE_DIFFICULTY_PRINCE_DESCRIPTION', 10),
       ('RoseCityStateDifficulties', 1, 'LOC_DIFFICULTY_EMPEROR_NAME', 'LOC_ROSE_CITY_STATE_DIFFICULTY_EMPEROR_DESCRIPTION', 20),
       ('RoseCityStateDifficulties', 2, 'LOC_DIFFICULTY_IMMORTAL_NAME', 'LOC_ROSE_CITY_STATE_DIFFICULTY_IMMORTAL_DESCRIPTION', 30),
       ('RoseCityStateDifficulties', 3, 'LOC_DIFFICULTY_DEITY_NAME', 'LOC_ROSE_CITY_STATE_DIFFICULTY_DEITY_DESCRIPTION', 40);

-- AI bonus options (AGENTS.md "AI bonus options"). Each exists only under the rulesets where it works
-- (Key1/Key2, as the expansions declare their own options), so it is not offered where it would do
-- nothing. Default (0) or unchecked changes nothing; On (1) loads that option's InGame component of
-- Rose_AI.modinfo, whose criteria also check the ruleset.
INSERT INTO Parameters (Key1, Key2, ParameterId, Name, Description, Domain, DefaultValue, ConfigurationGroup, ConfigurationId, GroupId, SortIndex)
SELECT 'Ruleset', r.RulesetType, p.ParameterId, p.Name, p.Description, p.Domain, 0, 'Game', p.ConfigurationId, 'AdvancedOptions', p.SortIndex
FROM (SELECT 'RULESET_EXPANSION_1' AS RulesetType UNION ALL SELECT 'RULESET_EXPANSION_2') r,
     (SELECT 'RoseAIYieldScaling' AS ParameterId, 'LOC_ROSE_AI_YIELD_SCALING_NAME' AS Name, 'LOC_ROSE_AI_YIELD_SCALING_DESCRIPTION' AS Description,
             'RoseAIBonusChoices' AS Domain, 'ROSE_AI_YIELD_SCALING' AS ConfigurationId, 2110 AS SortIndex
      UNION ALL
      SELECT 'RoseAICityBonus', 'LOC_ROSE_AI_CITY_BONUS_NAME', 'LOC_ROSE_AI_CITY_BONUS_DESCRIPTION',
             'RoseAIBonusChoices', 'ROSE_AI_CITY_BONUS', 2120) p;

-- Strategic resource stockpiles exist only in Gathering Storm.
INSERT INTO Parameters (Key1, Key2, ParameterId, Name, Description, Domain, DefaultValue, ConfigurationGroup, ConfigurationId, GroupId, SortIndex)
VALUES ('Ruleset', 'RULESET_EXPANSION_2', 'RoseAIFreeStrategics', 'LOC_ROSE_AI_FREE_STRATEGICS_NAME', 'LOC_ROSE_AI_FREE_STRATEGICS_DESCRIPTION',
        'bool', 0, 'Game', 'ROSE_AI_FREE_STRATEGICS', 'AdvancedOptions', 2130);

INSERT INTO DomainValues (Domain, Value, Name, Description, SortIndex)
VALUES ('RoseAIBonusChoices', 0, 'LOC_ROSE_AI_BONUS_DEFAULT', 'LOC_ROSE_AI_BONUS_DEFAULT_DESCRIPTION', 10),
       ('RoseAIBonusChoices', 1, 'LOC_ROSE_AI_BONUS_ON', 'LOC_ROSE_AI_BONUS_ON_DESCRIPTION', 20);
