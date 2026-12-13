#!/system/bin/sh
# Called by the recovery before it decrypts. Wait, for a limited time, until
# KeyMint runs with the installed ROM's version and Weaver is up. Always let the
# decryption go on: a ROM without Weaver uses Gatekeeper.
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
