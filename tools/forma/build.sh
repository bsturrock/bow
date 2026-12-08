#!/bin/sh
set -e
cd "$(dirname "$0")/../.."
names="$*"
[ -n "$names" ] || names=$(ls tools/forma/*.forma | xargs -n1 basename | sed 's/\.forma$//')
for n in $names; do
	npx -y forma-3d@0 eval --strict --critique --scene --out "assets/models/$n.glb" --render "tools/forma/$n.png" "tools/forma/$n.forma"
done
