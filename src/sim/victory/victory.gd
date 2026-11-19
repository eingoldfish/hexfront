class_name Victory
extends RefCounted
## Who is out and who has won (ADR 0023).
##
## - A player without a city is out; their armies leave the map.
## - Classic: whoever holds the capitals of all opponents wins. An opponent who is out still
##   counts: their capital must be the winner's.
## - Dominance: whoever owns every city that belongs to a player wins. Neutral cities do not
##   count.
## - When the last human is out, the match is over without a winner among the humans.
##
## Commands call update() after anything that changes who owns a city.

const NO_WINNER: int = -1


## Marks players without a city as out, removes their armies and decides the match if it is
## decided. Returns what happened, in order. Does nothing once the match is over.
static func update(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	if state.is_over:
		return events
	for player: PlayerState in state.players:
		if player.is_eliminated or not state.cities_of(player.id).is_empty():
			continue
		player.is_eliminated = true
		for army: Army in state.armies_of(player.id):
			state.remove_army(army.id)
		events.append(PlayerEliminatedEvent.create(player.id))
	var winner_id: int = winner(state)
	if winner_id != NO_WINNER:
		state.winner_id = winner_id
		state.is_over = true
		events.append(GameWonEvent.create(winner_id))
	elif not state.players.any(func(player: PlayerState) -> bool: return not player.is_bot and not player.is_eliminated):
		# Nobody is left to play for (ADR 0023, question C). Matches among bots only go on.
		if state.players.any(func(player: PlayerState) -> bool: return not player.is_bot):
			state.is_over = true
	return events


## The player who has won by the match's mode, or NO_WINNER.
static func winner(state: GameState) -> int:
	for player: PlayerState in state.players:
		if not player.is_eliminated and _has_won(state, player.id):
			return player.id
	return NO_WINNER


static func _has_won(state: GameState, player_id: int) -> bool:
	# The last one standing has won in every mode.
	var others_left: bool = state.players.any(
		func(player: PlayerState) -> bool: return player.id != player_id and not player.is_eliminated)
	if not others_left:
		return state.players.size() > 1
	if state.game_mode == GameMode.DOMINANCE:
		return false
	var foreign_capitals: int = 0
	for city: City in state.cities:
		if city.capital_of == City.NO_OWNER or city.capital_of == player_id:
			continue
		foreign_capitals += 1
		if city.owner_id != player_id:
			return false
	return foreign_capitals > 0
