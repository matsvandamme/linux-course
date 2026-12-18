set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
eval "$(apt-config shell lists APT::Periodic::Update-Package-Lists uu APT::Periodic::Unattended-Upgrade enable APT::Periodic::Enable 2>/dev/null)"
lists=${lists:-}; uu=${uu:-}; enable=${enable:-}
[ -n "$lists$uu" ] || fail "apt-config dump shows no APT::Periodic::Update-Package-Lists or Unattended-Upgrade setting yet."
[ "$lists" = 1 ] || fail "APT::Periodic::Update-Package-Lists is \"${lists}\"; it should be \"1\" (refresh the package lists daily)."
[ "$uu" = 1 ] || fail "APT::Periodic::Unattended-Upgrade is \"${uu}\"; it should be \"1\"."
[ "$enable" = 0 ] && fail "Both settings are right, but APT::Periodic::Enable is still \"0\", which switches the daily job off. Find which file sets it with grep -r Periodic /etc/apt/apt.conf.d."
pass "apt-config shows daily list updates and unattended upgrades, and nothing switches the daily job off."
