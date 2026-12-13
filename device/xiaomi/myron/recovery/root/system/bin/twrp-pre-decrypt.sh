#!/system/bin/sh
# Called by the recovery before it decrypts. Wait, for a limited time, until
# KeyMint runs with the installed ROM's version and Weaver is up. Always let the
# decryption go on: a ROM without Weaver uses Gatekeeper.

# The services must run from recovery's own /vendor, not from the ROM's. Recovery
# has unmounted it by now; if something kept it busy, detach it. The first time
# only: later the user may have mounted it.
if [ "$(getprop twrp.myron.rom_vendor_released)" != "1" ]; then
    i=0
    while grep -q " /vendor " /proc/mounts && [ "$i" -lt 3 ]; do
        echo "twrp-pre-decrypt: ROM /vendor still mounted, unmounting" >> /tmp/recovery.log
        umount /vendor 2>/dev/null || umount -l /vendor
        i=$((i + 1))
    done
    setprop twrp.myron.rom_vendor_released 1
fi

# Gatekeeper (and other secure apps) keep files in persist. The recovery unmounts
# it while it reads the partition list; without it every PIN is refused.
if ! grep -q " /mnt/vendor/persist " /proc/mounts; then
    mkdir -p /mnt/vendor/persist
    mount -t ext4 -o noatime,nosuid,nodev,barrier=1 \
        /dev/block/bootdevice/by-name/persist /mnt/vendor/persist ||
        echo "twrp-pre-decrypt: persist not mounted" >> /tmp/recovery.log
fi

i=0
while [ "$i" -lt 450 ]; do
    [ "$(getprop twrp.myron.keymint_env_ready)" = "1" ] && \
        [ "$(getprop twrp.myron.weaver_ready)" = "1" ] && exit 0
    # The script that sets the properties has ended without setting them
    [ "$(getprop init.svc.myron-nxp-gate)" = "stopped" ] && break
    sleep 0.1
    i=$((i + 1))
done
echo "twrp-pre-decrypt: not ready, error='$(getprop twrp.myron.nxp_gate_error)'" >> /tmp/recovery.log
exit 0
