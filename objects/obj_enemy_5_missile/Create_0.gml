event_inherited()
collision_damage = global.damage_enemy_5_missile_collision
destroy_effect = draw_particle_enemy_5_missile_destroy

// Initialize trail variables early in case of early destruction
trail_particle_system = undefined
trail_particle_type = undefined

image_scale = 0.12
image_xscale = image_scale
image_yscale = image_scale

// Point directly away from the center
direction = point_direction(global.xcenter, global.ycenter, x, y)
image_angle = direction

// Track spawn position - missile travels straight until it's far enough away
spawn_x = x
spawn_y = y
straight_travel_distance = 4 * global.player_body_radius

// Turn speed as interpolation factor (0-1 range, lower = more gradual)
turn_speed = 0.03

// Starting speed and acceleration
speed = 0.5
acceleration = 0.02
max_speed = 4

// enemy_initialize (in event_inherited) destroys us when no unused answer is left, and its Destroy has already
// run by now -- a trail created after that would never be cleaned up
if (!instance_exists(id)) {
	exit
}

// Create trail particle system
var _trail = draw_missile_trail()
trail_particle_system = _trail.system
trail_particle_type = _trail.type

// Start emitting trail particles (about 7-10 per second)
trail_emit_interval = game_get_speed(gamespeed_fps) / 8
alarm[0] = trail_emit_interval
