class_name BattleInput
extends CameraGestures
## Input in a battle: the shared camera gestures, with taps turned into positions on the
## battle site (ADR 0013, question A). What a tap means is decided by the battle screen.

## A tap on the ground, in the site's centimetres.
signal ground_tapped(point_cm: Vector2i)


func _tapped(screen_point: Vector2) -> void:
	var ground: Vector3 = _camera.ground_point_at(screen_point)
	ground_tapped.emit(Vector2i(roundi(ground.x / BattleSiteView.CM), roundi(ground.z / BattleSiteView.CM)))
