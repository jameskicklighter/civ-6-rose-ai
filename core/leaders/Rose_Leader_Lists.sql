-- ============================================================================
-- Rose AI: lists attached to leader and civilization traits (AiLists.LeaderType
-- holds the trait), and the leader-and-era lists, which carry no LeaderType and
-- sit on a leader era window strategy instead (Rose_Strategies.sql): a trait's
-- lists apply in every era and a strategy's lists to every player.
-- Trait membership is in Rose_Leader_Traits.sql.
-- AGENTS.md "## Current Features", "### leaders/ (Rose_Leader_Traits.sql, Rose_Leader_Lists.sql)".
-- ============================================================================

-- Religious leaders except Saladin (his window below): Holy Site favored, Ancient to Medieval eras; AGENTS.md "Religious leader Holy Site favored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseReligiousHolySiteDistricts');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseReligiousHolySiteDistricts', 'Districts');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_RELIGIOUS_HOLY_SITE', 'RoseReligiousHolySiteDistricts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseReligiousHolySiteDistricts', 'DISTRICT_HOLY_SITE', 1);

-- Religious leaders except Saladin: Great Prophet points, Ancient and Classical eras; AGENTS.md "Religious leader Great Prophet pseudoyield"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseReligiousEarlyPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseReligiousEarlyPseudoYields', 'PseudoYields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_RELIGIOUS_EARLY',  'RoseReligiousEarlyPseudoYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseReligiousEarlyPseudoYields', 'PSEUDOYIELD_GPP_PROPHET', 1, 100);

-- Saladin (both personas): a Holy Site before his free Prophet, Classical and Medieval eras; AGENTS.md "Saladin Holy Site favored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseSaladinHolySiteDistricts');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseSaladinHolySiteDistricts',   'Districts');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_SALADIN_HOLY_SITE', 'RoseSaladinHolySiteDistricts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseSaladinHolySiteDistricts',   'DISTRICT_HOLY_SITE', 1);

-- Avoid Early Holy Sites leaders: Holy Site disfavored, Ancient era only; AGENTS.md "Avoid Early Holy Sites trait created"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAvoidHSEarlyDistricts');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseAvoidHSEarlyDistricts',      'Districts');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_AVOID_HOLY_SITES_EARLY', 'RoseAvoidHSEarlyDistricts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseAvoidHSEarlyDistricts',      'DISTRICT_HOLY_SITE', 0);

-- Every leader but Mvemba (convert trait, no Holy Sites): Faith weight back to
-- neutral in the Classical and Medieval eras, cancelling the base default and
-- era Faith biases (Classical -5 in sum, Medieval -30); AGENTS.md
-- "Faith neutral in the early eras"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseFaithNeutralClassicalYields'),
('RoseFaithNeutralMedievalYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseFaithNeutralClassicalYields', 'Yields'),
('RoseFaithNeutralMedievalYields',  'Yields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_FAITH_NEUTRAL_CLASSICAL', 'RoseFaithNeutralClassicalYields'),
('STRATEGY_ROSE_FAITH_NEUTRAL_MEDIEVAL',  'RoseFaithNeutralMedievalYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseFaithNeutralClassicalYields', 'YIELD_FAITH', 1, 5),
('RoseFaithNeutralMedievalYields',  'YIELD_FAITH', 1, 30);

-- Religious leaders (the Saladins too): the base Faith default -25 cancelled in
-- the Ancient era; AGENTS.md "Faith neutral in the early eras"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseReligiousFaithAncientYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseReligiousFaithAncientYields', 'Yields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_RELIGIOUS_FAITH_ANCIENT', 'RoseReligiousFaithAncientYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseReligiousFaithAncientYields', 'YIELD_FAITH', 1, 25);

