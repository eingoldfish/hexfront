class_name SaveMigrations
extends RefCounted
## Upgrades old save data step by step to the current format (ADR 0003).
##
## For every format change: raise SaveCodec.CURRENT_SAVE_VERSION, add a
## migrate_vN_to_vN1(data: Dictionary) -> Dictionary here, register it in steps() under N,
## and add an example save of the old version to tests/fixtures/saves/. Never delete a step:
## players may load very old saves.


## Migration steps keyed by the version they upgrade from. Version 1 is the first format.
static func steps() -> Dictionary[int, Callable]:
	return {}


## Applies the steps from data's save_version up to `target_version`.
## Returns an empty Dictionary if a step is missing or fails.
static func migrate(data: Dictionary, target_version: int, migration_steps: Dictionary[int, Callable]) -> Dictionary:
	var version: int = int(data["save_version"])
	var current: Dictionary = data.duplicate(true)
	while version < target_version:
		if not migration_steps.has(version):
			push_error("SaveMigrations: no migration from save version %d" % version)
			return {}
		var migrated: Variant = migration_steps[version].call(current)
		if not migrated is Dictionary or (migrated as Dictionary).is_empty():
			push_error("SaveMigrations: migration from save version %d failed" % version)
			return {}
		current = migrated
		version += 1
		current["save_version"] = version
	return current
