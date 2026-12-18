#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '


# BEGIN opam configuration
# This is useful if you're using opam as it adds:
#   - the correct directories to the PATH
#   - auto-completion for the opam binary
# This section can be safely removed at any time if needed.
test -r '/home/lado/.opam/opam-init/init.sh' && . '/home/lado/.opam/opam-init/init.sh' > /dev/null 2> /dev/null || true
# END opam configuration
eval $(opam env)


# --- GTU MICM VPN ---
micm() {
    sudo swanctl --load-all --noprompt > /dev/null
    if sudo swanctl --initiate --child fortigate-child; then
        vip=$(ip -4 -o addr show scope global | awk '$4 ~ /^172\.16\.0\./ {sub(/\/.*/,"",$4); print $4; exit}')
        ssh -b "${vip}" besom@10.60.100.100
        sudo swanctl --terminate --ike fortigate
    else
        echo "VPN connection failed"
    fi
}

micm_logs() {
    vip=$(ip -4 -o addr show scope global | awk '$4 ~ /^172\.16\.0\./ {sub(/\/.*/,"",$4); print $4; exit}')
    rsync -avz --progress -e "ssh -b ${vip}" besom@10.60.100.100:'~/EngageNet/logs/*.log' ~/Downloads/
}

# Created by `pipx` on 2026-07-30 17:03:10
export PATH="$PATH:/home/lado/.local/bin"

# --- Bluetooth Functions ---
bt_radio_on() {
    sudo rfkill unblock bluetooth
    sudo systemctl start bluetooth
    sleep 1
}

bt_radio_off() {
    echo "Turning Bluetooth radio OFF (disconnects everything)..."
    sudo systemctl stop bluetooth
    sudo rfkill block bluetooth
}

# Full reset - use when a device refuses to connect
bt_reset() {
    echo "Resetting Bluetooth..."
    sudo systemctl stop bluetooth 2>/dev/null
    sudo rfkill block bluetooth
    sleep 1
    bt_radio_on
}

# --- Devices ---
EARBUDS_MAC="3C:B0:ED:AF:08:B2"
CONTROLLER_MAC="A0:FA:9C:D3:8F:4B"
GF_EARBUDS_MAC="C4:A9:B8:DE:6A:4B"
SPEAKER_SINK="alsa_output.pci-0000_04_00.6.HiFi__Speaker__sink"

# Mute laptop speaker while ANY earbuds are connected; unmute when none are.
# Deliberately ignores the controller.
_speaker_auto() {
    if bluetoothctl devices Connected | grep -qE "$EARBUDS_MAC|$GF_EARBUDS_MAC"; then
        pactl set-sink-mute "$SPEAKER_SINK" 1
        echo "Earbuds connected -> laptop speaker muted."
    else
        pactl set-sink-mute "$SPEAKER_SINK" 0
        echo "No earbuds -> laptop speaker unmuted."
    fi
}

_bt_connect() {
    local mac="$1" name="$2"
    if bluetoothctl devices Connected | grep -q "$mac"; then
        echo "$name already connected."
        return 0
    fi
    echo "Connecting to $name..."
    bluetoothctl connect "$mac" > /dev/null 2>&1
    sleep 2
    bluetoothctl devices Connected | grep -q "$mac" \
        && echo "$name connected." \
        || echo "$name FAILED - try again or run bt_reset."
}

controller_on() {
    systemctl is-active --quiet bluetooth || bt_radio_on
    echo "Connecting to DualSense Wireless Controller..."
    bluetoothctl connect "$CONTROLLER_MAC"
}

controller_off() {
    echo "Disconnecting DualSense..."
    bluetoothctl disconnect "$CONTROLLER_MAC" > /dev/null 2>&1
    sleep 1
    if [ -z "$(bluetoothctl devices Connected)" ]; then
        echo "Nothing else connected - turning radio off."
        bt_radio_off
    else
        echo "Still connected, leaving radio on:"
        bluetoothctl devices Connected
    fi
}

ear_on() {
    systemctl is-active --quiet bluetooth || bt_radio_on
    _bt_connect "$EARBUDS_MAC" "Nothing Ear (a)"
    _speaker_auto
}

ear_off() {
    echo "Disconnecting Nothing Ear (a)..."
    bluetoothctl disconnect "$EARBUDS_MAC" > /dev/null 2>&1
    sleep 1
    _speaker_auto
    if [ -z "$(bluetoothctl devices Connected)" ]; then
        echo "Nothing else connected - turning radio off."
        bt_radio_off
    else
        echo "Still connected, leaving radio on:"
        bluetoothctl devices Connected
    fi
}

gf_ear_on() {
    systemctl is-active --quiet bluetooth || bt_radio_on
    _bt_connect "$GF_EARBUDS_MAC" "JBL Vibe Beam 2"
    _speaker_auto
}