-- Low religious preference leaders: the base trait's Great Prophet -75 and
-- Faith -50 cancelled in the Classical and Medieval eras; AGENTS.md
-- "Faith neutral in the early eras"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseLowReligionNeutralPseudoYields'),
('RoseLowReligionNeutralYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseLowReligionNeutralPseudoYields', 'PseudoYields'),
('RoseLowReligionNeutralYields',       'Yields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_LOW_RELIGION_NEUTRAL', 'RoseLowReligionNeutralPseudoYields'),
('STRATEGY_ROSE_LOW_RELIGION_NEUTRAL', 'RoseLowReligionNeutralYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseLowReligionNeutralPseudoYields', 'PSEUDOYIELD_GPP_PROPHET', 1, 75),
('RoseLowReligionNeutralYields',       'YIELD_FAITH',             1, 50);

-- Non-religious leaders but Mvemba (low-religion leaders included), in the
-- Classical and Medieval eras while they have founded no religion and a slot
-- is open: Faith and Great Prophet weight, so they fill the religion slots the
-- religious leaders leave; AGENTS.md "Religion push for non-religious AIs"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseNonReligiousProphetPseudoYields'),
('RoseNonReligiousProphetYields');
INSERT OR IGNORE INTO AiLists (ListType, System) VALUES
('RoseNonReligiousProphetPseudoYields', 'PseudoYields'),
('RoseNonReligiousProphetYields',       'Yields');
INSERT OR IGNORE INTO Strategy_Priorities (StrategyType, ListType) VALUES
('STRATEGY_ROSE_NON_RELIGIOUS_PROPHET', 'RoseNonReligiousProphetPseudoYields'),
('STRATEGY_ROSE_NON_RELIGIOUS_PROPHET', 'RoseNonReligiousProphetYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseNonReligiousProphetPseudoYields', 'PSEUDOYIELD_GPP_PROPHET', 1, 25),
('RoseNonReligiousProphetYields',       'YIELD_FAITH',             1, 50);

-- Religious leaders, always: Astrology favored, so the Holy Site is open early
-- (a tech favor stays off strategies, and no longer matters once researched);
-- AGENTS.md "Astrology for religious AIs"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseReligiousTechs');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseReligiousTechs', 'TRAIT_LEADER_RELIGIOUS_MAJOR_CIV', 'Technologies');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseReligiousTechs', 'TECH_ASTROLOGY', 1);

-- Low religious preference: Stonehenge always disfavored (a Buildings list has no effect on a strategy); AGENTS.md "Stonehenge disfavored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseLowRelBuildings');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseLowRelBuildings',  'TRAIT_LEADER_LOW_RELIGIOUS_PREFERENCE',    'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseLowRelBuildings',  'BUILDING_STONEHENGE', 0);

-- Avoid Early Holy Sites leaders: Stonehenge always disfavored; AGENTS.md "Stonehenge disfavored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAvoidHSBuildings');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseAvoidHSBuildings', 'TRAIT_LEADER_ROSE_AVOID_EARLY_HOLY_SITES', 'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseAvoidHSBuildings', 'BUILDING_STONEHENGE', 0);

-- Religious leaders: Stonehenge always favored (both Saladins outweigh it with
-- their own disfavors below); Theodora's base disfavor is removed so it does not cancel the favor;
-- AGENTS.md "Religious leader Stonehenge favored"
DELETE FROM AiFavoredItems
WHERE ListType = 'TheodoraWonders' AND Item = 'BUILDING_STONEHENGE';
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseReligiousBuildings');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseReligiousBuildings', 'TRAIT_LEADER_RELIGIOUS_MAJOR_CIV', 'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseReligiousBuildings', 'BUILDING_STONEHENGE', 1);

