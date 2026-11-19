class_name StartResearchCommand
extends Command
## The current player begins researching a technology (ADR 0021): one at a time, paid in
## full at the start, done after its research time. Everything it requires must be
## researched.

const TYPE: StringName = &"start_research"

var tech_id: StringName = &""


static func create(issuing_player_id: int, researched_tech_id: StringName) -> StartResearchCommand:
	var command: StartResearchCommand = StartResearchCommand.new()
	command.player_id = issuing_player_id
	command.tech_id = researched_tech_id
	return command


static func from_dict(data: Dictionary) -> StartResearchCommand:
	return create(int(data["player_id"]), StringName(String(data["tech_id"])))


static func is_valid_payload(data: Dictionary) -> bool:
	return DictCheck.has_type(data, "tech_id", TYPE_STRING)


func get_type() -> StringName:
	return TYPE


func validate(state: GameState) -> bool:
	if not is_turn_of(state, player_id):
		return false
	var tech: TechType = state.rules.techs.find(tech_id)
	if tech == null or state.research_of(player_id).is_researching():
		return false
	if not Research.available(state, player_id).has(tech):
		return false
	return state.stockpile_of(player_id).can_pay(Research.price(state, player_id, tech))


func apply(state: GameState) -> Array[GameEvent]:
	var tech: TechType = state.rules.techs.find(tech_id)
	state.stockpile_of(player_id).pay(Research.price(state, player_id, tech))
	var research: PlayerResearch = state.research_of(player_id)
	research.current_id = tech.id
	research.turns_left = maxi(tech.research_turns, 1)
	return [ResearchStartedEvent.create(player_id, tech.id)]


func payload_to_dict() -> Dictionary:
	return {"tech_id": String(tech_id)}