gf_ear_off() {
    echo "Disconnecting JBL Vibe Beam 2..."
    bluetoothctl disconnect "$GF_EARBUDS_MAC" > /dev/null 2>&1
    sleep 1
    _speaker_auto
    [ -z "$(bluetoothctl devices Connected)" ] && bt_radio_off
}

ear_both_on() {
    systemctl is-active --quiet bluetooth || bt_radio_on
    _bt_connect "$EARBUDS_MAC"    "Nothing Ear (a)"
    _bt_connect "$GF_EARBUDS_MAC" "JBL Vibe Beam 2"
    pactl set-default-sink combine_all_sinks
    _speaker_auto
    bluetoothctl devices Connected
}

ear_both_off() {
    bluetoothctl disconnect "$EARBUDS_MAC"    > /dev/null 2>&1
    bluetoothctl disconnect "$GF_EARBUDS_MAC" > /dev/null 2>&1
    sleep 1
    _speaker_auto
    [ -z "$(bluetoothctl devices Connected)" ] && bt_radio_off
    echo "Both disconnected."
}

bt_status() {
    bluetoothctl devices Connected
}

audio_reset() {
    pactl set-default-sink "$SPEAKER_SINK"
    pactl set-sink-mute "$SPEAKER_SINK" 0
    echo "Default sink -> laptop speaker, unmuted."
    wpctl status | grep -A8 "Sinks:"
}

airplane() {
    case "$1" in
        on)  rfkill block all ;;
        off) rfkill unblock all ;;
        "")  ;;
        *)   echo "usage: airplane [on|off]"; return 1 ;;
    esac
    rfkill list
}

# TeX helper
tex() {
    local texfile="$1"
    if [ -z "$texfile" ]; then
        echo "Usage: tex <file.tex>"
        return 1
    fi
    local base="${texfile%.tex}"

    (
	rm -f "${base}.pdf"
	latexmk -pdf -pvc -interaction=nonstopmode -synctex=1 "$texfile" \
            > "/tmp/${base##*/}_latexmk.log" 2>&1 &
        local latexmk_pid=$!

        # wait until the pdf exists AND its size has stopped changing,
        # so we don't open a half-written file on the first compile
        local prev_size=-1
        local size=0
        while true; do
            if [ -f "${base}.pdf" ]; then
                size=$(stat -c%s "${base}.pdf" 2>/dev/null)
                if [ "$size" -gt 0 ] && [ "$size" = "$prev_size" ]; then
                    break
                fi
                prev_size=$size
            fi
            sleep 0.5
        done

        okular "${base}.pdf" > /dev/null 2>&1

        # okular closed -> stop latexmk and clean up build artifacts
        kill "$latexmk_pid" 2>/dev/null
        latexmk -c "$texfile" > /dev/null 2>&1
        rm -f "${base}.log" "${base}.aux" "${base}.out" \
              "${base}.fls" "${base}.fdb_latexmk" "${base}.synctex.gz"
    ) &
    disown

    echo "tex: compiling $texfile in background, opening Okular once the first build finishes..."
}


open() {
    if [ $# -eq 0 ]; then
        xdg-open . >/dev/null 2>&1 &
    else
        for f in "$@"; do
            xdg-open "$f" >/dev/null 2>&1 &
        done
    fi
    disown -a 2>/dev/null
}

croissant_update() {
    local v="$1"
    [ -z "$v" ] && { echo "usage: croissant_update 0.17.0"; return 1; }
    cd ~/AppFiles/EnCroissant || return 1
    curl -L -o EnCroissant.AppImage "https://github.com/franciscoBSalgueiro/en-croissant/releases/download/v${v}/en-croissant_${v}_amd64.AppImage" && chmod +x EnCroissant.AppImage
}

pptx_to_pdf() {
    if [ $# -eq 0 ]; then
        echo "Usage: pptx_to_pdf <file.pptx> [more_files.pptx...]"
        return 1
    fi

    for file in "$@"; do
        if [ -f "$file" ]; then
            soffice --headless --convert-to pdf "$file" --outdir "$(dirname "$file")"
        else
            echo "File not found: $file"
        fi
    done
}

tz() {
    local current target
    current=$(timedatectl show -p Timezone --value)
    case "$1" in
        tbilisi|ge) target="Asia/Tbilisi" ;;
        berlin|de)  target="Europe/Berlin" ;;
        "")  # no argument: toggle between the two
            if [ "$current" = "Europe/Berlin" ]; then
                target="Asia/Tbilisi"
            else
                target="Europe/Berlin"
            fi ;;
        *) echo "usage: tz [tbilisi|berlin]   (no argument = toggle)"; return 1 ;;
    esac
    sudo timedatectl set-timezone "$target" || return 1
    echo "Time zone: $target"
    date '+%a %d %b %Y  %H:%M %Z (UTC%:z)'
}
