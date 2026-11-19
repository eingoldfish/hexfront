class_name DebugFillStockpileCommand
extends Command
## Playtest tool: the current player's stockpile is filled up, so every resource is there in
## the amount the rules name for it (EconomyRules.debug_fill_amount). The game menu's debug
## switch "unlimited resources" gives this order again whenever the stockpile has dropped,
## so the player never runs out while the switch is on.
##
## A command like any other, because every change to the state is one (CLAUDE.md rule 3);
## so it is saved and replayed correctly. Only the debug page of the game menu offers it,
## and that exists in debug builds only. It must be refused once matches are played against
## other people.

const TYPE: StringName = &"debug_fill_stockpile"


static func create(issuing_player_id: int) -> DebugFillStockpileCommand:
	var command: DebugFillStockpileCommand = DebugFillStockpileCommand.new()
	command.player_id = issuing_player_id
	return command


static func from_dict(data: Dictionary) -> DebugFillStockpileCommand:
	return create(int(data["player_id"]))


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	return is_turn_of(state, player_id) and state.rules.economy.debug_fill_amount > 0


## True if this player has less of any resource than a filled stockpile holds.
static func is_needed(state: GameState, filling_player_id: int) -> bool:
	var stockpile: Stockpile = state.stockpile_of(filling_player_id)
	for type: ResourceType in state.rules.resources.resource_types:
		if stockpile.amount(type.id) < state.rules.economy.debug_fill_amount:
			return true
	return false


func apply(state: GameState) -> Array[GameEvent]:
	var stockpile: Stockpile = state.stockpile_of(player_id)
	var missing: Dictionary[StringName, int] = {}
	for type: ResourceType in state.rules.resources.resource_types:
		var gap: int = state.rules.economy.debug_fill_amount - stockpile.amount(type.id)
		if gap > 0:
			missing[type.id] = gap
	stockpile.add(missing)
	return []


func payload_to_dict() -> Dictionary:
	return {}
