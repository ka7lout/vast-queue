#!/bin/bash
# runs jobs one after another on ONE box: queue.sh <jobs.txt>   (line: <name> <release base url>)
# each release has SHA256 (list of its files) + tars that unpack into a folder holding job.sh; job.sh writes out/ and prints JOB_OK
W=/workspace; K=$W/vastq; export PATH=$W/node/bin:$PATH KIT=$K; Q=${1:-$W/jobs.txt}
while read -r name url; do [ -z "$name" ] || [ "${name:0:1}" = "#" ] && continue
  J=$W/jobs/$name; mkdir -p $J; cd $J; echo "$(date +%T) JOB $name start" | tee -a $W/queue.log
  if [ ! -f .unpacked ]; then
    curl -fsSL --retry 8 --connect-timeout 20 -o SHA256 $url/SHA256 || { echo "$(date +%T) JOB $name NO_MANIFEST" | tee -a $W/queue.log; continue; }
    for f in $(awk '{print $2}' SHA256); do [ -f $f ] && sha256sum -c --status <(grep " $f\$" SHA256) && continue
      for k in 1 2 3 4 5 6; do curl -fsSL --retry 5 --connect-timeout 20 -o $f $url/$f && break; sleep 5; done & done; wait
    sha256sum -c SHA256 || { echo "$(date +%T) JOB $name BAD_BUNDLE" | tee -a $W/queue.log; continue; }
    for f in $(awk '{print $2}' SHA256 | grep '\.tar$'); do tar -xf $f && rm -f $f; done; touch .unpacked; fi
  bash job.sh > job.log 2>&1 < /dev/null; tail -3 job.log
  grep -q JOB_OK job.log && echo "$(date +%T) JOB $name OK" | tee -a $W/queue.log || echo "$(date +%T) JOB $name FAILED (see $J/job.log)" | tee -a $W/queue.log
done < $Q; echo "$(date +%T) QUEUE_DONE" | tee -a $W/queue.log
