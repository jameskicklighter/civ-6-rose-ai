-- ============================================================================
-- Rose AI: leader trait membership, the four Rose traits, Gandhi's agenda rows.
-- The lists attached to these traits are in Rose_Leader_Lists.sql.
-- AGENTS.md "## Current Features", "### leaders/ (Rose_Leader_Traits.sql, Rose_Leader_Lists.sql)".
-- ============================================================================

-- The science, cultural, religious and aggressive-military groups are cleared
-- and re-added from curated lists (these traits carry AI lists only, no
-- gameplay modifiers); AGENTS.md "Leader groups curated"
DELETE FROM LeaderTraits
WHERE TraitType IN ('TRAIT_LEADER_SCIENCE_MAJOR_CIV', 'TRAIT_LEADER_CULTURAL_MAJOR_CIV',
                    'TRAIT_LEADER_RELIGIOUS_MAJOR_CIV', 'TRAIT_LEADER_AGGRESSIVE_MILITARY');

-- Science leaders; AGENTS.md "Leader groups curated"
INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT LeaderType, 'TRAIT_LEADER_SCIENCE_MAJOR_CIV' FROM Leaders WHERE LeaderType IN (
    'LEADER_GILGAMESH', 'LEADER_JOAO_III', 'LEADER_JOHN_CURTIN', 'LEADER_LADY_SIX_SKY',
    'LEADER_MATTHIAS_CORVINUS', 'LEADER_NZINGA_MBANDE', 'LEADER_PACHACUTI', 'LEADER_POUNDMAKER',
    'LEADER_ROBERT_THE_BRUCE', 'LEADER_SALADIN', 'LEADER_SEJONG', 'LEADER_SEONDEOK',
    'LEADER_SULEIMAN_ALT', 'LEADER_T_ROOSEVELT', 'LEADER_TOKUGAWA', 'LEADER_WILHELMINA',
    'LEADER_YONGLE');

-- Cultural leaders; AGENTS.md "Leader groups curated"
INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT LeaderType, 'TRAIT_LEADER_CULTURAL_MAJOR_CIV' FROM Leaders WHERE LeaderType IN (
    'LEADER_CATHERINE_DE_MEDICI_ALT', 'LEADER_CLEOPATRA_ALT', 'LEADER_ELEANOR_ENGLAND',
    'LEADER_ELEANOR_FRANCE', 'LEADER_GORGO', 'LEADER_HOJO', 'LEADER_KRISTINA', 'LEADER_KUPE',
    'LEADER_LUDWIG', 'LEADER_MVEMBA', 'LEADER_PERICLES', 'LEADER_QIN', 'LEADER_RAMSES',
    'LEADER_SUNDIATA_KEITA', 'LEADER_THEODORA', 'LEADER_LAURIER', 'LEADER_T_ROOSEVELT');

-- Religious leaders (both Saladins too: the leader windows skip his traits and
-- Leaders/ keeps his Stonehenge disfavor); AGENTS.md "Leader groups curated"
INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT LeaderType, 'TRAIT_LEADER_RELIGIOUS_MAJOR_CIV' FROM Leaders WHERE LeaderType IN (
    'LEADER_BASIL', 'LEADER_GANDHI', 'LEADER_GITARJA', 'LEADER_HARDRADA', 'LEADER_HARALD_ALT',
    'LEADER_HOJO', 'LEADER_JADWIGA', 'LEADER_JAYAVARMAN', 'LEADER_KUPE', 'LEADER_LAURIER', 'LEADER_MANSA_MUSA',
    'LEADER_MENELIK', 'LEADER_PEDRO', 'LEADER_PETER_GREAT', 'LEADER_PHILIP_II', 'LEADER_SALADIN',
    'LEADER_SALADIN_ALT', 'LEADER_SUNDIATA_KEITA', 'LEADER_TAMAR', 'LEADER_THEODORA', 'LEADER_TOMYRIS');

-- Aggressive-military leaders; AGENTS.md "Leader groups curated"
INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT LeaderType, 'TRAIT_LEADER_AGGRESSIVE_MILITARY' FROM Leaders WHERE LeaderType IN (
    'LEADER_ABRAHAM_LINCOLN', 'LEADER_ALEXANDER', 'LEADER_AMBIORIX', 'LEADER_BASIL',
    'LEADER_CHANDRAGUPTA', 'LEADER_CYRUS', 'LEADER_BARBAROSSA', 'LEADER_GENGHIS_KHAN',
    'LEADER_GORGO', 'LEADER_HAMMURABI', 'LEADER_HARDRADA', 'LEADER_HARALD_ALT',
    'LEADER_JULIUS_CAESAR', 'LEADER_LAUTARO', 'LEADER_MATTHIAS_CORVINUS', 'LEADER_MONTEZUMA',
    'LEADER_NADER_SHAH', 'LEADER_PHILIP_II', 'LEADER_QIN_ALT', 'LEADER_SALADIN_ALT',
    'LEADER_SHAKA', 'LEADER_SIMON_BOLIVAR', 'LEADER_SULEIMAN', 'LEADER_VICTORIA');

