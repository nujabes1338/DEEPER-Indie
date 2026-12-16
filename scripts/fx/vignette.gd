class_name Vignette
extends ColorRect
## Full-screen darkness overlay; flashes red when the player is hurt.

var health: HealthComponent


func _process(_delta: float) -> void:
	if health == null:
		return
	var hurt := clampf(1.0 - health.since_hit / 0.3, 0.0, 1.0) * 0.8
	if health.ratio() < 0.3:
		hurt = maxf(hurt, 0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.006))
	(material as ShaderMaterial).set_shader_parameter("hurt", hurt)
