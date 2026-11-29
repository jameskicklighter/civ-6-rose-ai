-- City-state starting difficulty: the level the host picked; Rose_CityState_Start.sql applies it
-- (AGENTS.md "City-state starting difficulty").
CREATE TABLE RoseCityStateStart (Difficulty TEXT NOT NULL);
INSERT INTO RoseCityStateStart (Difficulty) VALUES ('DIFFICULTY_IMMORTAL');