-- Audience Chamber favored for every major; expansionists (the trait, or the
-- random Expansionist agenda) favor the Ancestral Hall and disfavor the
-- Chamber: the first list cancels its favor, the second disfavors it (a list
-- holds an item once);
-- AGENTS.md "Tier 1 government building by leader"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseMajorCivChamberBuildings'),
('RoseExpansionistHallBuildings'),
('RoseExpansionistHallBuildings2'),
('RoseExpansionistAgendaHallBuildings'),
('RoseExpansionistAgendaHallBuildings2');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseMajorCivChamberBuildings',   'TRAIT_LEADER_MAJOR_CIV',    'Buildings'),
('RoseExpansionistHallBuildings',  'TRAIT_LEADER_EXPANSIONIST', 'Buildings'),
('RoseExpansionistHallBuildings2', 'TRAIT_LEADER_EXPANSIONIST', 'Buildings');
INSERT OR IGNORE INTO AiLists (ListType, AgendaType, System) VALUES
('RoseExpansionistAgendaHallBuildings',  'TRAIT_AGENDA_EXPANSIONIST', 'Buildings'),
('RoseExpansionistAgendaHallBuildings2', 'TRAIT_AGENDA_EXPANSIONIST', 'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseMajorCivChamberBuildings',         'BUILDING_GOV_TALL', 1),
('RoseExpansionistHallBuildings',        'BUILDING_GOV_TALL', 0),
('RoseExpansionistHallBuildings',        'BUILDING_GOV_WIDE', 1),
('RoseExpansionistHallBuildings2',       'BUILDING_GOV_TALL', 0),
('RoseExpansionistAgendaHallBuildings',  'BUILDING_GOV_TALL', 0),
('RoseExpansionistAgendaHallBuildings',  'BUILDING_GOV_WIDE', 1),
('RoseExpansionistAgendaHallBuildings2', 'BUILDING_GOV_TALL', 0);

-- Religious leaders: Grand Master's Chapel (land units bought with Faith)
-- favored; AGENTS.md "Tier 2 government building by leader"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseReligiousChapelBuildings');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseReligiousChapelBuildings', 'TRAIT_LEADER_RELIGIOUS_MAJOR_CIV', 'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseReligiousChapelBuildings', 'BUILDING_GOV_FAITH', 1);

-- Matthias Corvinus and Harald (Varangian), the levy leaders: Foreign Ministry
-- favored and its two rivals disfavored. The second Harald list outweighs his
-- religious Chapel favor (a list holds an item once);
-- AGENTS.md "Tier 2 government building by leader"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseMatthiasLevyBuildings'),
('RoseHaraldAltLevyBuildings'),
('RoseHaraldAltLevyBuildings2');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseMatthiasLevyBuildings',   'TRAIT_LEADER_RAVEN_KING', 'Buildings'),
('RoseHaraldAltLevyBuildings',  'TRAIT_LEADER_HARALD_ALT', 'Buildings'),
('RoseHaraldAltLevyBuildings2', 'TRAIT_LEADER_HARALD_ALT', 'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseMatthiasLevyBuildings',   'BUILDING_GOV_CITYSTATES', 1),
('RoseMatthiasLevyBuildings',   'BUILDING_GOV_SPIES',      0),
('RoseMatthiasLevyBuildings',   'BUILDING_GOV_FAITH',      0),
('RoseHaraldAltLevyBuildings',  'BUILDING_GOV_CITYSTATES', 1),
('RoseHaraldAltLevyBuildings',  'BUILDING_GOV_SPIES',      0),
('RoseHaraldAltLevyBuildings',  'BUILDING_GOV_FAITH',      0),
('RoseHaraldAltLevyBuildings2', 'BUILDING_GOV_FAITH',      0);

-- Catherine (Black Queen) and Wu Zetian, the spy leaders: Intelligence Agency
-- favored (Kristina's base list already favors her Queen's Bibliotheque);
-- AGENTS.md "Tier 2 government building by leader"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseCatherineSpyBuildings'),
('RoseWuZetianSpyBuildings');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseCatherineSpyBuildings', 'FLYING_SQUADRON_TRAIT',  'Buildings'),
('RoseWuZetianSpyBuildings',  'TRAIT_LEADER_WU_ZETIAN', 'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseCatherineSpyBuildings', 'BUILDING_GOV_SPIES', 1),
('RoseWuZetianSpyBuildings',  'BUILDING_GOV_SPIES', 1);

-- Naval-bias leaders and England (civilization trait, so every English
-- leader): Celestial Navigation, the tech of the Harbor and the Royal Navy
-- Dockyard, always favored; AGENTS.md "Celestial Navigation for naval AIs"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseNavalBiasTechs'),
('RoseEnglandTechs');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseNavalBiasTechs', 'TRAIT_LEADER_ROSE_NAVAL_BIAS',           'Technologies'),
('RoseEnglandTechs',   'TRAIT_CIVILIZATION_ROYAL_NAVY_DOCKYARD', 'Technologies');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseNavalBiasTechs', 'TECH_CELESTIAL_NAVIGATION', 1),
('RoseEnglandTechs',   'TECH_CELESTIAL_NAVIGATION', 1);

