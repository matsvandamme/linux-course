#!/bin/bash
# Entrypoint of the systemd lab (docs/ARCHITECTURE.md §8). Under cgroup v2 Docker mounts the
# container's cgroup tree read-only; systemd must write to it, so remount it read-write (this is
# what the lab's CAP_SYS_ADMIN is for), then hand PID 1 to systemd.
set -e
mount -o remount,rw /sys/fs/cgroup
exec /sbin/init
