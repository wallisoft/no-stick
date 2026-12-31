#!/bin/bash
# Send a machine into one of its systems, once, and wait until it answers there. Run from another machine.
#     visit.sh HOME ID THERE [PYTHON]
#   HOME   the machine's SSH name in its usual system (where api/nostick.py is, as nostick-api.py in the home folder)
#   ID     the system to start (from: ssh HOME python nostick-api.py systems)
#   THERE  the SSH name that answers once that system is up
# A plain restart from THERE comes home (the menu's default), or use home.sh.
set -u
H=$1; ID=$2; T=$3; PY=${4:-python}
S="ssh -o BatchMode=yes -o ConnectTimeout=4"
t0=$(date +%s)
r=$($S "$H" "$PY nostick-api.py go '$ID'" 2>&1 | tr -d '\r')
echo "$r" | grep -q '"ok": true' || { echo "not started: $r"; exit 1; }
sleep 15
while [ $(( $(date +%s) - t0 )) -lt 300 ]; do
    if $S "$T" "echo ok" >/dev/null 2>&1; then echo "{\"ok\": true, \"there\": \"$T\", \"seconds\": $(( $(date +%s) - t0 ))}"; exit 0; fi
    sleep 3
done
echo "{\"ok\": false, \"error\": \"$T did not answer within five minutes\"}"; exit 1
