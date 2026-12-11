#!/bin/sh
# Prints a warning if any Caps Lock LED is on, nothing otherwise
if cat /sys/class/leds/*::capslock/brightness 2>/dev/null | grep -q 1; then
    echo "CAPS LOCK ON"
fi
