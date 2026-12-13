#!/system/bin/sh
# Touch normally comes from the installed ROM's modules. If the ROM has none (for
# example after a failed flash that left super empty), try the copies from stock
# HyperOS in the ramdisk. The kernel rejects them if they do not fit.
[ -e /sys/class/touch/touch_dev ] && exit 0
for m in panel_event_notifier gh_irq_lend xiaomi_touch focaltech_touch_3683; do
    grep -q "^$m " /proc/modules && continue
    insmod "/vendor/lib/modules/$m.ko" 2>/dev/null && \
        echo "myron-touch-fallback: loaded $m from the ramdisk" >> /tmp/recovery.log
done
exit 0
