var _game_controller = get_game_controller()

if (is_controlled) {
	if (global.paused) {
		// hold the in-progress guess while paused -- unless the pause screen's menu input is taking the keyboard
		// (it hands the guess back when it closes, see obj_pause_overlay)
		if (!instance_exists(obj_menu_input)) {
			keyboard_string = message
		}
		return
	}

	if (device_index >= 0) {
		// ── Gamepad input ──────────────────────────────────────────────
		var _submit  = gamepad_button_check_pressed(device_index, gp_face1)
		var _pad_up  = gamepad_button_check_pressed(device_index, gp_padu)
		var _pad_dn  = gamepad_button_check_pressed(device_index, gp_padd)
		var _pad_lt  = gamepad_button_check_pressed(device_index, gp_padl)
		var _pad_rt  = gamepad_button_check_pressed(device_index, gp_padr)
		var _activate_ult = gamepad_button_check_pressed(device_index, gp_face4)

		if (_activate_ult) {
			_game_controller.activate_ultimate(owner_player_id)
		} else if (_submit && string_length(message) > 0) {
			_game_controller.handle_submit_code(message, owner_player_id)
			last_guess = message
			guess_numeric = 0
			message = ""
		} else if (_pad_up) {
			guess_numeric = 0
			message = string(guess_numeric)
		} else if (_pad_dn) {
			guess_numeric += 4
			message = string(guess_numeric)
		} else if (_pad_lt) {
			guess_numeric += 1
			message = string(guess_numeric)
		} else if (_pad_rt) {
			guess_numeric += 10
			message = string(guess_numeric)
		}

	} else if (device_is_remote(device_index)) {
		// ── Remote Play guest keyboard (see scr_remote_play_input) ─────
		// replays this frame's key presses in order, so a fast "4", "2", Enter lands as "42" submitted
		var _events = remote_key_events_for(device_index)
		var _max_length = global.is_math_mode ? 4 : global.max_word_length + 1
		var _typed = false
		for (var _i = 0; _i < array_length(_events); _i++) {
			var _ev = _events[_i]
			var _sc = _ev.scancode
			if (_sc == RPI_SCANCODE_RETURN || _sc == RPI_SCANCODE_KEYPAD_ENTER || _sc == RPI_SCANCODE_SPACE) {
				if (string_length(message) > 0) {
					_game_controller.handle_submit_code(message, owner_player_id)
					last_guess = message
					guess_numeric = 0
					message = ""
				}
			} else if (_sc == RPI_SCANCODE_BACKSPACE) {
				message = string_copy(message, 1, string_length(message) - 1)
			} else if (string_length(message) < _max_length) {
				// math mode takes digits only (the ultimate code is "000"); word mode takes letters
				var _ch = global.is_math_mode
					? remote_event_digit(_ev)
					: string_lower(string_letters(_ev.char > 0 ? chr(_ev.char) : ""))
				if (_ch != "") {
					message += _ch
					_typed = true
				}
			}
		}

		if (_typed && !is_undefined(shake_start)) {
			alarm[0] = 1
		}

	} else {
		// ── Keyboard input ─────────────────────────────────────────────
		if (keyboard_check_pressed(vk_enter) or keyboard_check_pressed(vk_space)) {
			if (string_length(message) > 0) {
				_game_controller.handle_submit_code(message, owner_player_id)
				last_guess = message
				guess_numeric = 0
			}
			keyboard_string = "";
		} else if (keyboard_check_pressed(vk_up)) {
			guess_numeric = 0
			message = string(guess_numeric)
			keyboard_string = string(guess_numeric)
		} else if (keyboard_check_pressed(vk_down)) {
			guess_numeric += 4
			message = string(guess_numeric)
			keyboard_string = string(guess_numeric)
		} else if (keyboard_check_pressed(vk_left)) {
			guess_numeric += 1
			message = string(guess_numeric)
			keyboard_string = string(guess_numeric)
		} else if (keyboard_check_pressed(vk_right)) {
			guess_numeric += 10
			message = string(guess_numeric)
			keyboard_string = string(guess_numeric)
		} else {
			keyboard_string = string_copy(keyboard_string, 0, global.is_math_mode ? 4 : global.max_word_length + 1);

			if (keyboard_string != message) {
				message = keyboard_string
			}

			if (!is_undefined(shake_start) && string_length(message) > 0) {
				alarm[0] = 1
			}
		}
	}
}

streak_ratio = min(get_game_controller().streak[$ owner_player_id] / global.point_streak_requirement, 1)

if (!is_undefined(shake_start)) {
	var _play_time = get_play_time()
	x = initial_x + (sin(total_shakes * TAU * (_play_time - shake_start) / total_shake_time) * shake_magnitude)
	render_x = x
}

render_x = lerp(render_x, x, global.fade_speed)

if (!is_undefined(streak_fire)) {
	size_streak_fire()
}
