# Linux Course image: Ubuntu 24.04 LTS (noble). See docs/ARCHITECTURE.md §3.
FROM ubuntu:24.04

LABEL com.linuxcourse.managed="true"

ARG DEBIAN_FRONTEND=noninteractive

# 1. Restore the documentation the minimized image strips (man pages, info, docs).
#    From 24.04, unminimize is its own package. It removes the dpkg path-excludes,
#    reinstalls packages whose docs were dropped and replaces the stub /usr/bin/man.
RUN apt-get update \
 && apt-get install -y --no-install-recommends unminimize \
 && yes | unminimize \
 && apt-get install -y --no-install-recommends man-db manpages manpages-dev info \
 && mandb -q

# 2. Tools the curriculum uses (docs/CURRICULUM.md), grouped by module.
#    postfix is preseeded as a local-only mail system.
RUN echo "postfix postfix/main_mailer_type select Local only" | debconf-set-selections \
 && echo "postfix postfix/mailname string linuxcourse" | debconf-set-selections \
 && apt-get install -y --no-install-recommends \
      bash-completion less nano vim vim-runtime tmux file tree bc lsb-release \
      psmisc procps sysstat htop lsof strace ltrace stress-ng fio \
      gawk jq zip unzip xz-utils zstd bzip2 pv bsdextrautils uuid-runtime inotify-tools \
      iproute2 iputils-ping iputils-tracepath traceroute mtr-tiny dnsutils netcat-openbsd socat \
      tcpdump ipcalc ethtool net-tools nmap curl wget ca-certificates openssl \
      openssh-client openssh-server rsync nginx dnsmasq postfix bsd-mailx \
      nftables ufw rsyslog logrotate cron at \
      shellcheck ncdu e2fsprogs xfsprogs dosfstools fdisk parted cpio busybox-static \
      initramfs-tools-core kmod pciutils usbutils lshw dmidecode smartmontools lm-sensors udev \
      libcap2-bin acl attr uidmap apparmor whois libpam-pwquality \
      build-essential gdb valgrind sudo locales tzdata gnupg tini \
      systemd systemd-sysv dbus \
 && systemctl disable nginx dnsmasq postfix ssh 2>/dev/null || true

# 3. Behave like a normal Ubuntu system: the official image's docker-clean hook deletes
#    downloaded .deb files after every dpkg run and `apt update`, which would break the
#    offline package lessons. Then pre-download what those lessons install and keep the
#    package lists (deliberately not cleaned: they are course material).
RUN rm -f /etc/apt/apt.conf.d/docker-clean \
 && apt-get install -y --download-only --no-install-recommends cowsay sl figlet fortune-mod

# 4. The learner account: UID 1000, bash, passwordless sudo, password "learner" (needed by
#    lessons on su, SSH password logins and PAM; the container is private to the learner).
#    The image's default "ubuntu" user (UID 1000 in 24.04 images) is removed first.
RUN (userdel -r ubuntu 2>/dev/null || true) \
 && useradd --create-home --uid 1000 --shell /bin/bash learner \
 && echo 'learner:learner' | chpasswd \
 && echo 'learner ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/learner \
 && chmod 0440 /etc/sudoers.d/learner \
 && visudo -c \
 && ssh-keygen -A

# 5. Course helper files (check helpers, lab entrypoints, peer configuration).
COPY rootfs/ /

ENV LANG=C.UTF-8
WORKDIR /home/learner
ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["sleep", "infinity"]
