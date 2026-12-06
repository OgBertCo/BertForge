extends AbilityBase
## Nova: a lobbed frag grenade that bounces once and bursts on a short fuse.

const ROW := {"speed": 21.0, "gravity": 14.0, "radius": 6.0, "blast": 110.0, "bounces": 1,
	"fuse": 1.6, "color": "#ff9a3d", "size": 0.14, "kind": "blast"}


func use() -> void:
	if not ready_to_use():
		return
	var t: Transform3D = player.aim_transform()
	var dir := (-t.basis.z + Vector3.UP * 0.22).normalized()
	var p := Projectile.spawn(player, player.head.global_position + dir * 0.6, dir, ROW, player, 0.0)
	p.velocity += player.velocity * 0.5
	Sfx.play_at("grenade_launch", player.global_position, -2.0)
	start_cooldown()


func pose_tp() -> String:
	return "throw"
