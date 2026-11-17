@abstract
class_name GameEvent
extends RefCounted
## Something that happened while a command was applied (ADR 0002, addendum of 2026-11-17).
##
## Command.apply() returns its events in the order they happened; GameSession hands them on
## with command_applied. The view plays them back (walks, later battles) instead of reading
## fields of the command, and tests can check what happened, not only the end state.
##
## Events are plain data and never saved: after loading, the state alone is the truth.
