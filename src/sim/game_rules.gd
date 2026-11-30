class_name GameRules
extends RefCounted
## The content data one match is played with (CLAUDE.md rule 6): unit types, army, city and morale rules,
## terrain, map generation settings, the values of the computed battle and of battle sites.
##
## Loaded once and held by the GameState for the whole match. The engine only keeps a loaded
## resource in memory while somebody holds it, so fetching a catalog again on every use read
## the file from disk each time; that was most of a bot's thinking time.
##
## Not part of the save: saves store ids, the values behind them come from the game data
## (ADR 0003). Tests can build their own rules instead of the files under data/.

var units: UnitCatalog
var army: ArmyRules
var city: CityRules
var morale: MoraleRules
var resources: ResourceCatalog
var buildings: BuildingCatalog
var economy: EconomyRules
var techs: TechCatalog
var naval: NavalRules
var bots: BotRules
var terrain: TerrainCatalog
var map_gen: MapGenSettings
var auto_resolve: AutoResolveRules
var battle_site: BattleSiteRules
var battle: BattleRules


## The rules from the files under data/.
static func load_default() -> GameRules:
	var rules: GameRules = GameRules.new()
	rules.units = UnitCatalog.load_default()
	rules.army = ArmyRules.load_default()
	rules.city = CityRules.load_default()
	rules.morale = MoraleRules.load_default()
	rules.resources = ResourceCatalog.load_default()
	rules.buildings = BuildingCatalog.load_default()
	rules.economy = EconomyRules.load_default()
	rules.techs = TechCatalog.load_default()
	rules.naval = NavalRules.load_default()
	rules.bots = BotRules.load_default()
	rules.terrain = TerrainCatalog.load_default()
	rules.map_gen = MapGenSettings.load_default()
	rules.auto_resolve = AutoResolveRules.load_default()
	rules.battle_site = BattleSiteRules.load_default()
	rules.battle = BattleRules.load_default()
	return rules
