#!/bin/bash
# Puts the TWRP-Test repositories on the base these patches were written for:
# the classic UI (gui/) was removed from twrp-16.0 in October 2026.
cd "${1:-$PWD}" || exit 1
BASE=2026-08-01T00:00:00
for p in $(python3 -I -c "
import xml.etree.ElementTree as E
for x in E.parse('.repo/manifests/twrp-default.xml').getroot().iter('project'):
    if x.get('remote')=='twrp-16.0': print(x.get('path'))"); do
  [ -d $p ] || { echo "$p: no existe"; continue; }
  act=$(git -C $p log -1 --format=%ct); [ $act -le $(date -d $BASE +%s) ] && continue
  u=$(git -C $p config remote.twrp-16.0.url); 
  git -C $p fetch -q --filter=blob:none --shallow-since=2026-05-01 $u twrp-16.0 || { echo "$p: fallo fetch"; continue; }
  c=$(git -C $p rev-list -1 --before=$BASE FETCH_HEAD)
  for d in 30 120 400; do [ -n "$c" ] && break; git -C $p fetch -q --filter=blob:none --depth=$d $u twrp-16.0; c=$(git -C $p rev-list -1 --before=$BASE FETCH_HEAD); done
  [ -z "$c" ] && { echo "$p: sin commit anterior"; continue; }
  git -C $p reset -q --hard && git -C $p clean -qfd && git -C $p checkout -q --detach $c && git -C $p log -1 --format="$p %h %cs %s"
done
echo PIN_OK
