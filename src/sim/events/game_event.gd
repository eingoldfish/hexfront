@abstract
class_name GameEvent
extends RefCounted
## Something that happened when a command was applied (ADR 0002, addendum).
##
## Command.apply() returns its events in the order they happened and GameSession passes them
## on with command_applied. The view plays them back (walks, later battles), and tests can
## check what happened instead of only the end state.
##
## Events are plain data and never saved: after loading, the state alone is the truth.
