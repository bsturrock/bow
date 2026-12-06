#!/bin/sh
# Rebuild assets/models/*.glb from tools/forma/*.forma with Forma (github.com/wrong-nebula/forma, via npm).
# Each also gets a 4-view render beside its source (tools/forma/*.png, not committed) to eyeball.
# usage: sh tools/forma/build.sh [name...]   (from the repo root; no names: all of them)
set -e
cd "$(dirname "$0")/../.."
names="$*"
[ -n "$names" ] || names=$(ls tools/forma/*.forma | xargs -n1 basename | sed 's/\.forma$//')
for n in $names; do
	npx -y forma-3d@0 eval --strict --critique --scene --out "assets/models/$n.glb" --render "tools/forma/$n.png" "tools/forma/$n.forma"
done
