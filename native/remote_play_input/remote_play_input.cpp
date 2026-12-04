// remote_play_input.dll
//
// Thin wrapper over ISteamRemotePlay's "direct input" API (Steamworks SDK 1.62+), loaded from GML with
// external_define (see scripts/scr_remote_play_input). With direct input enabled, each Remote Play Together
// guest's keyboard/mouse arrives here tagged with their session id instead of being merged into the host's
// keyboard -- which is what lets every guest type their own answers.
//
// Steam itself is initialised by the Steamworks extension; this DLL only borrows the already-running
// steam_api64.dll in the same process, so it must not be called before steam_initialised() is true.
//
// Every export uses GameMaker's classic external calling convention: cdecl, doubles and C strings only.

#include <steam/steam_api.h>
#include <string>
#include <vector>

#define GMEXPORT extern "C" __declspec(dllexport)

static bool g_enabled = false;
static std::vector<RemotePlayInput_t> g_events;
static std::string g_string_result;

static bool event_index_valid(double _index) {
	return _index >= 0 && _index < static_cast<double>(g_events.size());
}

/// @returns 1 if direct input is now on, 0 if Steam/Remote Play isn't available (e.g. not launched through Steam)
GMEXPORT double rpi_enable() {
	ISteamRemotePlay* _rp = SteamRemotePlay();
	if (!_rp) {
		return 0;
	}
	g_enabled = _rp->BEnableRemotePlayTogetherDirectInput();
	return g_enabled ? 1 : 0;
}

/// hands guests' keyboard/mouse back to Steam's default behaviour (merged into the host's input)
GMEXPORT double rpi_disable() {
	ISteamRemotePlay* _rp = SteamRemotePlay();
	if (_rp && g_enabled) {
		_rp->DisableRemotePlayTogetherDirectInput();
	}
	g_enabled = false;
	g_events.clear();
	return 1;
}

/// drains every pending input event from Steam into this frame's buffer (replacing last frame's)
/// @returns the number of buffered events, read back with the rpi_event_* accessors
GMEXPORT double rpi_poll() {
	g_events.clear();
	ISteamRemotePlay* _rp = SteamRemotePlay();
	if (!_rp || !g_enabled) {
		return 0;
	}

	const uint32 _chunk = 64;
	RemotePlayInput_t _buffer[_chunk];
	uint32 _got = 0;
	do {
		_got = _rp->GetInput(_buffer, _chunk);
		g_events.insert(g_events.end(), _buffer, _buffer + _got);
	} while (_got == _chunk);

	return static_cast<double>(g_events.size());
}

/// @returns an ERemotePlayInputType (5 = key down, 6 = key up), or 0 for a bad index
GMEXPORT double rpi_event_type(double _index) {
	return event_index_valid(_index) ? static_cast<double>(g_events[static_cast<size_t>(_index)].m_eType) : 0;
}

GMEXPORT double rpi_event_session(double _index) {
	return event_index_valid(_index) ? static_cast<double>(g_events[static_cast<size_t>(_index)].m_unSessionID) : 0;
}

/// @returns the USB scancode for key events (see ERemotePlayScancode), 0 otherwise
GMEXPORT double rpi_event_scancode(double _index) {
	if (!event_index_valid(_index)) {
		return 0;
	}
	const RemotePlayInput_t& _ev = g_events[static_cast<size_t>(_index)];
	bool _is_key = _ev.m_eType == k_ERemotePlayInputKeyDown || _ev.m_eType == k_ERemotePlayInputKeyUp;
	return _is_key ? static_cast<double>(_ev.m_Key.m_eScancode) : 0;
}

/// @returns the UCS-4 character the key produced (0 for non-character keys like arrows)
GMEXPORT double rpi_event_char(double _index) {
	if (!event_index_valid(_index)) {
		return 0;
	}
	const RemotePlayInput_t& _ev = g_events[static_cast<size_t>(_index)];
	bool _is_key = _ev.m_eType == k_ERemotePlayInputKeyDown || _ev.m_eType == k_ERemotePlayInputKeyUp;
	return _is_key ? static_cast<double>(_ev.m_Key.m_unKeycode) : 0;
}

GMEXPORT double rpi_session_count() {
	ISteamRemotePlay* _rp = SteamRemotePlay();
	return _rp ? static_cast<double>(_rp->GetSessionCount()) : 0;
}

/// @returns the session id at that index, or 0 if out of range
GMEXPORT double rpi_session_id(double _index) {
	ISteamRemotePlay* _rp = SteamRemotePlay();
	return _rp ? static_cast<double>(_rp->GetSessionID(static_cast<int>(_index))) : 0;
}

/// @returns the guest's Steam persona name when Steam knows it, else their device's name, else ""
GMEXPORT const char* rpi_session_name(double _session_id) {
	g_string_result.clear();
	ISteamRemotePlay* _rp = SteamRemotePlay();
	if (!_rp) {
		return g_string_result.c_str();
	}
	RemotePlaySessionID_t _sid = static_cast<RemotePlaySessionID_t>(_session_id);

	CSteamID _steam_id = _rp->GetSessionSteamID(_sid);
	ISteamFriends* _friends = SteamFriends();
	if (_friends && _steam_id.IsValid()) {
		const char* _persona = _friends->GetFriendPersonaName(_steam_id);
		if (_persona && _persona[0] != '\0' && std::string(_persona) != "[unknown]") {
			g_string_result = _persona;
			return g_string_result.c_str();
		}
	}

	const char* _client = _rp->GetSessionClientName(_sid);
	if (_client) {
		g_string_result = _client;
	}
	return g_string_result.c_str();
}
