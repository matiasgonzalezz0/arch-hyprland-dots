#!/usr/bin/env bash
# Read the current selection with Piper.
#
# Voice files must be stored here:
#   ~/.local/share/piper/voices/en_US-hfc_female-medium.onnx
#   ~/.local/share/piper/voices/en_US-hfc_female-medium.onnx.json
#
# SpeakSelection.sh         speak the highlighted text (or stop if already speaking)
# SpeakSelection.sh --stop  stop playback

set -euo pipefail

VOICE_DIR="$HOME/.local/share/piper/voices"
VOICE="$VOICE_DIR/en_US-hfc_female-medium.onnx"
VOICE_CONFIG="$VOICE_DIR/en_US-hfc_female-medium.onnx.json"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
PIDFILE="$RUNTIME_DIR/hypr-speak-selection.pid"
LOCKFILE="$RUNTIME_DIR/hypr-speak-selection.lock"

notify() {
	notify-send -a "Speak selection" --expire-time=2500 "$1" "${2:-}"
}

speaking_pid() {
	local _pid
	[[ -f "$PIDFILE" ]] || return 1
	_pid=$(<"$PIDFILE")
	[[ -n "$_pid" ]] || return 1
	kill -0 "$_pid" 2>/dev/null || return 1
	printf '%s\n' "$_pid"
}

stop_speech() {
	local _pid
	if _pid=$(speaking_pid); then
		kill -TERM -- "-$_pid" 2>/dev/null || kill -TERM "$_pid" 2>/dev/null || true
		for _ in 1 2 3 4 5 6 7 8 9 10; do
			kill -0 "$_pid" 2>/dev/null || break
			sleep 0.05
		done
		kill -KILL -- "-$_pid" 2>/dev/null || true
	fi
	rm -f "$PIDFILE"
}

get_text() {
	local _text=""
	_text=$(wl-paste --primary --no-newline 2>/dev/null || true)
	if [[ -z "${_text//[[:space:]]/}" ]]; then
		_text=$(wl-paste --no-newline 2>/dev/null || true)
	fi
	printf '%s' "$_text"
}

exec 9>"$LOCKFILE"
flock 9

if [[ "${1:-}" == "--stop" ]]; then
	stop_speech
	exit 0
fi

if speaking_pid >/dev/null; then
	stop_speech
	exit 0
fi

if [[ ! -f "$VOICE" || ! -f "$VOICE_CONFIG" ]]; then
	notify "Voice files missing" "Store them in ~/.local/share/piper/voices/:
en_US-hfc_female-medium.onnx
en_US-hfc_female-medium.onnx.json"
	exit 1
fi

_text=$(get_text)
if [[ -z "${_text//[[:space:]]/}" ]]; then
	notify "Nothing to speak" "Highlight some text first"
	exit 0
fi

# New session so stop can kill piper-tts and its ffplay child together.
# Close the lock fd in the child so a later shortcut press can stop playback.
setsid bash -c '
	echo $$ >"$1"
	trap "rm -f \"$1\"" EXIT INT TERM
	printf "%s\n" "$2" | piper-tts -m "$3" -c "$4"
' _ "$PIDFILE" "$_text" "$VOICE" "$VOICE_CONFIG" >/dev/null 2>&1 9>&- &
echo $! >"$PIDFILE"
