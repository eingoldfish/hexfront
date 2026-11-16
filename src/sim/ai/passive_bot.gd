class_name PassiveBot
extends RefCounted
## Phase 1 placeholder: a bot that only ends its turn. It already works like every later bot:
## it looks at the state and returns commands, the same ones a human uses (CLAUDE.md rule 3).
## The exploring bot of Phase 1 replaces it.


static func decide(state: GameState, player_id: int) -> Array[Command]:
	var commands: Array[Command] = []
	if not state.players.is_empty() and state.current_player().id == player_id:
		commands.append(EndTurnCommand.create(player_id))
	return commands
