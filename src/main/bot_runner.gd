class_name BotRunner
extends RefCounted
## Lets the bots of a match take their turns in slices.
##
## A round of bot turns can take longer than one frame on a phone. Run in one go, the game
## would freeze until the last bot is done. So the caller asks for one slice per frame and
## says when its time is up; the runner continues where it stopped.
##
## Bots give the same commands as a human, through the session (CLAUDE.md rule 3). A bot
## thinks in pieces (StrategyBot.next_step), so the caller's time is checked between armies
## and not only between orders.
##
## A battle between two bots is computed right here (ADR 0012). A battle a human is part of
## waits for that player's choice: the runner has no work until its result is in.

## Bots never need this many orders before a human is next; it only stops an endless loop.
const MAX_COMMANDS_PER_ROUND: int = 1000

var _session: GameSession
var _bots: Dictionary[int, StrategyBot] = {}
var _max_commands: int = MAX_COMMANDS_PER_ROUND
var _commands_since_human: int = 0
var _stuck: bool = false


func _init(session: GameSession, max_commands_per_round: int = MAX_COMMANDS_PER_ROUND) -> void:
	_session = session
	_max_commands = max_commands_per_round
	for player: PlayerState in session.state.players:
		if player.is_bot:
			_bots[player.id] = StrategyBot.new(player.id)


## True while a bot is next and can still act.
func has_work() -> bool:
	var state: GameState = _session.state
	if _stuck or state.is_over or not state.current_player().is_bot:
		return false
	return state.pending_battle == null or not state.pending_battle.involves_human(state)


## Submits bot orders until a human is next or `out_of_time` returns true. At least one order
## goes out per call, so a slow device still gets ahead. Returns how many were submitted.
func run_slice(out_of_time: Callable) -> int:
	var submitted: int = 0
	while has_work():
		var bot: StrategyBot = _bots[_session.state.current_player().id]
		var command: Command = _next_command(bot)
		if command == null and bot.is_thinking():
			# That piece of thinking led to no order; the next is for another frame if this
			# one's time is up.
			if out_of_time.call():
				break
			continue
		if command == null or _commands_since_human >= _max_commands:
			push_error("BotRunner: bot %d does not finish its turn; bots stopped." % bot.player_id)
			_stuck = true
			break
		_session.submit(command)
		submitted += 1
		_commands_since_human += 1
		if out_of_time.call():
			break
	if not _session.state.current_player().is_bot:
		_commands_since_human = 0
	return submitted


## The result of an open battle among bots, otherwise the bot's next order.
func _next_command(bot: StrategyBot) -> Command:
	if _session.state.pending_battle != null:
		return AutoResolve.resolve(_session.state)
	return bot.next_step(_session.state)
