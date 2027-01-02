#!/bin/sh
# Re-records data/mission_preload.txt: every file the mission loads after DEPLOY (Jan 2027 loading fix).
#   GODOT=/path/to/godot sh tools/ai/record_preload.sh
${GODOT:-godot} --headless --verbose --path . -s res://tools/ai/flow_time.gd > /tmp/flow_verbose.log 2>&1
sed -n '/STAGE deploy_pressed/,/STAGE city_done/p' /tmp/flow_verbose.log | grep "Loading resource" \
 | sed 's/Loading resource: //; s/ remapped.*//' | grep -v '^res://.godot' | grep -v '\.gd$' \
 | grep -v 'characters/ziking\|retarget/ziking.res' | sort -u > data/mission_preload.txt
wc -l data/mission_preload.txt
