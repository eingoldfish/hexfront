class_name GameSession
extends RefCounted
## A running match and the single gate through which its GameState changes.
##
## Players (via the view), bots and battle results all call submit(). The view reads `state`
## and listens to the signals; it never modifies `state` itself (CLAUDE.md rule 2).
##
## The session keeps the start state and every applied command, so a match can be replayed
## exactly from them (determinism, ADR 0002).

## `events` is what the command caused, in order (ADR 0002, addendum).
signal command_applied(command: Command, events: Array[GameEvent])
signal command_rejected(command: Command)

## Read-only for everything outside src/sim/.
var state: GameState
var _initial_state: Dictionary = {}
var _history: Array[Command] = []


## `rules` null means the game's own data under data/.
static func start(
	seed_value: int, players: Array[PlayerState], map_radius: int, rules: GameRules = null,
	mode: StringName = GameMode.CLASSIC, difficulty: StringName = Difficulty.NORMAL,
	map_type: StringName = &""
) -> GameSession:
	return from_state(GameState.new_game(seed_value, players, map_radius, rules, mode, difficulty, map_type))


## Continues from an existing state, e.g. a loaded save. History starts empty from here.
static func from_state(initial: GameState) -> GameSession:
	var session: GameSession = GameSession.new()
	session.state = initial
	session._initial_state = initial.to_dict()
	return session


## Rebuilds a match from its start state and command log, with the rules it was played with.
## Returns null if a command is no longer valid, since the replay would diverge from the original.
static func replay(
	initial_state: Dictionary, commands: Array[Command], rules: GameRules = null
) -> GameSession:
	var session: GameSession = from_state(GameState.from_dict(initial_state, rules))
	for i: int in commands.size():
		if not session.submit(commands[i]):
			push_error("GameSession.replay: command %d (%s) rejected" % [i, commands[i].get_type()])
			return null
	return session


## Validates and applies a command. Returns false and leaves the state untouched if it is illegal.
func submit(command: Command) -> bool:
	if command == null or not command.validate(state):
		command_rejected.emit(command)
		return false
	var events: Array[GameEvent] = command.apply(state)
	_history.append(command)
	command_applied.emit(command, events)
	return true


func get_history() -> Array[Command]:
	return _history.duplicate()


func get_initial_state() -> Dictionary:
	return _initial_state.duplicate(true)