-- Original Harald: the engine's native Coastal Raid tactic (no tree node can
-- issue it); the alternate Harald lacks the ability; AGENTS.md "Original Harald raid support"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseHaraldRaidTactics');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseHaraldRaidTactics',    'TRAIT_LEADER_MELEE_COASTAL_RAIDS', 'Tactics');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseHaraldRaidTactics',    'Coastal Raid',                  1, 2);

-- Original Harald: naval melee production; AGENTS.md "Original Harald raid support"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseHaraldRaidUnitBuilds');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseHaraldRaidUnitBuilds', 'TRAIT_LEADER_MELEE_COASTAL_RAIDS', 'UnitPromotionClasses');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseHaraldRaidUnitBuilds', 'PROMOTION_CLASS_NAVAL_MELEE',   1, 15);

-- Basil: moderate cavalry preference; AGENTS.md "Basil religious-war support"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseBasilWarUnitBuilds');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseBasilWarUnitBuilds', 'TRAIT_LEADER_BASIL', 'UnitPromotionClasses');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseBasilWarUnitBuilds', 'PROMOTION_CLASS_HEAVY_CAVALRY', 1, 10),
('RoseBasilWarUnitBuilds', 'PROMOTION_CLASS_LIGHT_CAVALRY', 1, 8);

-- Basil: Holy War favored; AGENTS.md "Basil religious-war support"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseBasilWarDiplomacy');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseBasilWarDiplomacy',  'TRAIT_LEADER_BASIL', 'DiplomaticActions');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseBasilWarDiplomacy',  'DIPLOACTION_DECLARE_HOLY_WAR',  1, 40);

-- The three aggressive-military lists below are emptied before they are filled.
DELETE FROM AiFavoredItems
WHERE ListType IN (
    'RoseAggressiveMilitaryPseudoYields',
    'RoseAggressiveMilitaryDiplomacy',
    'RoseAggressiveMilitaryTechs'
);

-- Aggressive military: friendship penalty, a standing army in every era and
-- nuclear device demand; AGENTS.md "Aggressive military diplomacy and army",
-- "Aggressive-military nuclear preferences"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAggressiveMilitaryPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseAggressiveMilitaryPseudoYields', 'TRAIT_LEADER_AGGRESSIVE_MILITARY', 'PseudoYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseAggressiveMilitaryPseudoYields', 'PSEUDOYIELD_DIPLOMATIC_BONUS',    1, -15),
('RoseAggressiveMilitaryPseudoYields', 'PSEUDOYIELD_UNIT_COMBAT',         1,  30),
('RoseAggressiveMilitaryPseudoYields', 'PSEUDOYIELD_STANDING_ARMY_NUMBER', 1, 20),
('RoseAggressiveMilitaryPseudoYields', 'PSEUDOYIELD_STANDING_ARMY_VALUE',  1, 15),
('RoseAggressiveMilitaryPseudoYields', 'PSEUDOYIELD_NUCLEAR_WEAPON',      1,  20);

-- Aggressive military: formal and surprise war and nuclear use favored
-- ("Will use nukes" then passes without a negative war value); AGENTS.md
-- "Aggressive military diplomacy and army", "Aggressive-military nuclear preferences"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAggressiveMilitaryDiplomacy');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseAggressiveMilitaryDiplomacy',    'TRAIT_LEADER_AGGRESSIVE_MILITARY', 'DiplomaticActions');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseAggressiveMilitaryDiplomacy',    'DIPLOACTION_DECLARE_FORMAL_WAR',  1,   0),
('RoseAggressiveMilitaryDiplomacy',    'DIPLOACTION_DECLARE_SURPRISE_WAR', 1,  0),
('RoseAggressiveMilitaryDiplomacy',    'DIPLOACTION_USE_NUCLEAR_WEAPON',  1,   0);

