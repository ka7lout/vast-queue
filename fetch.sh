#!/bin/zsh
# usage: fetch.sh <host> <port> [dest]   downloads every finished *_final.mp4 (+ .sha256) and re-checks the checksum here
D=${3:-$([ -d /Volumes/HARD1TB ] && echo /Volumes/HARD1TB/VAST_$(date +%F) || echo ~/ai_video_editor/projects/vast_out)}; mkdir -p $D
R="ssh -i $HOME/.ssh/c13_vast -o IdentitiesOnly=yes -o UserKnownHostsFile=/tmp/vast_known -o LogLevel=ERROR -p $2"
rsync -a --partial --progress -e "$R" --include='*/' --include='*_final.mp4' --include='*_final.sha256' --exclude='*' --prune-empty-dirs root@$1:/workspace/jobs/ $D/
for s in $D/*/out/*_final.sha256(N); do (cd ${s:h} && shasum -a 256 -c ${s:t}) || echo "BAD $s"; done; echo "FETCHED to $D"
