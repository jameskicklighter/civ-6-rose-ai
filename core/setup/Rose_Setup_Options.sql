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
