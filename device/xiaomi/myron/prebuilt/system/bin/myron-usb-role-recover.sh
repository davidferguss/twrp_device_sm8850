#!/system/bin/sh

[ "$(getprop ro.twrp.fastbootd 2>/dev/null)" = 1 ] && exit 0

LOG=/tmp/myron-usb-role-recover.log
UDC=/config/usb_gadget/g1/UDC
MODE=/sys/bus/platform/devices/a600000.ssusb/mode
ROLE=/sys/class/usb_role/a600000.ssusb-role-switch/role

find_role_path() {
    if [ -r "$ROLE" ]; then
        return 0
    fi
    for candidate in /sys/class/usb_role/*/role; do
        if [ -r "$candidate" ]; then
            ROLE="$candidate"
            return 0
        fi
    done
    return 1
}

log_line() {
    message="$(date '+%Y-%m-%d %H:%M:%S') $*"
    echo "$message" >> "$LOG"
    echo "myron-usb-role-recover: $*" > /dev/kmsg 2>/dev/null || true
}

udc_state() {
    if [ -n "$controller" ] && [ -r "/sys/class/udc/$controller/state" ]; then
        cat "/sys/class/udc/$controller/state" 2>/dev/null
    else
        echo unknown
    fi
}

# Recovery binds the gadget by itself while it starts MTP. Doing it here at the
# same time makes both fail, and MTP stays off.
wait_for_mtp_switch() {
    wait_count=0
    while [ "$(getprop twrp.usb.mtp_switching)" = 1 ] && [ "$wait_count" -lt 20 ]; do
        wait_count=$((wait_count + 1))
        sleep 1
    done
    [ "$wait_count" = 0 ] || sleep 2
}

rebind_current_composite() {
    log_line "rebinding existing $config composite on $controller"
    if [ -w "$UDC" ]; then
        echo none > "$UDC" 2>/dev/null
    fi
    if [ -w "$MODE" ]; then
        echo peripheral > "$MODE" 2>/dev/null
    fi
    sleep 1
    if [ -n "$controller" ] && [ -w "$UDC" ]; then
        echo "$controller" > "$UDC" 2>/dev/null
    fi

    wait_count=0
    while [ "$wait_count" -lt 4 ]; do
        state=$(udc_state)
        if [ "$state" = configured ]; then
            log_line "existing composite configured successfully"
            return 0
        fi
        wait_count=$((wait_count + 1))
        sleep 1
    done
    return 1
}

restore_adb_only() {
    log_line "composite did not configure; rebuilding the init-managed adb gadget"
    setprop sys.usb.config none
    sleep 1
    if [ -w "$MODE" ]; then
        echo peripheral > "$MODE" 2>/dev/null
    fi
    setprop sys.usb.config adb

    wait_count=0
    while [ "$wait_count" -lt 8 ]; do
        state=$(udc_state)
        if [ "$state" = configured ]; then
            log_line "adb gadget configured successfully"
            return 0
        fi
        wait_count=$((wait_count + 1))
        sleep 1
    done
    log_line "adb fallback ended with UDC state $(udc_state)"
}

# init.recovery.usb.rc forces the device role, as the gadget needs it to start.
# Without a cable the port then stays in that role and does not see a USB drive.
# Release it: the port sets the role again as soon as something is connected.
nothing_connected() {
    [ -d /sys/class/typec/port0 ] || return 1
    [ -e /sys/class/typec/port0/port0-partner ] && return 1
    for online in /sys/class/power_supply/usb/online /sys/class/power_supply/ucsi-source-psy*/online; do
        case "$(cat "$online" 2>/dev/null)" in ''|0) ;; *) return 1 ;; esac
    done
    return 0
}

seen_host=0
seen_none=0
alone=0
setprop twrp.usb.host_active 0
log_line "monitor started"

while true; do
    if [ "$(getprop ro.twrp.fastbootd 2>/dev/null)" = 1 ]; then
        exit 0
    fi

    if ! find_role_path; then
        sleep 1
        continue
    fi

    role=$(cat "$ROLE" 2>/dev/null)
    case "$role" in
        host)
            setprop twrp.usb.host_active 1
            if [ -w "$UDC" ]; then
                bound_controller=$(cat "$UDC" 2>/dev/null)
                if [ -n "$bound_controller" ] && [ "$bound_controller" != none ]; then
                    echo none > "$UDC" 2>/dev/null
                fi
            fi
            if [ "$seen_host" != 1 ]; then
                log_line "USB role entered host mode"
            fi
            seen_host=1
            seen_none=0
            alone=0
            ;;
        none)
            alone=0
            seen_none=1
            ;;
        device|peripheral)
            if nothing_connected; then
                alone=$((alone + 1))
                if [ "$alone" -ge 12 ]; then
                    alone=0
                    echo idle > "$MODE" 2>/dev/null
                    log_line "nothing connected: released the device role, now $(cat "$MODE" 2>/dev/null)"
                fi
                sleep 0.25
                continue
            fi
            alone=0
            if [ "$seen_host" = 1 ]; then
                sleep 2
                wait_for_mtp_switch
                role=$(cat "$ROLE" 2>/dev/null)
                if [ "$role" != device ] && [ "$role" != peripheral ]; then
                    sleep 1
                    continue
                fi

                setprop twrp.usb.host_active 0
                controller=$(getprop sys.usb.controller)
                if [ -z "$controller" ]; then
                    controller=$(getprop ro.boot.usbcontroller)
                fi
                config=$(getprop sys.usb.config)
                state=$(udc_state)

                if [ "$state" = configured ]; then
                    log_line "device mode already configured ($config)"
                    seen_host=0
                    sleep 1
                    continue
                fi

                case "$config" in
                    adb|mtp|mtp,adb|twrp_mtp_adb)
                        if ! rebind_current_composite; then
                            restore_adb_only
                        fi
                        ;;
                    *)
                        log_line "leaving USB config $config unchanged"
                        ;;
                esac
                seen_host=0
                seen_none=0
            elif [ "$seen_none" = 1 ]; then
                # The cable came back. Bind again only if the computer does not see
                # the phone; with a charger it never does, so keep MTP as it is.
                seen_none=0
                sleep 3
                wait_for_mtp_switch
                controller=$(getprop sys.usb.controller)
                [ -n "$controller" ] || controller=$(getprop ro.boot.usbcontroller)
                config=$(getprop sys.usb.config)
                case "$config" in
                    adb|mtp|mtp,adb|twrp_mtp_adb)
                        if [ "$(cat "$ROLE" 2>/dev/null)" = device ] && [ "$(udc_state)" != configured ]; then
                            rebind_current_composite || log_line "not configured after the cable came back"
                        fi
                        ;;
                esac
            else
                setprop twrp.usb.host_active 0
            fi
            ;;
    esac
    sleep 0.25
done
