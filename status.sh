#!/bin/zsh
# usage: status.sh <host> <port>   setup progress, queue log, live render status of the running job
S=(ssh -i ~/.ssh/c13_vast -o IdentitiesOnly=yes -o UserKnownHostsFile=/tmp/vast_known -o LogLevel=ERROR -p $2 root@$1)
$S 'tail -3 /workspace/setup.log 2>/dev/null; echo ---; cat /workspace/queue.log 2>/dev/null; echo ---; for s in /workspace/jobs/*/out/status.json; do [ -f $s ] && echo "$s $(cat $s)"; done; uptime'
