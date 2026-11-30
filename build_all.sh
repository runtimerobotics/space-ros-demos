#!/usr/bin/env bash
# Build every Space ROS demo image. Continues past failures and prints a summary.
# Usage: ./build_all.sh [demo ...]   (default: all, in dependency order)
cd "$(dirname "$0")"
[ -f demos/README.md ] || git submodule update --init demos
mkdir -p logs

# Order matters: ogma + racs2 reuse curiosity images, ros_trick builds space_robots.
DEMOS=("${@:-curiosity_rover canadarm2 space_robots nav2_demo lunar_pole_exploration_rover \
lunar_terrain basilisk_astrodynamics curiosity_rover_ogma racs2_demos_on_spaceros ros_trick}")
read -ra DEMOS <<< "${DEMOS[*]}"

declare -A RESULT
for d in "${DEMOS[@]}"; do
  echo "==> building $d (log: logs/$d.log)"
  start=$SECONDS
  if (cd "demos/$d" && ./build.sh) > "logs/$d.log" 2>&1; then
    RESULT[$d]="OK   $(( (SECONDS-start)/60 ))m"
  else
    RESULT[$d]="FAIL (see logs/$d.log)"
  fi
  echo "    ${RESULT[$d]}"
done

echo; echo "Summary:"
fail=0
for d in "${DEMOS[@]}"; do
  printf '  %-32s %s\n' "$d" "${RESULT[$d]}"
  [[ ${RESULT[$d]} == FAIL* ]] && fail=1
done
exit $fail
