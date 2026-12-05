x = global.xcenter
y = global.ycenter	

idle_color = new CompositeColor(global.bg_color, 1)
no_health_color = new CompositeColor(c_black, 1)
low_health_color = new CompositeColor(#bf1d1d, 1)
low_health_min_brightness = 0.4 // how bright the low health red is at 0 health (1 = full #bf1d1d)

grid_color = c_white

// when the player's health goes up (e.g. a health orb lands), the health rings fade to green, hold, then fade back
heal_flash_color = new CompositeColor(global.ultimate_colors[$ ULTIMATE_HEAL], 1) // same green as health orbs
heal_flash_fade_in = 0.10 // in seconds
heal_flash_hold = 0.25 // in seconds
heal_flash_fade_out = 0.4 // in seconds
heal_flash_elapsed = infinity // in seconds since the flash started (infinity = not flashing)
heal_flash_amount = 0 // [0,1] how green the health rings are right now
last_player_health = undefined

function start_heal_flash() {
	// if we're already partway green, pick up the fade in from that point instead of dropping back to 0
	heal_flash_elapsed = heal_flash_fade_in * heal_flash_amount
}

function update_heal_flash() {
	heal_flash_elapsed += step_seconds()
	var _hold_end = heal_flash_fade_in + heal_flash_hold
	if (heal_flash_elapsed < heal_flash_fade_in) {
		heal_flash_amount = heal_flash_elapsed / heal_flash_fade_in
	} else if (heal_flash_elapsed < _hold_end) {
		heal_flash_amount = 1
	} else {
		heal_flash_amount = max(0, 1 - (heal_flash_elapsed - _hold_end) / heal_flash_fade_out)
	}
}

// when the player fires, a subtle brightness ripple rolls out from the center ring. as the front reaches each ring,
// that ring quickly brightens then slowly dims, and each ring out peaks at fire_ripple_falloff of the one inside it.
// each shot adds its own ripple so rapid fire (e.g. the assist ult) stacks
fire_ripple_brightness = 0.2 // how much white is blended into the center ring at its peak
fire_ripple_falloff = 0.66 // each ring's peak relative to the ring inside it
fire_ripple_rings = 6 // how many rings (counting the center) the ripple lights
fire_ripple_speed = 30 // how fast the front moves out, in rings per second
fire_ripple_fade_in = 0.05 // in seconds, for a ring to reach its peak once the front arrives
fire_ripple_fade_out = 0.2 // in seconds, for a ring to dim back down from its peak
fire_ripple_fade_out_power = 5 // dim curve: drops sharply then tails off. 5 = easeOutQuint, higher = steeper
fire_ripple_saturation_scale = 1 // saturation boost relative to the brightness boost (0 = brightness only)
fire_ripple_max_brightness = 0.5 // cap on stacked ripples
fire_ripples = [] // seconds since each ripple started

function add_fire_ripple() {
	array_push(fire_ripples, 0)
}

function update_fire_ripples() {
	if (global.paused) {
		return
	}
	// the outermost lit ring is done once the front has passed it and it has fully dimmed
	var _lifetime = (fire_ripple_rings - 1) / fire_ripple_speed + fire_ripple_fade_in + fire_ripple_fade_out
	for (var _r = array_length(fire_ripples) - 1; _r >= 0; _r--) {
		fire_ripples[_r] += step_seconds()
		if (fire_ripples[_r] > _lifetime) {
			array_delete(fire_ripples, _r, 1)
		}
	}
}

/**
 * @param {Real} _i -- ring index (0 = outermost)
 * @returns {Real} [0, fire_ripple_max_brightness] how much white to blend into the ring from all active ripples
 */
function get_fire_ripple_amount(_i) {
	var _rings_from_center = global.bg_number_of_circles - 1 - _i
	if (_rings_from_center >= fire_ripple_rings) {
		return 0
	}
	var _peak = fire_ripple_brightness * power(fire_ripple_falloff, _rings_from_center)
	var _arrives_at = _rings_from_center / fire_ripple_speed
	var _total = 0
	for (var _r = 0; _r < array_length(fire_ripples); _r++) {
		var _t = fire_ripples[_r] - _arrives_at
		if (_t <= 0) {
			continue
		}
		if (_t < fire_ripple_fade_in) {
			_total += _peak * (_t / fire_ripple_fade_in)
		} else {
			// 1 - easeOut(progress) == (1 - progress)^power
			var _remaining = max(0, 1 - (_t - fire_ripple_fade_in) / fire_ripple_fade_out)
			_total += _peak * power(_remaining, fire_ripple_fade_out_power)
		}
	}
	return min(_total, fire_ripple_max_brightness)
}

/**
 * Brightens and saturates a ring color by a fire ripple amount (see get_fire_ripple_amount)
 * @param {Struct.CompositeColor} _color
 * @param {Real} _amount
 * @returns {Struct.CompositeColor}
 */
function apply_fire_ripple(_color, _amount) {
	if (_amount <= 0) {
		return _color
	}
	var _c = _color.c
	// value goes up by _amount of full brightness; saturation scales up, so black/grey rings stay neutral instead of picking up a hue
	var _value = min(255, color_get_value(_c) + _amount * 255)
	var _saturation = min(255, color_get_saturation(_c) * (1 + _amount * fire_ripple_saturation_scale))
	return new CompositeColor(make_color_hsv(color_get_hue(_c), _saturation, _value), _color.o)
}

// sections of the active-ultimates ring (see draw_active_ultimates_ring), animated as ultimates start and end
ult_ring_sections = new AnimatedSections()

drawn_ring_line_alpha = array_create(global.bg_number_of_circles, 0)
drawn_ring_color = array_create(global.bg_number_of_circles, idle_color)

// we cache these computations since they never change
ring_radius = array_create(global.bg_number_of_circles, 0)
circle_precision = array_create(global.bg_number_of_circles, 0)

array_foreach(ring_radius, function(_v, _i) {
	ring_radius[_i] = get_radius_for_ring(_i)
	circle_precision[_i] = get_circle_precision_from_radius_and_degrees(ring_radius[_i], 360)
})

gradient_shadow = 0.5
drawn_skipped_rings = global.bg_number_of_circles
game_controller = get_game_controller()
booting_up = true
boot_up_time = 1 * game_get_speed(gamespeed_fps)
alarm[0] = boot_up_time

// ambient sparkle over the healthy (non-black) rings -- resized in Draw, destroyed in Clean Up (particle systems outlive their room otherwise)
glitter = create_background_glitter()



function get_ring_color(_i, _options) {
	if (_options.is_ulting_strike && _options.enemies_on_ring) {
		return new CompositeColor(global.ultimate_colors[$ ULTIMATE_STRIKE], 1)
	}
	
	var _ret_val = _i < _options.rounded_skipped_rings ? no_health_color : idle_color
	
	if (_options.player_health < global.max_health && _i >= _options.rounded_skipped_rings) {
		_ret_val = blend_composite_colors(_options.low_health_color, _ret_val, _options.player_health / global.max_health)
	}

	// heal flash only tints the rings that represent remaining health
	if (_options.heal_flash_amount > 0 && _i >= _options.rounded_skipped_rings) {
		_ret_val = blend_composite_colors(_ret_val, heal_flash_color, _options.heal_flash_amount / 3)
	}
	
	if (_options.is_ulting_rings && !is_undefined(_options.rings_ult_instance)) {
		_ret_val = blend_composite_colors(_ret_val, global.ultimate_colors[$ ULTIMATE_RINGS], _options.rings_ult_instance.recently_struck_rings[_i])
	}
	
	if (_options.enemies_on_ring > 0) {
		_ret_val = blend_composite_colors(_ret_val, c_white, _options.enemies_on_ring / 20)
	}
	
	return _ret_val	
}

function get_line_alpha_for_ring(_i, _options) {
	var _line_alpha = 0.1
	
	if(_i < _options.rounded_skipped_rings) {  
		_line_alpha = _line_alpha / 2	
	} else if (_options.rounded_skipped_rings > 0 && _i == _options.rounded_skipped_rings) {
		// make the edge of our missing health bar extra bright
		_line_alpha = 0.5
	}
	
	return _line_alpha
}

function get_fade_speed_for_ring(_i, _options) {
	var _fade_speed_multiplier = 1
	
	// TODO: could have logic in here if needed
	
	return global.fade_speed / _fade_speed_multiplier
}