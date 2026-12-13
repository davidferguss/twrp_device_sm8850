#!/system/bin/sh
# Link the first CPU thermal zone to a fixed path: its number depends on the ROM.
# cpu-hw-trip-* are limits, not sensors, so match only the numbered zones.
for z in /sys/class/thermal/thermal_zone*; do
    case "$(cat "$z/type" 2>/dev/null)" in
        cpu-[0-9]*|cpuss-[0-9]*)
            ln -sf "$z/temp" /dev/myron_cpu_temp
            exit 0
            ;;
    esac
done
exit 0
