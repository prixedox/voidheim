#!/usr/bin/env bash
# Two real instances on this machine: a host and a guest that joins it over localhost.
# Exits 0 only if both checks pass. PORT=<n> runs them on another port than Net.PORT (24560), so
# sessions running it side by side don't collide. The host gets a fixed player key (it shares this
# machine's with the guest); the guest's key is the host's to issue, against a token the guest keeps.
set -u
port=${PORT:-24560}
cd "$(dirname "$0")/.."
logs=$(mktemp -d)
godot --headless --path . -- --check=net_host --host --port=$port --key=1111 > $logs/host.log 2>&1 &
host=$!
sleep 4
godot --headless --path . -- --check=net_guest --join=127.0.0.1 --port=$port > $logs/guest.log 2>&1
guest=$?
wait $host
hosted=$?
grep -h "^check" $logs/host.log $logs/guest.log
[ $guest -eq 0 ] && [ $hosted -eq 0 ]
