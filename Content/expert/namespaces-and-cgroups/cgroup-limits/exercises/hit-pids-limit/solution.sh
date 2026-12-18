set -euo pipefail
perl -e 'my @k; for (1..200) { my $p = fork(); if (!defined $p) { last } if (!$p) { sleep 60; exit } push @k, $p } kill "KILL", @k; waitpid($_, 0) for @k'
awk '$1 == "max" { print $2 }' /sys/fs/cgroup/pids.events > /home/learner/lessons/cgroup-limits/pids-max-events.txt
