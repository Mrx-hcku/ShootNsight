extends AnimatableBody3D
# apne aap chalne wali lift: har floor par 4 second rukti hai
var floors := 6
var base := 0.0
var target := 0
var dir := 1
var wait := 4.0

func _physics_process(delta: float) -> void:
	if wait > 0.0:
		wait -= delta
		return
	var goal := base + target * 3.2
	position.y = move_toward(position.y, goal, 1.4 * delta)
	if is_equal_approx(position.y, goal):
		wait = 4.0
		if target >= floors - 1:
			dir = -1
		elif target <= 0:
			dir = 1
		target += dir
