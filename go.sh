#!/bin/zsh
# usage: go.sh <ssh host> <port> <job> [job ...]     e.g. go.sh 1.2.3.4 41022 L02 L03 c16
# The creator rents the box and gives host/port. Nothing here rents, pays or destroys.
# First call on a box: installs everything once (setup.sh), then runs the jobs in the given order.
# Later calls on the SAME box: setup is skipped, the new jobs wait for the running queue (flock) and run after it.
H=$1; P=$2; shift 2; K=~/.ssh/c13_vast; D=${0:a:h}
S=(ssh -i $K -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/tmp/vast_known -o ConnectTimeout=15 -o ServerAliveInterval=20 -o LogLevel=ERROR -p $P root@$H)
for k in {1..30}; do $S true 2>/dev/null && break; sleep 5; done; $S 'nvidia-smi -L 2>/dev/null; nproc; free -g | sed -n 2p; df -h /workspace 2>/dev/null | tail -1 || df -h / | tail -1' || exit 1
J=""; for j in $@; do [ -f $D/jobs/$j ] || { echo "no job file jobs/$j"; exit 1; }; J+="$j $(cat $D/jobs/$j)\n"; done
Q=jobs_$(date +%H%M%S).txt; print -n $J | $S "mkdir -p /workspace && cat > /workspace/$Q"
$S "cd /workspace && curl -fsSL --retry 5 https://github.com/ka7lout/vast-queue/archive/refs/heads/main.tar.gz | tar -xz && rm -rf vastq && mv vast-queue-main vastq && chmod +x vastq/*.sh && \
  nohup bash -c 'flock /workspace/setup.lock /workspace/vastq/setup.sh >> /workspace/setup.log 2>&1 && flock /workspace/queue.lock /workspace/vastq/queue.sh /workspace/$Q >> /workspace/queuerun.log 2>&1' >/dev/null 2>&1 & echo STARTED $Q"
