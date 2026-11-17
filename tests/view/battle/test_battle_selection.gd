extends GutTest
## Which figures are selected in a battle (ADR 0013, question B).

const ATTACKER: int = BattleFigure.ATTACKER

var _battle: BattleSim
var _selection: BattleSelection


func before_each() -> void:
	_battle = BattleSimFixture.sim([&"infantry", &"infantry", &"cavalry"], [&"infantry"], null, true, true)
	_selection = BattleSelection.new(_battle, ATTACKER)


func test_starts_empty_and_reports_changes() -> void:
	assert_true(_selection.is_empty())
	watch_signals(_selection)
	_selection.select_all()
	assert_signal_emitted(_selection, "changed")
	assert_eq(_selection.ids().size(), 21)


func test_troop_kind_and_single_figure() -> void:
	_selection.select_troop(2)
	assert_eq(_selection.ids().size(), 5)
	assert_true(_selection.is_troop_selected(2))
	assert_false(_selection.is_troop_selected(0))
	_selection.select_type(_battle.figure(0).unit_type.id)
	assert_eq(_selection.ids().size(), 16)
	assert_false(_selection.is_troop_selected(0), "two troops are more than one")
	_selection.select_figure(3)
	assert_eq(_selection.ids(), [3] as Array[int])
	_selection.clear()
	assert_true(_selection.is_empty())


func test_only_own_living_figures_can_be_selected() -> void:
	var enemy: BattleFigure = _battle.living_of(BattleFigure.DEFENDER)[0]
	_selection.select_figure(enemy.id)
	assert_true(_selection.is_empty())
	_selection.select_figure(9999)
	assert_true(_selection.is_empty())
	_battle.hurt(_battle.figure(0), 9999)
	_selection.select_figure(0)
	assert_true(_selection.is_empty())


func test_the_fallen_drop_out_of_the_selection() -> void:
	_selection.select_troop(0)
	_battle.hurt(_battle.figure(0), 9999)
	assert_eq(_selection.ids().size(), 7)
	assert_true(_selection.is_troop_selected(0), "what is left of the troop is still the troop")


func test_tapping_narrows_from_troop_to_figure() -> void:
	var figure: BattleFigure = _battle.figure(10)
	_selection.tap_figure(figure)
	assert_true(_selection.is_troop_selected(figure.unit_index))
	_selection.tap_figure(figure)
	assert_eq(_selection.ids(), [10] as Array[int])
	_selection.tap_figure(_battle.figure(11))
	assert_true(_selection.is_troop_selected(figure.unit_index), "a tap from a single figure widens again")
