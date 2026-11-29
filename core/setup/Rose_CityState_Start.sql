-- City-state starting difficulty: every city-state starts with at least the units and walls the game
-- gives a city-state at the level in RoseCityStateStart; one at a higher difficulty keeps its own
-- (AGENTS.md "City-state starting difficulty"). A row's count at difficulty D is
-- Quantity + DifficultyDelta * (D - MinDifficulty), counted in Difficulties row order. A row at or below
-- the level becomes the level's count, required at the lowest difficulty, which every city-state meets,
-- plus a row from the next difficulty up whose count is the whole-unit step there and which keeps
-- DifficultyDelta for each step above that.
-- Rows above the level are left as they are.
CREATE TABLE RoseCityStateRanks (DifficultyType TEXT NOT NULL PRIMARY KEY, Rank INTEGER NOT NULL);
INSERT INTO RoseCityStateRanks (DifficultyType, Rank)
SELECT d.DifficultyType, (SELECT COUNT(*) FROM Difficulties x WHERE x.rowid <= d.rowid) FROM Difficulties d;

INSERT OR IGNORE INTO BonusMinorStartingUnits (Unit, Era, Quantity, OnDistrictCreated, District, MinDifficulty, DifficultyDelta)
SELECT Unit, Era,
       CAST(Quantity + DifficultyDelta * (
           (SELECT r.Rank FROM RoseCityStateRanks r JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty) + 1
         - (SELECT Rank FROM RoseCityStateRanks WHERE DifficultyType = BonusMinorStartingUnits.MinDifficulty)) AS INTEGER)
     - (Quantity + CAST(DifficultyDelta * (
           (SELECT r.Rank FROM RoseCityStateRanks r JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty)
         - (SELECT Rank FROM RoseCityStateRanks WHERE DifficultyType = BonusMinorStartingUnits.MinDifficulty)) AS INTEGER)),
       OnDistrictCreated, District,
       (SELECT n.DifficultyType FROM RoseCityStateRanks n JOIN RoseCityStateRanks r ON n.Rank = r.Rank + 1
        JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty),
       DifficultyDelta
FROM BonusMinorStartingUnits
WHERE DifficultyDelta > 0
  AND (SELECT Rank FROM RoseCityStateRanks WHERE DifficultyType = BonusMinorStartingUnits.MinDifficulty)
   <= (SELECT r.Rank FROM RoseCityStateRanks r JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty)
  AND EXISTS (SELECT 1 FROM RoseCityStateRanks n JOIN RoseCityStateRanks r ON n.Rank = r.Rank + 1
              JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty);

UPDATE BonusMinorStartingUnits
SET Quantity = Quantity + CAST(DifficultyDelta * (
        (SELECT r.Rank FROM RoseCityStateRanks r JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty)
      - (SELECT Rank FROM RoseCityStateRanks WHERE DifficultyType = BonusMinorStartingUnits.MinDifficulty)) AS INTEGER),
    DifficultyDelta = 0,
    MinDifficulty = (SELECT DifficultyType FROM RoseCityStateRanks WHERE Rank = 1)
WHERE (SELECT Rank FROM RoseCityStateRanks WHERE DifficultyType = BonusMinorStartingUnits.MinDifficulty)
   <= (SELECT r.Rank FROM RoseCityStateRanks r JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty);

UPDATE StartingBuildings
SET MinDifficulty = (SELECT DifficultyType FROM RoseCityStateRanks WHERE Rank = 1)
WHERE MinorOnly = 1
  AND (SELECT Rank FROM RoseCityStateRanks WHERE DifficultyType = StartingBuildings.MinDifficulty)
   <= (SELECT r.Rank FROM RoseCityStateRanks r JOIN RoseCityStateStart s ON r.DifficultyType = s.Difficulty);
