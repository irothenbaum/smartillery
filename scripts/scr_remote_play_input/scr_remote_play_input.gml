// Per-guest keyboards for Remote Play Together.
//
// By default Steam merges every RPT guest's keyboard into the host's, so they'd all type into the same box.
// native/remote_play_input (remote_play_input.dll, shipped as an included file) turns on Steam's "direct input"
// mode instead: each guest's key presses arrive tagged with their Remote Play session id, and we route them to
// that guest's own player slot.
//
// Devices in global.player_device_map:
//   -1        local keyboard (the host)
//    0+       gamepad slot
//   <= -2     a remote RPT guest's keyboard: -2 - session_id (see remote_device_from_session)
//
// obj_steam_controller's Begin Step calls remote_play_input_update() right after steam_update(), so every
// Step event this frame sees the same remote key presses.

#macro DEVICE_KEYBOARD -1
#macro RPI_DLL_NAME "remote_play_input.dll"

// ERemotePlayInputType
#macro RPI_INPUT_KEY_DOWN 5

// ERemotePlayScancode (USB HID keyboard page) -- only the keys the game listens for
#macro RPI_SCANCODE_1 30
#macro RPI_SCANCODE_0 39
#macro RPI_SCANCODE_RETURN 40
#macro RPI_SCANCODE_BACKSPACE 42
#macro RPI_SCANCODE_SPACE 44
#macro RPI_SCANCODE_RIGHT 79
#macro RPI_SCANCODE_LEFT 80
#macro RPI_SCANCODE_KEYPAD_ENTER 88
#macro RPI_SCANCODE_KEYPAD_1 89
#macro RPI_SCANCODE_KEYPAD_0 98

global.rpi = {
	attempted: false,   // only try loading/enabling once per run
	enabled: false,
	fn: {},             // external function ids, keyed by export name
}
// session id (as a string key) -> array of key-down events this frame: {scancode, char}
global.remote_key_events = {}

/**
 * loads the DLL and switches Steam to per-guest input. Safe to call before Steam is up -- it just waits.
 */
function remote_play_input_init() {
	if (global.rpi.attempted || !steam_initialised()) {
		return
	}
	global.rpi.attempted = true

	// Windows only: external_define is Windows-only, and so is the DLL
	if (os_type != os_windows) {
		return
	}
	var _path = working_directory + RPI_DLL_NAME
	if (!file_exists(_path)) {
		show_debug_message("remote_play_input: " + _path + " not found -- RPT guests will share the host's keyboard")
		return
	}

	try {
		var _fn = global.rpi.fn
		_fn.enable          = external_define(_path, "rpi_enable", dll_cdecl, ty_real, 0)
		_fn.disable         = external_define(_path, "rpi_disable", dll_cdecl, ty_real, 0)
		_fn.poll            = external_define(_path, "rpi_poll", dll_cdecl, ty_real, 0)
		_fn.event_type      = external_define(_path, "rpi_event_type", dll_cdecl, ty_real, 1, ty_real)
		_fn.event_session   = external_define(_path, "rpi_event_session", dll_cdecl, ty_real, 1, ty_real)
		_fn.event_scancode  = external_define(_path, "rpi_event_scancode", dll_cdecl, ty_real, 1, ty_real)
		_fn.event_char      = external_define(_path, "rpi_event_char", dll_cdecl, ty_real, 1, ty_real)
		_fn.session_name    = external_define(_path, "rpi_session_name", dll_cdecl, ty_string, 1, ty_real)

		global.rpi.enabled = external_call(_fn.enable) == 1
		show_debug_message("remote_play_input: direct input " + (global.rpi.enabled ? "enabled" : "unavailable"))
	} catch (_err) {
		show_debug_message("remote_play_input: failed to load " + _path + ": " + string(_err))
		global.rpi.enabled = false
	}
}

/**
 * called once per frame (Begin Step): collects this frame's remote key presses, grouped by session
 */
function remote_play_input_update() {
	remote_play_input_init()

	global.remote_key_events = {}
	if (!global.rpi.enabled) {
		return
	}

	var _fn = global.rpi.fn
	var _count = external_call(_fn.poll)
	for (var _i = 0; _i < _count; _i++) {
		if (external_call(_fn.event_type, _i) != RPI_INPUT_KEY_DOWN) {
			continue
		}
		var _key = string(external_call(_fn.event_session, _i))
		var _list = global.remote_key_events[$ _key]
		if (is_undefined(_list)) {
			_list = []
			global.remote_key_events[$ _key] = _list
		}
		array_push(_list, {
			scancode: external_call(_fn.event_scancode, _i),
			char: external_call(_fn.event_char, _i),
		})
	}
}

/**
 * gives the guests' keyboards back to Steam's default (merged into the host's). Called on game end.
 */
function remote_play_input_shutdown() {
	if (global.rpi.enabled) {
		external_call(global.rpi.fn.disable)
		global.rpi.enabled = false
	}
}

/**
 * @param {Real} _session_id
 * @returns {Real}
 */
function remote_device_from_session(_session_id) {
	return -2 - _session_id
}

/**
 * @param {Real} _device
 * @returns {Bool}
 */
function device_is_remote(_device) {
	return _device <= -2
}

/**
 * @param {Real} _device
 * @returns {Real}
 */
function device_remote_session(_device) {
	return -2 - _device
}

/**
 * @param {Real} _device -- a remote device (see remote_device_from_session)
 * @returns {Array<Struct>} this frame's key-down events for that guest, oldest first: {scancode, char}
 */
function remote_key_events_for(_device) {
	return global.remote_key_events[$ string(device_remote_session(_device))] ?? []
}

/**
 * @returns {Array<Real>} session ids of every guest who pressed any key this frame
 */
function remote_sessions_with_key_presses() {
	var _keys = variable_struct_get_names(global.remote_key_events)
	var _sessions = []
	for (var _i = 0; _i < array_length(_keys); _i++) {
		array_push(_sessions, real(_keys[_i]))
	}
	return _sessions
}

/**
 * @param {Real} _device
 * @param {Array<Real>} _scancodes -- any of these counts
 * @returns {Bool}
 */
function remote_key_pressed(_device, _scancodes) {
	var _events = remote_key_events_for(_device)
	for (var _i = 0; _i < array_length(_events); _i++) {
		if (array_contains(_scancodes, _events[_i].scancode)) {
			return true
		}
	}
	return false
}

/**
 * the digit a key event types, from either the number row or the keypad (keypad works with Num Lock off too)
 * @param {Struct} _event -- {scancode, char}
 * @returns {String} "0"-"9", or "" if the key isn't a digit
 */
function remote_event_digit(_event) {
	var _sc = _event.scancode
	if (_sc >= RPI_SCANCODE_1 && _sc <= RPI_SCANCODE_0) {
		return string((_sc - RPI_SCANCODE_1 + 1) mod 10)
	}
	if (_sc >= RPI_SCANCODE_KEYPAD_1 && _sc <= RPI_SCANCODE_KEYPAD_0) {
		return string((_sc - RPI_SCANCODE_KEYPAD_1 + 1) mod 10)
	}
	return ""
}

/**
 * @param {Real} _device -- a remote device
 * @returns {String} what to call this guest on screen
 */
function remote_device_display_name(_device) {
	var _name = global.rpi.enabled ? external_call(global.rpi.fn.session_name, device_remote_session(_device)) : ""
	return _name == "" ? "Remote Player" : _name
}
