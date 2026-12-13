#!/system/bin/sh
# Link the first CPU thermal zone to a fixed path: its number depends on the ROM.
for z in /sys/class/thermal/thermal_zone*; do
    case "$(cat "$z/type" 2>/dev/null)" in
        cpu-*|cpuss-*|cpullc-*)
            ln -sf "$z/temp" /dev/myron_cpu_temp
            exit 0
            ;;
    esac
done
exit 0
