#!/usr/bin/env bash
# Build the website and put it on no-stick.uk.     publish.sh            the live site
#                                                  publish.sh --preview  no-stick.uk/preview/ (not indexed)
# The live site as it was is saved first, in dist/site-before-DATE.tgz, so a publish can be undone.
# It goes by SSH to the web server (tw1). Files already there that this build does not make are left alone.
set -euo pipefail
cd "$(dirname "$0")"
HOST=${NOSTICK_WEB_HOST:-tw1}
ROOT=${NOSTICK_WEB_ROOT:-/mnt/storagebox/tinycms/no-stick/public_html}
if [ "${1:-}" = "--preview" ]; then python3 build.py --preview; DEST=$ROOT/preview; else python3 build.py; DEST=$ROOT; fi
[ -f public/index.html ] || { echo "The build made no index.html; nothing published." >&2; exit 1; }
mkdir -p ../dist
if [ "${1:-}" != "--preview" ]; then
    B=../dist/site-before-$(date +%Y%m%d-%H%M%S).tgz
    ssh "$HOST" "cd '$ROOT' && tar czf - --exclude=./preview ." > "$B"
    echo "The live site as it was: $B ($(du -h "$B" | cut -f1))"
fi
T=/tmp/nostick-site.$$
rsync -a --delete public/ "$HOST:$T/"
ssh "$HOST" "sudo -n mkdir -p '$DEST' && sudo -n cp -r $T/. '$DEST/' && rm -rf $T"
URL=https://no-stick.uk/; [ "${1:-}" = "--preview" ] && URL=https://no-stick.uk/preview/
for p in "" download.html help/; do printf '%s %s%s\n' "$(curl -s -o /dev/null -w '%{http_code}' "$URL$p")" "$URL" "$p"; done
