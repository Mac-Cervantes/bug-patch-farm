#!/bin/sh
# Starts the whole server against stand-in Roblox objects, joins a player and
# plays a few minutes. Run from the repo root before every publish:
#   sh tools/boottest/run.sh   (needs the luau CLI; set LUAU to its path)
# "MAIN FAILED", "JOIN FAILED", "TASK ERROR" or "ERROR" in the output means do not publish.
set -e
python3 tools/boottest/gen.py
(echo "ROUNDS=120 BEATS=120 FUZZ=true"; cat tools/boottest/t.luau) > tools/boottest/t2.luau
timeout 120 script -qec "${LUAU:-/tmp/tools/luau} tools/boottest/t2.luau" /dev/null
