#!/bin/bash
# Bring a machine home from a system it was sent into: restart it there and wait for its usual system to answer.
#     home.sh THERE HOME [RESTART-COMMAND]      (the default restart command suits Linux; for Windows: 'shutdown /r /t 3')
set -u
T=$1; H=$2; CMD=${3:-systemctl reboot}
S="ssh -o BatchMode=yes -o ConnectTimeout=4"
t0=$(date +%s)
$S "$T" "$CMD" >/dev/null 2>&1
sleep 20
while [ $(( $(date +%s) - t0 )) -lt 300 ]; do
    if $S "$H" "echo ok" >/dev/null 2>&1; then echo "{\"ok\": true, \"home\": \"$H\", \"seconds\": $(( $(date +%s) - t0 ))}"; exit 0; fi
    sleep 3
done
echo "{\"ok\": false, \"error\": \"$H did not answer within five minutes\"}"; exit 1
