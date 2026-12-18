#!/bin/bash
# Entrypoint of the peer container used by networking lessons: an SSH server, a small website
# (nginx, writing real access logs) and a DNS server for the course.test zone (dnsmasq).
set -e
mkdir -p /run/sshd /var/log/nginx
/usr/sbin/sshd
nginx -c /etc/linuxcourse/peer/nginx.conf
ip=$(hostname -i | awk '{print $1}')
sed "s/PEER_IP_PLACEHOLDER/$ip/g" /etc/linuxcourse/peer/dnsmasq.conf > /run/dnsmasq-peer.conf
dnsmasq --conf-file=/run/dnsmasq-peer.conf
exec sleep infinity
