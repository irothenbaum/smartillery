// Draw black hole during spawn animation (phases 0, 1, 2)
if (spawn_phase < total_spawn_phases && blackhole_radius > 0) {
	draw_set_color(c_black)
	draw_circle(x, y, blackhole_radius, false)
}

// Only draw enemy sprite after we've finished spawning entirely
if (spawn_phase >= total_spawn_phases) {
	// Calculate how close we are to firing (0 = just reset, 1 = about to fire)
	// read through get_alarm_remaining_ratio: pausing turns alarm[0] off (-1), which read directly showed the
	// silo fully charged for the whole pause
	var _fire_progress = 1 - get_alarm_remaining_ratio(self, missile_delay / slow_multiplier)

	// Calculate how many octagon sections to fill (0-8)
	var _sections_filled = floor(_fire_progress * 8)

	if (_sections_filled > 0) {
		// Get sprite UV bounds on texture page
		var _uvs = sprite_get_uvs(sprite_index, image_index)

		// Draw sprite with octagon sections filled purple
		shader_set(sh_octagon_fill)
		shader_set_uniform_f_array(_u_color, attack_color_arr)
		shader_set_uniform_f(_u_sections, _sections_filled)
		// the shader measures angles in the sprite's own texture space, which already turns with image_angle -- so no
		// image_angle here (adding it rotated the pies a second time, off the art's slices). The art's spokes sit at
		// 22.5 + 45k degrees, so start half a section (pi/8) before the facing direction (+x): slice 1 is centered on it
		shader_set_uniform_f(_u_rotation, -pi / 8)
		// Pass UV bounds: left, top, right, bottom
		shader_set_uniform_f(_u_uvs, _uvs[0], _uvs[1], _uvs[2], _uvs[3])
		draw_sprite_ext(sprite_index, image_index, x, y, image_xscale, image_yscale, image_angle, c_white, image_alpha)
		shader_reset()
	} else {
		draw_self()
	}
} else if (spawn_phase >= 1) {
	draw_self()
}
