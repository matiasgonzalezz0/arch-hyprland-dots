#!/usr/bin/env bash

# Keyboard layout helper that works with any keyboard (no device name needed).
#   SwitchKeyboardLayout.sh        -> switch every keyboard to the next layout, notify, cache it
#   SwitchKeyboardLayout.sh --get  -> print the current layout of the main keyboard

get_layout() {
	local _kbd_layout
	_kbd_layout=$(hyprctl devices -j | jq -r '.keyboards[] | select(.main) | .active_keymap' | head -n 1 | cut -c 1-2)
	echo "${_kbd_layout^^}"
}

if [ "$1" = "--get" ]; then
	get_layout
	exit 0
fi

hyprctl switchxkblayout all next

_kbd_layout=$(get_layout)

notify-send -h int:transient:1 --expire-time=1000 'Keyboard Layout' "Changed to $_kbd_layout" --icon=preferences-desktop-keyboard
echo "$_kbd_layout" > ~/.cache/kbd_layout