-- Diplomatic victory: the Rough Rider Roosevelt (his corollary's envoys)
-- instead of the Bull Moose; AGENTS.md "Leader groups curated"
DELETE FROM LeaderTraits
WHERE TraitType = 'TRAIT_LEADER_PURSUE_DIPLOMATIC_VICTORY' AND LeaderType = 'LEADER_T_ROOSEVELT';
INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT LeaderType, 'TRAIT_LEADER_PURSUE_DIPLOMATIC_VICTORY' FROM Leaders
WHERE LeaderType = 'LEADER_T_ROOSEVELT_ROUGHRIDER';

-- Expansionist settling (base effect: lower settle thresholds) for Victoria,
-- Philip II and Peter; AGENTS.md "Expansionist settling for Victoria and Philip II"
INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT LeaderType, 'TRAIT_LEADER_EXPANSIONIST' FROM Leaders WHERE LeaderType IN (
    'LEADER_VICTORIA', 'LEADER_PHILIP_II', 'LEADER_PETER_GREAT');

-- No leader is kept off Religious Victory (Kongo cannot found a religion
-- anyway); AGENTS.md "Roosevelt NONRELIGIOUS removed"
DELETE FROM LeaderTraits
WHERE TraitType = 'TRAIT_LEADER_NONRELIGIOUS_MAJOR_CIV';

-- Low religious preference (base: Great Prophet -75, Faith -50) cleared and
-- re-added for a curated list; AGENTS.md "LOW_RELIGIOUS_PREFERENCE reset"
DELETE FROM LeaderTraits
WHERE TraitType = 'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE';

INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType) VALUES
('LEADER_ABRAHAM_LINCOLN',       'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_ALEXANDER',             'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_CYRUS',                 'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_DIDO',                  'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_ELIZABETH',             'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_GENGHIS_KHAN',          'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_GILGAMESH',             'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_JOAO_III',              'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_JULIUS_CAESAR',         'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_ROBERT_THE_BRUCE',      'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_SEJONG',                'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_SEONDEOK',              'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_SHAKA',                 'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_SULEIMAN',              'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_SULEIMAN_ALT',          'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_TOKUGAWA',              'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_TRAJAN',                'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_VICTORIA',              'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_VICTORIA_ALT',          'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE'),
('LEADER_T_ROOSEVELT_ROUGHRIDER','TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE');

-- New trait: no early Holy Site for leaders who may still want Faith later;
-- AGENTS.md "Avoid Early Holy Sites trait created"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES', 'KIND_TRAIT');

INSERT OR IGNORE INTO Traits (TraitType, InternalOnly) VALUES
('TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES', 1);

INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType) VALUES
('LEADER_ABRAHAM_LINCOLN',        'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_ALEXANDER',              'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_AMBIORIX',               'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_CATHERINE_DE_MEDICI',    'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_CATHERINE_DE_MEDICI_ALT','TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_CYRUS',                  'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_DIDO',                   'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_ELIZABETH',              'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_BARBAROSSA',             'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_GENGHIS_KHAN',           'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_GILGAMESH',              'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_GORGO',                  'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_HAMMURABI',              'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_JOAO_III',               'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_JOHN_CURTIN',            'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_JULIUS_CAESAR',          'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_LADY_SIX_SKY',           'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_MATTHIAS_CORVINUS',      'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_MONTEZUMA',              'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_NADER_SHAH',             'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_PERICLES',               'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_POUNDMAKER',             'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_QIN',                    'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_QIN_ALT',                'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_ROBERT_THE_BRUCE',       'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_SEJONG',                 'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_SEONDEOK',               'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_SHAKA',                  'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_SULEIMAN',               'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_SULEIMAN_ALT',           'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_SIMON_BOLIVAR',          'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_TOKUGAWA',               'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_TRAJAN',                 'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_VICTORIA',               'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_VICTORIA_ALT',           'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_WILHELMINA',             'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_WU_ZETIAN',              'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES'),
('LEADER_T_ROOSEVELT_ROUGHRIDER', 'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES');

-- New trait: naval-biased leaders, who favor the Harbor tech early; AGENTS.md "Naval bias trait created"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('TRAIT_LEADER_ROSE_NAVAL_BIAS', 'KIND_TRAIT');

INSERT OR IGNORE INTO Traits (TraitType, InternalOnly) VALUES
('TRAIT_LEADER_ROSE_NAVAL_BIAS', 1);

INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType) VALUES
('LEADER_WILHELMINA', 'TRAIT_LEADER_ROSE_NAVAL_BIAS'),
('LEADER_GITARJA',    'TRAIT_LEADER_ROSE_NAVAL_BIAS'),
('LEADER_KUPE',       'TRAIT_LEADER_ROSE_NAVAL_BIAS'),
('LEADER_HARDRADA',   'TRAIT_LEADER_ROSE_NAVAL_BIAS'),
('LEADER_HARALD_ALT', 'TRAIT_LEADER_ROSE_NAVAL_BIAS'),
('LEADER_JOAO_III',   'TRAIT_LEADER_ROSE_NAVAL_BIAS'),
('LEADER_PHILIP_II',  'TRAIT_LEADER_ROSE_NAVAL_BIAS');

-- New trait: every major leader who is not naval, for the Currency favor. Naval
-- are the naval-bias leaders and every leader of a civilization whose unique
-- district replaces the Harbor (England, Phoenicia); they favor Celestial
-- Navigation instead. Given leader by leader, since the major-civ trait comes
-- from LEADER_DEFAULT; AGENTS.md "Currency favored"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('TRAIT_LEADER_ROSE_NOT_NAVAL', 'KIND_TRAIT');

INSERT OR IGNORE INTO Traits (TraitType, InternalOnly) VALUES
('TRAIT_LEADER_ROSE_NOT_NAVAL', 1);

INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT DISTINCT cl.LeaderType, 'TRAIT_LEADER_ROSE_NOT_NAVAL'
FROM CivilizationLeaders cl
JOIN Civilizations c ON c.CivilizationType = cl.CivilizationType
WHERE c.StartingCivilizationLevelType = 'CIVILIZATION_LEVEL_FULL_CIV'
  AND cl.LeaderType <> 'LEADER_SPECTATOR'
  AND cl.LeaderType NOT IN (
      SELECT LeaderType FROM LeaderTraits WHERE TraitType = 'TRAIT_LEADER_ROSE_NAVAL_BIAS')
  AND cl.CivilizationType NOT IN (
      SELECT ct.CivilizationType
      FROM CivilizationTraits ct
      JOIN Districts d ON d.TraitType = ct.TraitType
      JOIN DistrictReplaces r ON r.CivUniqueDistrictType = d.DistrictType
      WHERE r.ReplacesDistrictType = 'DISTRICT_HARBOR');

-- Gandhi (the only TRAIT_LEADER_SATYAGRAHA leader): Nuke Happy's two opinion
-- modifiers on his trait, and Nuke Happy out of his hidden-agenda pool so it
-- cannot roll on top; ExclusiveAgendas is stored one way, historical agenda
-- first, as base stores its pairs; AGENTS.md "Gandhi always nuclear-willing"
INSERT OR IGNORE INTO TraitModifiers (TraitType, ModifierId) VALUES
('TRAIT_LEADER_SATYAGRAHA', 'AGENDA_HIGH_NUKE_LOVE'),
('TRAIT_LEADER_SATYAGRAHA', 'AGENDA_LOW_NUKE_LOVE');

DELETE FROM AgendaPreferredLeaders
WHERE LeaderType = 'LEADER_GANDHI'
  AND AgendaType = 'AGENDA_NUKE_LOVER';

INSERT OR IGNORE INTO ExclusiveAgendas (AgendaOne, AgendaTwo) VALUES
('AGENDA_PEACEKEEPER', 'AGENDA_NUKE_LOVER');

-- New trait: leaders whose own agenda never makes peace (an agenda
-- DiplomaticActions list disfavoring DIPLOACTION_MAKE_PEACE: Gorgo, Alexander)
-- keep it; Military Recovery's peace favor skips them (Lua reads the trait);
-- AGENTS.md "STRATEGY_ROSE_MILITARY_RECOVERY"
INSERT OR IGNORE INTO Types (Type, Kind) VALUES
('TRAIT_LEADER_ROSE_NO_PEACE', 'KIND_TRAIT');

INSERT OR IGNORE INTO Traits (TraitType, InternalOnly) VALUES
('TRAIT_LEADER_ROSE_NO_PEACE', 1);

INSERT OR IGNORE INTO LeaderTraits (LeaderType, TraitType)
SELECT DISTINCT h.LeaderType, 'TRAIT_LEADER_ROSE_NO_PEACE'
FROM HistoricalAgendas h
JOIN AgendaTraits a ON a.AgendaType = h.AgendaType
JOIN AiLists l ON l.AgendaType = a.TraitType AND l.System = 'DiplomaticActions'
JOIN AiFavoredItems f ON f.ListType = l.ListType
WHERE f.Item = 'DIPLOACTION_MAKE_PEACE' AND f.Favored = 0;