-- Aggressive military: the techs to Uranium, devices, the Bomber and
-- thermonuclear devices, with their Modern/Atomic prerequisites (a tech list
-- acts only once a tech is available); AGENTS.md "Aggressive-military nuclear preferences"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAggressiveMilitaryTechs');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseAggressiveMilitaryTechs',        'TRAIT_LEADER_AGGRESSIVE_MILITARY', 'Technologies');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseAggressiveMilitaryTechs',        'TECH_STEEL',                       1),
('RoseAggressiveMilitaryTechs',        'TECH_COMBUSTION',                  1),
('RoseAggressiveMilitaryTechs',        'TECH_REPLACEABLE_PARTS',           1),
('RoseAggressiveMilitaryTechs',        'TECH_ADVANCED_BALLISTICS',         1),
('RoseAggressiveMilitaryTechs',        'TECH_COMBINED_ARMS',               1),
('RoseAggressiveMilitaryTechs',        'TECH_NUCLEAR_FISSION',             1),
('RoseAggressiveMilitaryTechs',        'TECH_ADVANCED_FLIGHT',             1),
('RoseAggressiveMilitaryTechs',        'TECH_NUCLEAR_FUSION',              1);

-- Gandhi: Nuke Happy's device demand, permanent (base GandhiTechs and the
-- base agenda lists are untouched); AGENTS.md "Gandhi always nuclear-willing"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseGandhiPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseGandhiPseudoYields', 'TRAIT_LEADER_SATYAGRAHA', 'PseudoYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseGandhiPseudoYields', 'PSEUDOYIELD_NUCLEAR_WEAPON',     1, 20);

-- Gandhi: nuclear use favored; AGENTS.md "Gandhi always nuclear-willing"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseGandhiDiplomacy');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseGandhiDiplomacy',    'TRAIT_LEADER_SATYAGRAHA', 'DiplomaticActions');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseGandhiDiplomacy',    'DIPLOACTION_USE_NUCLEAR_WEAPON', 1,  0);

-- Gandhi: the same eight techs as RoseAggressiveMilitaryTechs; AGENTS.md "Gandhi always nuclear-willing"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseGandhiTechs');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseGandhiTechs',        'TRAIT_LEADER_SATYAGRAHA', 'Technologies');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseGandhiTechs',        'TECH_STEEL',                     1),
('RoseGandhiTechs',        'TECH_COMBUSTION',                1),
('RoseGandhiTechs',        'TECH_REPLACEABLE_PARTS',         1),
('RoseGandhiTechs',        'TECH_ADVANCED_BALLISTICS',       1),
('RoseGandhiTechs',        'TECH_COMBINED_ARMS',             1),
('RoseGandhiTechs',        'TECH_NUCLEAR_FISSION',           1),
('RoseGandhiTechs',        'TECH_ADVANCED_FLIGHT',           1),
('RoseGandhiTechs',        'TECH_NUCLEAR_FUSION',            1);

-- Bull Moose Roosevelt: Preserve always favored; AGENTS.md "Bull Moose Roosevelt Preserve favored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseRooseveltDistricts');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseRooseveltDistricts', 'TRAIT_LEADER_ANTIQUES_AND_PARKS',    'Districts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseRooseveltDistricts', 'DISTRICT_PRESERVE', 1);

-- John Curtin: Preserve always favored; AGENTS.md "John Curtin Preserve favored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseCurtinDistricts');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseCurtinDistricts',    'TRAIT_LEADER_CITADEL_CIVILIZATION',  'Districts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseCurtinDistricts',    'DISTRICT_PRESERVE', 1);

-- Maori (civilization trait, so any Maori leader): Preserve always favored; AGENTS.md "Maori Preserve favored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseMaoriDistricts');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseMaoriDistricts',     'TRAIT_CIVILIZATION_MAORI_MANA',      'Districts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseMaoriDistricts',     'DISTRICT_PRESERVE', 1);

