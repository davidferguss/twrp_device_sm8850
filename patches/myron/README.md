# Myron patches

This folder only holds the recovery source overrides and incremental patches
for the Redmi K90 Pro Max / POCO F8 Ultra (`myron`).

## Contents

### bootable_recovery

USB, MTP and sideload:

- `mtp_composite.patch`: uses a myron-only `twrp_mtp_adb` configfs
  composition, so ADB stays online while MTP is enabled.
- `mtp_autostart_after_decrypt.patch`: starts MTP once after a successful
  decryption. With an unencrypted Data it starts on the home screen. It does
  not change the switch saved by the user.
- `usb_drive_pauses_mtp.patch`: mounts USB drives as soon as they are
  connected, and stops MTP while a drive is in use.
- `usb_events_read_all_at_once.patch`: reads every waiting kernel event at
  once, so USB drives appear without delay.
- `no_empty_folder_next_to_usb_drive.patch`: does not leave an empty folder
  next to a mounted USB drive.
- `sideload_usb_and_single_install.patch`: the command line sideload stops
  MTP first, gives the USB back to MTP when it ends, and installs the zip only
  once.

Fastbootd:

- `fastbootd_ui.patch`: the reboot menu shows Fastbootd clearly, and a device
  script writes and checks the BCB request.
- `fastbootd_usb_after_unmapping_super.patch`: switches the USB to fastboot
  only after super has been unmapped, because fastbootd cannot open a logical
  partition that is still mapped. Before changing the USB mode, it waits for
  adbd and fastbootd to end, so a daemon that is still closing does not switch
  off the new mode.
- `fastbootd_usb_startup_args.patch`: when the recovery starts in fastbootd
  mode, it no longer sets the USB to fastboot early; this now happens once
  super is free.

Data, updates and backups:

- `format_data_guard_ui.patch`: splits the Virtual A/B status check and the
  actual Format Data into two GUI steps, with protection for the `none`,
  `merging` and confirm-again states.
- `update_needs_permanent_data.patch`: refuses to install an A/B ROM while the
  changes in /data would not be kept, and runs sync after the installation.
- `check_digests_default.patch` and `check_digests_ors.patch`: check the
  digest of a backup before restoring it, by default and from OpenRecoveryScript.
- `mount_again_rw_when_busy.patch`: when a read-only mount fails with EBUSY
  because the partition is already mounted read-write elsewhere (persist,
  used by Gatekeeper), it mounts it again read-write, so the recovery can read
  persist.

Touch:

- `touch_scale_old_skyline_kernels.patch`: the FocalTech driver of the first
  Skyline kernels for myron announces 100 units per pixel but reports 16, so
  every touch ended in the top left corner. The recovery detects it and scales
  the touches.

### build_make

- `keep_recovery_odm.patch`: keeps the recovery's own `/odm` when the root
  files are copied into the recovery ramdisk.

### system_extras

- `accept_identical_fscrypt_policy.patch`: accepts an existing directory when
  its fscrypt policy is byte for byte identical (with any ROM).

### system_vold

- `never_disable_data_checkpoint.patch`: in recovery, /data is always mounted
  in the normal way. With `checkpoint=disable`, whatever is written is lost
  after a reboot, including the snapshots of an A/B update.

### Other files

- `files/.../splash.xml` and `splashkoi.png`: myron's own koi splash screen.
- `source-files.map`: maps myron's init files into the recovery source tree,
  so files with the same name from upstream do not overwrite them during the
  build.

`device/xiaomi/myron` provides the WLAN module selection, DHCP, the FBE boot
chain, USB role recovery, F2FS, temperature reading, EvoX time recovery and
the format guard scripts.

## Isolation rules

- Do not copy `Decrypt.cpp`, `KeyStorage.cpp`, Weaver, KeyMint environment
  overrides or boot scripts from Neo8 or Nezha.
- Myron keeps the QTI KeyMint + NXP StrongBox/Weaver path.
- EvoX compatibility must not be extended to other systems, and must never
  write back or upgrade encryption keys.
- Format Data must not wait for the BootControl service on the recovery main
  thread without a timeout.
- Myron's own GUI, MTP, Fastbootd and splash changes must not go into the
  common patch set.
