#!/usr/bin/env bash
# One-line commands for live demos. Needs only Docker on the host (no host ROS).
#   ./demo.sh start curiosity|canadarm|nav2
#   ./demo.sh call <service>          e.g. move_forward, open_arm, mast_rotate
#   ./demo.sh goal <x> <y>            Nav2 goal (nav2 demo only)
#   ./demo.sh stop
set -euo pipefail
cd "$(dirname "$0")/demos"
NAV2=osrf_space-ros-nav2-demo

# ros2 inside a running demo container, so the host needs no ROS install
ctl() { # ctl <container> <command...>
  docker exec "$1" bash -c "source /opt/ros/jazzy/setup.bash 2>/dev/null; for f in ~/*_ws/install/setup.bash; do source \$f; done 2>/dev/null; ${*:2}"
}
running() { docker ps --format '{{.Names}}' | grep -m1 -E "$1" || true; }

start_sim() { # start_sim <demo dir> <gui service>
  xhost +local:docker >/dev/null 2>&1 || true
  (cd "$1" && docker compose down >/dev/null 2>&1; docker compose up -d)
  echo "Waiting for Gazebo..."
  for _ in $(seq 60); do
    (cd "$1" && docker compose exec -T "$2" bash -c "gz service -l 2>/dev/null | grep -q /world/default/control") && break; sleep 2
  done
  for attempt in 1 2; do
    (cd "$1" && docker compose exec -T "$2" gz service -s /world/default/control --reqtype gz.msgs.WorldControl \
      --reptype gz.msgs.Boolean --timeout 5000 --req "pause: false" >/dev/null)
    sleep 5
    # the ros_gz /clock bridge sometimes stalls at startup; without /clock sim-time nodes never tick
    if (cd "$1" && docker compose exec -T "$2" bash -c "source /opt/ros/jazzy/setup.bash; timeout 8 ros2 topic echo --once /clock" >/dev/null 2>&1); then
      echo "Simulation running."; return 0
    fi
    echo "/clock missing, restarting Gazebo (attempt $attempt)..."
    (cd "$1" && docker compose restart "$2" >/dev/null); sleep 30
  done
  echo "ERROR: /clock still missing; see README troubleshooting." >&2; return 1
}

case "${1:-}" in
  start)
    case "${2:-}" in
      curiosity) start_sim curiosity_rover curiosity_gui
                 echo "Try: ./demo.sh call move_forward | turn_left | turn_right | move_stop | open_arm | mast_rotate" ;;
      canadarm)  start_sim canadarm2 canadarm_gui
                 echo "Try: ./demo.sh call open_arm | random_arm | close_arm  (each pose takes ~30-60 s)" ;;
      nav2)      start_sim curiosity_rover curiosity_gui
                 docker rm -f "$NAV2" >/dev/null 2>&1 || true
                 docker run -d --rm --name "$NAV2" --network host -e DISPLAY osrf/space-ros-nav2-demo:latest sleep infinity >/dev/null
                 docker exec -d "$NAV2" /entrypoint.sh bash -c 'cd ~/nav2_ws && ros2 launch space_ros_nav2_bringup navigation_launch.py use_sim_time:=True params_file:=nav2_params.yaml > /tmp/nav.log 2>&1'
                 docker exec -d "$NAV2" /entrypoint.sh bash -c 'cd ~/nav2_ws && ros2 launch space_ros_nav2_bringup localization_launch.py use_sim_time:=True map:=mars_map.yaml params_file:=nav2_params.yaml > /tmp/loc.log 2>&1'
                 echo "Starting Nav2..."
                 # AMCL drops an initial pose sent before it is ready, so resend until it logs it
                 for _ in $(seq 20); do
                   docker exec "$NAV2" grep -q "Setting pose" /tmp/loc.log 2>/dev/null && break
                   docker exec "$NAV2" /entrypoint.sh timeout 10 ros2 topic pub -t 3 -w 1 /initialpose geometry_msgs/msg/PoseWithCovarianceStamped \
                     "{header: {frame_id: map}, pose: {pose: {orientation: {w: 1.0}}, covariance: [0.25,0,0,0,0,0, 0,0.25,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0.07]}}" >/dev/null 2>&1 || true
                   sleep 3
                 done
                 for _ in $(seq 60); do docker exec "$NAV2" grep -q "Managed nodes are active" /tmp/nav.log && break; sleep 2; done
                 docker exec "$NAV2" grep -q "Managed nodes are active" /tmp/nav.log || { echo "ERROR: Nav2 did not become active; see /tmp/nav.log in $NAV2" >&2; exit 1; }
                 echo "Nav2 ready, rover localized at (0, 0). Try: ./demo.sh goal 5 3" ;;
      *) echo "usage: $0 start curiosity|canadarm|nav2" >&2; exit 2 ;;
    esac ;;
  call)
    c=$(running 'curiosity_demo|canadarm_demo'); [ -n "$c" ] || { echo "No demo running. ./demo.sh start curiosity|canadarm" >&2; exit 1; }
    srvs=$(ctl "$c" "ros2 service list -t" | awk '$2=="[std_srvs/srv/Empty]"{print substr($1,2)}')
    grep -qx "${2:?service name}" <<< "$srvs" || { echo "Unknown command '$2'. Available: $(echo $srvs)" >&2; exit 1; }
    ctl "$c" "timeout 15 ros2 service call /${2:?service name} std_srvs/srv/Empty" >/dev/null && echo "OK: /$2" ;;
  goal)
    [ -n "$(running "$NAV2")" ] || { echo "Nav2 not running. ./demo.sh start nav2" >&2; exit 1; }
    echo "Driving to (${2:?x}, ${3:?y}); pick goals roughly ahead of the rover, it cannot turn on the spot."
    docker exec "$NAV2" /entrypoint.sh ros2 action send_goal /navigate_to_pose nav2_msgs/action/NavigateToPose \
      "{pose: {header: {frame_id: map}, pose: {position: {x: $2, y: $3}, orientation: {w: 1.0}}}}" | grep -E "accepted|rejected|status" ;;
  stop)
    docker rm -f "$NAV2" >/dev/null 2>&1 || true
    for d in curiosity_rover canadarm2; do (cd "$d" && docker compose down >/dev/null 2>&1) || true; done
    echo "Stopped." ;;
  *) sed -n 2,6p "$0"; exit 2 ;;
esac
