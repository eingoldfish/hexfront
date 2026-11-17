@abstract
class_name Command
extends RefCounted
## Every change to the GameState is a Command (CLAUDE.md rule 3, ADR 0002).
##
## Players, bots and the end of a battle all create the same command types. GameSession runs
## validate() and only then apply(). apply() may assume validate() passed and must draw any
## randomness from state.rng, so replaying the same commands gives the same match.
##
## A command holds only the order. What it caused comes back from apply() as events.
##
## Commands are serialisable for saves, replays and later multiplayer. A new command type
## needs a TYPE constant, the abstract methods below and an entry in CommandCodec.

## The player issuing the command.
var player_id: int = 0


@abstract func get_type() -> StringName


## True if the command is legal in this state. Must not change the state.
@abstract func validate(state: GameState) -> bool


## Changes the state and returns what happened, in order. Only called after validate()
## returned true.
@abstract func apply(state: GameState) -> Array[GameEvent]


## Command-specific fields for serialisation; "type" and "player_id" are added by to_dict().
@abstract func payload_to_dict() -> Dictionary


## True if `acting_player_id` may give orders now: it is their turn and no battle is waiting
## for its result. While a battle is open, only BattleResolvedCommand is legal (ADR 0009).
static func may_act(state: GameState, acting_player_id: int) -> bool:
	if state.players.is_empty() or state.current_player().id != acting_player_id:
		return false
	return state.pending_battle == null


func to_dict() -> Dictionary:
	var data: Dictionary = payload_to_dict()
	data["type"] = String(get_type())
	data["player_id"] = player_id
	return data
