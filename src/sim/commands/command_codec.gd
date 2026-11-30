class_name CommandCodec
extends RefCounted
## Turns serialised commands back into Command objects (saves, replays, multiplayer).
##
## The type string is part of the save format (ADR 0003): renaming a TYPE breaks old saves,
## so a rename needs a migration.


## Builds a command from its to_dict() form. Returns null for unknown or malformed data.
static func from_dict(data: Dictionary) -> Command:
	if not data.has("type") or not data.has("player_id"):
		push_error("CommandCodec: missing type or player_id in %s" % data)
		return null
	var type: StringName = StringName(String(data["type"]))
	match type:
		EndTurnCommand.TYPE:
			return EndTurnCommand.from_dict(data)
		MoveArmyCommand.TYPE:
			if MoveArmyCommand.is_valid_payload(data):
				return MoveArmyCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		BuildRoadCommand.TYPE:
			if BuildRoadCommand.is_valid_payload(data):
				return BuildRoadCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		BuildTileRoadCommand.TYPE:
			if BuildTileRoadCommand.is_valid_payload(data):
				return BuildTileRoadCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		DemolishBuildingCommand.TYPE:
			if DemolishBuildingCommand.is_valid_payload(data):
				return DemolishBuildingCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		DebugMoveArmyCommand.TYPE:
			if DebugMoveArmyCommand.is_valid_payload(data):
				return DebugMoveArmyCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		DebugFillStockpileCommand.TYPE:
			return DebugFillStockpileCommand.from_dict(data)
		AttackArmyCommand.TYPE:
			if AttackArmyCommand.is_valid_payload(data):
				return AttackArmyCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		RangedStrikeCommand.TYPE:
			if RangedStrikeCommand.is_valid_payload(data):
				return RangedStrikeCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		BuildOnTileCommand.TYPE:
			if BuildOnTileCommand.is_valid_payload(data):
				return BuildOnTileCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		UpgradeCityCommand.TYPE:
			if UpgradeCityCommand.is_valid_payload(data):
				return UpgradeCityCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		ChooseImprovementCommand.TYPE:
			if ChooseImprovementCommand.is_valid_payload(data):
				return ChooseImprovementCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		TrainUnitCommand.TYPE:
			if TrainUnitCommand.is_valid_payload(data):
				return TrainUnitCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		CancelTrainingCommand.TYPE:
			if CancelTrainingCommand.is_valid_payload(data):
				return CancelTrainingCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		SetTrainingRepeatCommand.TYPE:
			if SetTrainingRepeatCommand.is_valid_payload(data):
				return SetTrainingRepeatCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		MoveUnitsCommand.TYPE:
			if MoveUnitsCommand.is_valid_payload(data):
				return MoveUnitsCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		DisbandUnitsCommand.TYPE:
			if DisbandUnitsCommand.is_valid_payload(data):
				return DisbandUnitsCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		RefillArmyCommand.TYPE:
			if RefillArmyCommand.is_valid_payload(data):
				return RefillArmyCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		StartResearchCommand.TYPE:
			if StartResearchCommand.is_valid_payload(data):
				return StartResearchCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		UpgradeBuildingCommand.TYPE:
			if UpgradeBuildingCommand.is_valid_payload(data):
				return UpgradeBuildingCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
		BattleResolvedCommand.TYPE:
			if BattleResolvedCommand.is_valid_payload(data):
				return BattleResolvedCommand.from_dict(data)
			push_error("CommandCodec: malformed %s command %s" % [type, data])
			return null
	push_error("CommandCodec: unknown command type '%s'" % type)
	return null


static func to_dicts(commands: Array[Command]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for command: Command in commands:
		result.append(command.to_dict())
	return result


## Skips nothing silently: returns an empty array if any entry cannot be decoded,
## because a replay with a missing command would diverge without notice.
static func from_dicts(data: Array) -> Array[Command]:
	var result: Array[Command] = []
	for entry: Dictionary in data:
		var command: Command = from_dict(entry)
		if command == null:
			return [] as Array[Command]
		result.append(command)
	return result