-- Saladin (both personas, in the religious group): Stonehenge disfavored, one
-- list per persona trait, so with the base disfavor it outweighs the religious
-- favor; AGENTS.md "Leader groups curated"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseSaladinBuildings'),
('RoseSaladinAltBuildings');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseSaladinBuildings',    'TRAIT_LEADER_RIGHTEOUSNESS_OF_FAITH', 'Buildings'),
('RoseSaladinAltBuildings', 'TRAIT_LEADER_SALADIN_ALT',            'Buildings');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseSaladinBuildings',    'BUILDING_STONEHENGE', 0),
('RoseSaladinAltBuildings', 'BUILDING_STONEHENGE', 0);

-- Nubia and Germany (civilization traits, every leader): district pseudoyield
-- +50, as Hammurabi's base agenda list gives him; AGENTS.md "District pseudoyield for Nubia and Germany"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseNubiaPseudoYields'),
('RoseGermanyPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseNubiaPseudoYields',   'TRAIT_CIVILIZATION_TA_SETI',              'PseudoYields'),
('RoseGermanyPseudoYields', 'TRAIT_CIVILIZATION_IMPERIAL_FREE_CITIES', 'PseudoYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseNubiaPseudoYields',   'PSEUDOYIELD_DISTRICT', 1, 50),
('RoseGermanyPseudoYields', 'PSEUDOYIELD_DISTRICT', 1, 50);

-- Eleanor (both personas, through their shared trait): Culture +50 and Great
-- Writer, Artist and Musician points +200 in every era (a district's value
-- counts its Great Person points by these weights), beside the base Theater
-- Square favor (EleanorDistricts, kept); AGENTS.md "Eleanor Theater Square and Great People"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseEleanorYields'),
('RoseEleanorPseudoYields');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseEleanorYields',       'TRAIT_LEADER_ELEANOR_LOYALTY', 'Yields'),
('RoseEleanorPseudoYields', 'TRAIT_LEADER_ELEANOR_LOYALTY', 'PseudoYields');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored, Value) VALUES
('RoseEleanorYields',       'YIELD_CULTURE',            1, 50),
('RoseEleanorPseudoYields', 'PSEUDOYIELD_GPP_WRITER',   1, 200),
('RoseEleanorPseudoYields', 'PSEUDOYIELD_GPP_ARTIST',   1, 200),
('RoseEleanorPseudoYields', 'PSEUDOYIELD_GPP_MUSICIAN', 1, 200);

-- Qin Shi Huang (Mandate of Heaven; his trait unlocks the Canal at Masonry):
-- Canal always favored; AGENTS.md "Qin Shi Huang Canal favored"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseQinDistricts');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseQinDistricts',       'FIRST_EMPEROR_TRAIT',                'Districts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseQinDistricts',       'DISTRICT_CANAL',    1);

-- Aggressive military: Aerodrome always favored (buildable from Flight only);
-- AGENTS.md "Aerodrome for military leaders and Military Victory"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseAggressiveMilitaryDistricts');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseAggressiveMilitaryDistricts', 'TRAIT_LEADER_AGGRESSIVE_MILITARY', 'Districts');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseAggressiveMilitaryDistricts', 'DISTRICT_AERODROME', 1);

-- Bull Moose Roosevelt: Mysticism (needed for Preserves) always favored (a Civics list has no effect on a strategy); AGENTS.md "Mysticism civic prioritized"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseRooseveltCivics');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseRooseveltCivics', 'TRAIT_LEADER_ANTIQUES_AND_PARKS',   'Civics');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseRooseveltCivics', 'CIVIC_MYSTICISM', 1);

-- John Curtin: Mysticism always favored; AGENTS.md "Mysticism civic prioritized"
INSERT OR IGNORE INTO AiListTypes (ListType) VALUES
('RoseCurtinCivics');
INSERT OR IGNORE INTO AiLists (ListType, LeaderType, System) VALUES
('RoseCurtinCivics',    'TRAIT_LEADER_CITADEL_CIVILIZATION', 'Civics');
INSERT OR IGNORE INTO AiFavoredItems (ListType, Item, Favored) VALUES
('RoseCurtinCivics',    'CIVIC_MYSTICISM', 1);
