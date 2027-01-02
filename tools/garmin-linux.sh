#!/bin/bash
# Runs one test step inside a Linux image that holds the Garmin SDK. Called by tools/runtests.ps1
# when GARMIN_IMAGE is set. Usage: garmin-linux.sh export|build|unit <folder> [watch]
# The app is saved in <folder>.
set -uo pipefail
step=$1
folder=$2
watch=${3:-}

# The compiler insists on a signature, but only the store cares whose. A new throwaway key
# each time means the real one never has to leave Marshall's PC.
key=/tmp/key.der
openssl genrsa 4096 2>/dev/null | openssl pkcs8 -topk8 -nocrypt -outform DER -out "$key" || exit 1
# Compiled outside the project: files made here belong to another user, who would be the only
# one able to delete the folders the compiler makes.
mkdir -p /tmp/build "$folder" || exit 1
compile() { monkeyc -f monkey.jungle -y "$key" -l 3 -w "$@"; }

case $step in
    export) compile -e -r -O 2 -o /tmp/build/garmin_watch_face.iq && cp /tmp/build/garmin_watch_face.iq "$folder/" ;;
    build) compile -d "$watch" -o "/tmp/build/garmin_watch_face-$watch.prg" && cp "/tmp/build/garmin_watch_face-$watch.prg" "$folder/" ;;
    unit)
        app="/tmp/build/garmin_watch_face-test-$watch.prg"
        compile -d "$watch" -t -o "$app" && cp "$app" "$folder/" || exit 1
        # The simulator needs a screen; Xvfb is one that exists only in memory.
        export DISPLAY=:1
        Xvfb :1 -screen 0 1280x1024x24 >/dev/null 2>&1 &
        simulator >/dev/null 2>&1 &
        # It takes a few seconds to accept connections, so try again until it does.
        for _ in 1 2 3 4 5 6; do
            sleep 5
            log=$(timeout 120 monkeydo "$app" "$watch" -t 2>&1)
            grep -qi 'unable to connect' <<<"$log" || break
        done
        echo "$log"
        # monkeydo's exit code is unreliable, so trust its summary line.
        grep -Eq 'PASSED \([^)]*fail(ed|ures)=0, errors=0\)' <<<"$log"
        ;;
    *) echo "garmin-linux.sh: unknown step '$step'" >&2; exit 1 ;;
esac
