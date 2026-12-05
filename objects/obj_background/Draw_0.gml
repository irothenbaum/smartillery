if (!variable_global_exists("boot_draws")) { global.boot_draws = 0 } if (global.boot_draws < 3) { global.boot_draws++; show_debug_message("BOOT 9: background draw " + string(global.boot_draws)); var _boot_f = file_text_open_append("boot_log.txt"); file_text_write_string(_boot_f, "BOOT 9: background draw " + string(global.boot_draws)); file_text_writeln(_boot_f); file_text_close(_boot_f) } // BOOT-DEBUG
// follow global.bg_color live (e.g. switching Mode on the main menu, see set_game_mode) -- the rings lerp toward
// their target color each frame, so they fade over instead of snapping
if (idle_color.c != global.bg_color) {
	idle_color = new CompositeColor(global.bg_color, 1)
}

// the main menu has no obj_player (it uses obj_menu_player), so draw full health there
var _player = get_player()
var _player_health = instance_exists(_player) ? _player.my_health : global.max_health

// heal flash: fade the health rings to green, hold, then fade back (applied in get_ring_color)
if (!is_undefined(last_player_health) && _player_health > last_player_health) {
	start_heal_flash()
}
last_player_health = _player_health
update_heal_flash()
update_fire_ripples()
var _ring_enemy_counts = array_create(global.bg_number_of_circles, 0)
with (obj_enemy_parent) {
	var _ring_number = get_ring_from_distance(point_distance(x, y, global.xcenter, global.ycenter))
	if (_ring_number >= 0 && _ring_number < array_length(_ring_enemy_counts)) {
		_ring_enemy_counts[_ring_number]++
	}
}
// obj_menu_enemy_1 isn't an obj_enemy_parent (it skips equations and the game controller), so count it too
with (obj_menu_enemy_1) {
	var _ring_number = get_ring_from_distance(point_distance(x, y, global.xcenter, global.ycenter))
	if (_ring_number >= 0 && _ring_number < array_length(_ring_enemy_counts)) {
		_ring_enemy_counts[_ring_number]++
	}
}
var _skipped_rings = global.bg_number_of_circles - ceil(global.bg_number_of_circles * (booting_up ? (1 - (alarm[0] / boot_up_time)) : (_player_health / global.max_health)))

drawn_skipped_rings = lerp(drawn_skipped_rings, _skipped_rings, global.fade_speed)

// glitter only covers the healthy rings. Uses the target (not the animated value) so a hit clears the glitter once, not every frame of the animation
set_background_glitter_radius(glitter, get_radius_for_ring(_skipped_rings))
background_glitter_step(glitter)

var _rings_ult = instance_find(obj_ultimate_rings, 0)
// no game controller on the main menu
var _has_game_controller = instance_exists(game_controller)
var _options = {
	is_ulting_strike: _has_game_controller && game_controller.is_ult_active(ULTIMATE_STRIKE),
	is_ulting_rings: _has_game_controller && game_controller.is_ult_active(ULTIMATE_RINGS),
	rings_ult_instance: _rings_ult,
	player_health: _player_health,
	heal_flash_amount: heal_flash_amount,
	// from 210 for full health to 255 for 0 health
	health_hue: 255 - (_player_health / global.max_health) * 45,
	skipped_rings: _skipped_rings,
	rounded_skipped_rings: round(drawn_skipped_rings),
	// the rings get redder as health drops -- darken that red as they do, so low health reads as dim rather than vivid
	low_health_color: new CompositeColor(merge_color(c_black, low_health_color.c, lerp(low_health_min_brightness, 1, clamp(_player_health / global.max_health, 0, 1))), 1),
}

for(var _i = 0; _i < global.bg_number_of_circles; _i++) {	
	_options.enemies_on_ring = _ring_enemy_counts[_i]
	
	var _fade_speed = get_fade_speed_for_ring(_i,_options)
	var _ring_color = get_ring_color(_i, _options)
	
	drawn_ring_color[_i] = lerp_color(drawn_ring_color[_i], _ring_color, 0.2)
	
	/*
	drawn_ring_hue[_i] = lerp(drawn_ring_hue[_i], get_hue_for_ring(_i, _options), _fade_speed)
	drawn_ring_saturation[_i] = lerp(drawn_ring_saturation[_i], get_saturation_for_ring(_i, _options), _fade_speed)
	drawn_ring_lumosity[_i] = lerp(drawn_ring_lumosity[_i], get_lumosity_for_ring(_i, _options), _fade_speed)
	var _color = make_color_hsv(drawn_ring_hue[_i], drawn_ring_saturation[_i], drawn_ring_lumosity[_i]);
	*/
	
	// fire ripple goes on top of the lerped color so it stays crisp instead of being smoothed out
	draw_set_composite_color(apply_fire_ripple(drawn_ring_color[_i], get_fire_ripple_amount(_i)))
	draw_set_circle_precision(circle_precision[_i])
	draw_circle(x, y, ring_radius[_i], false)
	
	drawn_ring_line_alpha[_i] = lerp(drawn_ring_line_alpha[_i], get_line_alpha_for_ring(_i, _options), global.fade_speed)
	draw_set_composite_color(new CompositeColor(grid_color, drawn_ring_line_alpha[_i]))
	draw_circle(x,y, ring_radius[_i], true)
	reset_composite_color()
}

// active ultimates (drawn here so it sits with the rings it occupies)
draw_active_ultimates_ring(x, y, ult_ring_sections)
