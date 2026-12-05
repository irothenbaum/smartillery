event_inherited()
destroy_effect = draw_particle_enemy_5_destroy

// no equation until the spawn animation finishes (see Step, end of the last spawn phase): give back the answer
// enemy_initialize reserved, so nothing can be typed at the silo while it's still a black hole
if (instance_exists(id)) {
	get_game_controller().release_answer(answer)
	equation = ""
	answer = ""
}

// Shader for octagon fill as missile charges
_u_color = shader_get_uniform(sh_octagon_fill, "u_vColor")
_u_sections = shader_get_uniform(sh_octagon_fill, "u_sections")
_u_rotation = shader_get_uniform(sh_octagon_fill, "u_rotation")
_u_uvs = shader_get_uniform(sh_octagon_fill, "u_uvs")
attack_color = global.enemy_attack_color
attack_color_arr = color_to_array(attack_color)

my_health = 5
image_scale = 0.12
image_xscale = image_scale
image_yscale = image_scale

// Teleport to a closer location, at same angle from center. Spawns along the top and bottom edges used to land
// exactly on the room's edge (room_height / 2 from center), leaving the silo half off-screen, so pull it in far
// enough that its whole body stays visible
var _sprite_half_size = (sprite_get_width(sprite_index) * image_scale) / 2
var _spawn_distance = min(global.room_width, global.room_height) / 2 - _sprite_half_size - global.oob_margin
var _spawn_angle = point_direction(global.xcenter, global.ycenter, x, y)
x = global.xcenter + lengthdir_x(_spawn_distance, _spawn_angle)
y = global.ycenter + lengthdir_y(_spawn_distance, _spawn_angle)

// Delay between missile shots (in seconds)
missile_delay = 6 * game_get_speed(gamespeed_fps)

image_angle = point_direction(x, y, global.xcenter, global.ycenter)

// Spawn animation state
// Phases: 0 = black hole growing, 1 = enemy fading in, 2 = black hole shrinking, 3 = complete
spawn_phase = 0
spawn_timer = 0
// circle grow, circle delay, enemy appear, circle shrink
spawn_phase_durations = [1.0, 0.5, 0.5, 0.5] // seconds for each phase
total_spawn_phases = array_length(spawn_phase_durations)

blackhole_max_radius = _sprite_half_size * 1.2 // slightly larger than sprite
blackhole_radius = 1

// Start enemy invisible during spawn
image_alpha = 0

function register_hit(_damage_amount) {
	instance_create_layer(x, y, LAYER_FG_EFFECTS, obj_particle_effect, {effect: draw_particle_enemy_5_damage});
	
	my_health -= _damage_amount

	if (my_health > 0) {
		// something other than a typed answer (an ultimate, a damage burst) can hit the silo mid-spawn. Don't give it
		// an equation or start its fire timer early: both start when the spawn animation finishes
		if (!has_spawned()) {
			return
		}

		// Reset missile spawn timer when hit
		alarm[0] = missile_delay / slow_multiplier

		get_game_controller().release_answer(answer);

		// Generate new equation
		enemy_generate_question(self)
		return
	} else {
		// my_health <= 0 || insta_kill
		instance_destroy();
	}
}

function has_spawned() {
	return spawn_phase >= total_spawn_phases
}

function fire_shot() {
	instance_create_layer(x, y, LAYER_INSTANCES, obj_enemy_5_missile)

	// Wait before next shot
	alarm[0] = missile_delay / slow_multiplier
}
