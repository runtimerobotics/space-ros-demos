#!/usr/bin/env bash
# Open a Space ROS shell. ./ws on the host is mounted at ~/ws in the container.
# Host networking lets it talk to the host's ROS 2 Jazzy (same ROS_DOMAIN_ID).
mkdir -p "$(dirname "$0")/ws/src"
exec docker run $([ -t 0 ] && echo -it) --rm \
  --network host --ipc host \
  -e ROS_DOMAIN_ID="${ROS_DOMAIN_ID:-0}" \
  -v "$(realpath "$(dirname "$0")")/ws:/home/spaceros-user/ws" \
  osrf/space-ros:latest "${@:-bash}"
