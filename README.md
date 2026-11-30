# Space ROS: setup and demos

How to run [Space ROS](https://space.ros.org/) with Docker and how to build and run every official demo from [space-ros/demos](https://github.com/space-ros/demos). The demos are pulled in as a git submodule at `demos/`, and none of their code is changed.

Tested on Ubuntu 24.04 with Docker 29, ROS 2 Jazzy on the host, and an NVIDIA RTX 4060 laptop GPU.

## Quick demo (copy and paste)

These three demos are tested end to end. `demo.sh` needs only Docker, not ROS on the host. It starts the demo, unpauses Gazebo, checks that the simulation clock is running (and restarts Gazebo if it isn't), and sends commands.

**One-time setup:**

```bash
git clone --recursive https://github.com/runtimerobotics/space-ros-demos.git && cd space-ros-demos
./build_all.sh curiosity_rover canadarm2 nav2_demo
```

The build takes about 20 minutes the first time.

### 1. Curiosity Mars rover

![Curiosity rover after launch in Gazebo](docs/images/curiosity_gazebo.png)

```bash
./demo.sh start curiosity
```

```bash
./demo.sh call move_forward
```

```bash
./demo.sh call turn_left
```

```bash
./demo.sh call move_stop
```

```bash
./demo.sh call mast_rotate
```

More commands: `turn_right`, `open_arm`, `close_arm`, `mast_open`, `mast_close`. The simulation runs at about 13% of real time, so give the rover 20–40 s to visibly move.

### 2. Canadarm2 space station arm

![Canadarm2 stretched out above Earth](docs/images/canadarm_open.png)

```bash
./demo.sh start canadarm
```

```bash
./demo.sh call open_arm
```

```bash
./demo.sh call random_arm
```

```bash
./demo.sh call close_arm
```

Each pose takes 30–60 s to settle.

### 3. Autonomous navigation on Mars (Nav2)

![Nav2 global plan and rover track on the Mars map](docs/images/nav2_path.png)

```bash
./demo.sh start nav2
```

```bash
./demo.sh goal 5 3
```

The rover plans a path and drives itself about 6 m. The command waits and prints `Goal finished with status: SUCCEEDED` after about 3 minutes. Choose goals roughly ahead of the rover: it steers like a car and can't turn on the spot.

### Stop everything

```bash
./demo.sh stop
```

To show off the Space ROS ↔ ROS 2 link: while a demo is running, a normal ROS 2 Jazzy terminal on the host can see and call the Space ROS nodes directly:

```bash
source /opt/ros/jazzy/setup.bash && export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp && ros2 service list
```

## What Space ROS is (vs. normal ROS 2)

Space ROS is a version of ROS 2 meant for flight software. It is backed by Open Robotics, NASA and partners, and is built for missions that have to meet standards such as NASA NPR 7150.2 and DO-178C.

| | ROS 2 Jazzy | Space ROS |
|---|---|---|
| Base | Full ROS 2 | The same ROS 2 core (Space ROS `jazzy-2026.x` releases) |
| Packages | Thousands | About 200 core packages. Less code means less to certify. |
| Analysis | Style linters | IKOS (abstract interpretation), Cobra, cppcheck and clang-tidy, run as `ament_*` tests |
| Process | None | Requirements traceability and a software bill of materials (SBOM) |
| GUI / sim | rviz, Gazebo | Not included. Simulation runs on normal ROS 2. |

Both use the same DDS middleware, so a Space ROS node and a normal ROS 2 node can see each other's topics and services. Most demos use that split: the robot controller runs in a Space ROS container, and Gazebo and rviz run in a normal Jazzy container.

## 1. Requirements

- Linux with an X11 desktop (`echo $DISPLAY` should print something)
- Docker Engine with Compose v2.24 or newer, with your user in the `docker` group
- About 100 GB free disk to build every demo, or about 2 GB for just the base image
- Optional: an NVIDIA GPU with the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/install-guide.html) for faster Gazebo

## 2. Get Space ROS

```bash
git clone --recursive https://github.com/runtimerobotics/space-ros-demos.git
cd space-ros-demos
docker pull osrf/space-ros:latest
```

Open a Space ROS shell. `./ws` on the host is mounted at `~/ws` in the container, and the container uses host networking:

```bash
./run.sh
```

Inside the container:

```bash
ros2 pkg list | grep ament_       # the space-specific analysis tools
ros2 topic pub -r 1 /hello std_msgs/msg/String "{data: hi from space ros}"
```

On the host, the topic shows up in normal ROS 2 Jazzy:

```bash
source /opt/ros/jazzy/setup.bash && ros2 topic echo /hello
```

To build your own packages, put them in `ws/src` and run `colcon build` inside `~/ws`.

## 3. Build all demos

```bash
./build_all.sh                        # all demos, in dependency order
./build_all.sh curiosity_rover nav2_demo   # or only some of them
```

Each demo's log goes to `logs/<demo>.log`, and a summary prints at the end. A full build takes a long time (the lunar rover alone takes about 30 minutes).

Every GUI demo needs this once per login so containers can open windows:

```bash
xhost +local:docker
```

Several demos use CycloneDDS. To call their services from the host, run:

```bash
sudo apt install ros-jazzy-rmw-cyclonedds-cpp
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
```

## 4. Run the demos

For Curiosity, Canadarm2 and Nav2, the [Quick demo](#quick-demo-copy-and-paste) commands above do all of this for you. The manual steps below are what `demo.sh` runs, and they're the only route for the other demos.

Run every command below from `demos/<demo>/`. "Host" means a normal terminal with `source /opt/ros/jazzy/setup.bash` and the CycloneDDS export above.

### Curiosity rover (Mars): start here

Quick: `./demo.sh start curiosity`, then `./demo.sh call move_forward`.

The controller runs in Space ROS and Gazebo runs in Jazzy.

| After launch | `/mast_open` + `/mast_rotate` | After 40 s of `/move_forward` |
|---|---|---|
| ![Curiosity rover after launch in Gazebo](docs/images/curiosity_gazebo.png) | ![Curiosity mast raised and rotated](docs/images/curiosity_mast.png) | ![Curiosity after driving forward](docs/images/curiosity_driving.png) |

The screenshots were taken on this machine, with the commands sent from host ROS 2 Jazzy. The arm is on the front of the rover, facing away from this camera view.

```bash
cd demos/curiosity_rover && ./run.sh          # starts both containers in the background
```

**Gazebo starts paused.** Click ▶ Play in the bottom-left corner, or run:

```bash
docker compose exec curiosity_gui gz service -s /world/default/control --reqtype gz.msgs.WorldControl --reptype gz.msgs.Boolean --timeout 5000 --req "pause: false"
```

Commands (from the host, or `docker exec -it curiosity_rover-curiosity_demo-1 bash`):

```bash
ros2 service call /move_forward std_srvs/srv/Empty   # also: /turn_left /turn_right /move_stop
ros2 service call /open_arm     std_srvs/srv/Empty   # also: /close_arm
ros2 service call /mast_open    std_srvs/srv/Empty   # also: /mast_rotate /mast_close
```

Stop it with `docker compose down`.

Tested on 2026-12-01: the build took 2 minutes once the layers were cached, and all nine services worked from the host. Two things to know:

- The simulation runs at about 10–15% of real time, so the rover moves about 1.6 m in 20 s. That's physics cost from the terrain. Running on the GPU didn't change it.
- If the arm and mast move but the wheels don't, `/clock` isn't reaching ROS. The wheel nodes use `use_sim_time`, so their timers never fire. This happened on one of two launches. Check it, and restart Gazebo if it's missing:

  ```bash
  ros2 topic hz /clock                          # should print about 100+ Hz
  docker compose restart curiosity_gui          # then unpause again
  ```

### Canadarm2 (ISS robot arm)

Quick: `./demo.sh start canadarm`, then `./demo.sh call open_arm`.

```bash
cd demos/canadarm2 && ./run.sh
ros2 service call /open_arm   std_srvs/srv/Empty
ros2 service call /random_arm std_srvs/srv/Empty
ros2 service call /close_arm  std_srvs/srv/Empty
docker compose down
```

Gazebo starts paused here too. Unpause it the same way as Curiosity, with `canadarm_gui` in place of `curiosity_gui`.

| `/open_arm` | `/close_arm` | `/random_arm` |
|---|---|---|
| ![Canadarm2 stretched out](docs/images/canadarm_open.png) | ![Canadarm2 folded at zero joints](docs/images/canadarm_home.png) | ![Canadarm2 in the random_arm pose](docs/images/canadarm_random.png) |

The screenshots were taken on this machine, with the commands sent from host ROS 2 Jazzy, after letting each pose settle for 60 s.

| Service | Target pose (7 joints) | What it does |
|---|---|---|
| `/open_arm` | Elbow_Pitch = -3.14, all others 0 | Stretches the arm straight out |
| `/random_arm` | Base 1.0, Shoulder_Roll -1.5, Shoulder_Yaw 2.0, Elbow -3.2, Wrist_Pitch 0.8, Wrist_Yaw 0.5, Wrist_Roll -1.0 | A fixed pose, despite the name |
| `/close_arm` | All joints 0 | Returns the arm to its stowed pose |

Tested on 2026-12-01: the build took 14 minutes and the simulation ran at full speed (real-time factor 1.0). All three services worked from the host. Each move is set to take 4 s, but the arm takes about 30–60 s to settle in simulation. After `/random_arm`, six joints matched the target exactly and Shoulder_Yaw reached 1.92 of 2.0. To watch the joints:

```bash
ros2 topic echo /joint_states --field position
```

### Curiosity + Ogma (NASA runtime verification)

Ogma generates a monitor node from a written requirement: the rover must stay within 2.5 m of its start position.

```bash
cd demos/curiosity_rover && ./run.sh                        # terminal 1
cd ../curiosity_rover_ogma && ./run.sh                      # terminal 1, then inside:
source install/setup.bash && ros2 run copilot copilot
```

```bash
# terminal 2: watch for violations
docker exec -it osrf_space-ros-curiosity-rover-ogma bash
source install/setup.bash && ros2 topic echo /copilot/handlerKeepRoverInCheck
```

```bash
# terminal 3: drive the rover out of bounds; violations start after about 1 minute
docker exec -it curiosity_rover-curiosity_demo-1 ros2 service call /move_forward std_srvs/srv/Empty
```

### Nav2 on Mars (autonomous navigation)

Quick: `./demo.sh start nav2`, then `./demo.sh goal 5 3`. Doing it by hand takes four terminals:

```bash
cd demos/curiosity_rover && ./run.sh        # terminal 1, then press Play in Gazebo
cd demos/nav2_demo && ./run.sh              # terminal 2, then inside:
ros2 launch space_ros_nav2_bringup navigation_launch.py use_sim_time:=True params_file:=nav2_params.yaml
```

```bash
# terminal 3
docker exec -it osrf_space-ros-nav2-demo bash
ros2 launch space_ros_nav2_bringup localization_launch.py use_sim_time:=True map:=mars_map.yaml params_file:=nav2_params.yaml
```

```bash
# terminal 4
docker exec -it -e DISPLAY osrf_space-ros-nav2-demo bash
ros2 launch nav2_demo_rviz rviz_launch.py
```

In rviz, set a **2D Pose Estimate** pointing up near the center, then send a **Nav2 Goal**.

You can also skip rviz and do both steps from the command line inside the nav2 container:

```bash
# initial pose: the rover spawns at (0, 0) facing +x
ros2 topic pub -t 3 -w 1 /initialpose geometry_msgs/msg/PoseWithCovarianceStamped "{header: {frame_id: map}, pose: {pose: {position: {x: 0.0, y: 0.0}, orientation: {w: 1.0}}, covariance: [0.25,0,0,0,0,0, 0,0.25,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0, 0,0,0,0,0,0.07]}}"
# goal: about 6 m ahead and to the left
ros2 action send_goal --feedback /navigate_to_pose nav2_msgs/action/NavigateToPose "{pose: {header: {frame_id: map}, pose: {position: {x: 5.0, y: 3.0}, orientation: {w: 1.0}}}}"
```

| Planned path vs. actual track | Rover at the goal in Gazebo |
|---|---|
| ![Nav2 global plan and rover track on the Mars map](docs/images/nav2_path.png) | ![Curiosity at the Nav2 goal in Gazebo](docs/images/nav2_gazebo.png) |

Tested on 2026-12-01: the build took 4 minutes, and the goal (5, 3) `SUCCEEDED` in about 3 minutes with 0 recoveries. The run was repeated after a fresh restart with the same result. The plot is drawn from the recorded `/plan` topic (blue) and the rover's odometry (red). Nav2 plans a straight line, and the rover arcs onto it because it steers like a car. Things to know:

- **Choose goals roughly ahead of the rover.** Curiosity can't turn on the spot. A goal behind it, such as (0, 5) after reaching (5, 3), needs a turn of about 150°: Nav2's spin recovery fails ("Collision Ahead - Exiting Spin") and the goal never finishes. The terrain ahead of (5, 3) is rocky, so restart Curiosity to go again.
- The costmap warning "Sensor origin ... out of map bounds" repeats constantly and can be ignored.
- In the nav2 container `RMW_IMPLEMENTATION` isn't set, so it uses FastDDS, while Curiosity uses CycloneDDS. They talk to each other fine.

### Space robots (Curiosity and Canadarm in one MoveIt image)

```bash
cd demos/space_robots && ./run.sh
ros2 launch curiosity_gazebo curiosity_gazebo.launch.py      # or: canadarm_gazebo canadarm.launch.py
```

```bash
# second terminal
docker exec -it openrobotics_space_robots_demo bash
ros2 launch curiosity_rover_demo mars_rover.launch.py        # or: canadarm_demo canadarm.launch.py
```

Then use the same service calls as the Curiosity and Canadarm2 sections.

### Lunar pole exploration rover (VIPER-style, Mons Mouton)

```bash
cd demos/lunar_pole_exploration_rover && ./run_gpu.sh        # or ./run.sh without a GPU
ros2 launch lunar_pole_exploration_rover lunar_pole_exploration_rover.launch.py
```

```bash
# second terminal
docker exec -it osrf_lunar_pole_exploration_rover_demo bash
source ~/demos_ws/install/setup.bash
ros2 service call /move_forward std_srvs/srv/Empty   # also: /move_stop /turn_left /turn_right /rotate_on_place /move_sideway_left /move_sideway_right
```

It simulates solar-panel power generation, batteries and per-sensor power use. Without GPU acceleration it runs at about 5% of real time.

### Lunar terrain (Shackleton crater, sun moved by ephemeris data)

```bash
cd demos/lunar_terrain && ./run.sh
source install/setup.bash && ros2 launch lunar_terrain_gz_bringup lunar_terrain_world.launch.py
```

A teleop window opens. Drive the Leo rover with the keyboard.

### Basilisk astrodynamics (three satellites, each with an MPC controller)

```bash
cd demos/basilisk_astrodynamics && ./run.sh        # --no-vizard / --no-rviz to skip either GUI
```

Drag the interactive markers in rviz to set pose targets for `bskSat0` to `bskSat2`. Stop it with `docker compose down`. Without a usable GPU, run:

```bash
LIBGL_ALWAYS_SOFTWARE=1 MESA_LOADER_DRIVER_OVERRIDE=llvmpipe COMPOSE_FILE=docker-compose.yml:docker-compose.swrender.yml ./run.sh --no-vizard
```

### RACS2 (JAXA's bridge between ROS 2 and NASA cFS flight software)

```bash
cd demos/racs2_demos_on_spaceros && ./run.sh       # stays in the foreground
```

```bash
# second terminal
docker compose exec -it racs2_demo bash
cd ~/racs2_ws/cfs/build/exe/cpu1 && ./core-cpu1
```

Keys in that terminal: `w`/`s` drive forward and back, `a`/`d` turn, `x` stops. The commands go from cFS through RACS2 to ROS 2 and then to the rover.

### ROS ↔ NASA Trick (high-fidelity Canadarm2 dynamics)

```bash
cd demos/ros_trick && ./run.sh                     # Trick GUI appears
```

```bash
# second terminal
docker exec -it canadarm_ros_trick_demo bash
source install/setup.bash && ros2 launch trick_canadarm_moveit_config moveit_rviz.launch.py
```

In rviz, open **MotionPlanning**, set a target, then click **Plan & Execute**. Joint torques show as arrows.

### Memory allocation demo

`demos/space_ros_memory_allocation_demo` is a plain colcon package, not a Docker demo. It shows a talker and listener that allocate no memory after startup. Upstream marks it `COLCON_IGNORE`, and its launch file still points at `/opt/ros/rolling`, so expect to fix that before it builds. To try it, copy it into `ws/src`, delete `COLCON_IGNORE`, and run `colcon build` inside `./run.sh`.

## Troubleshooting

- **`cannot open display`**: run `xhost +local:docker` again, and check that `$DISPLAY` is set.
- **Gazebo is very slow**: the compose files leave `runtime: nvidia` commented out. Install the NVIDIA Container Toolkit and uncomment it in `docker-compose.yml`, or use `run_gpu.sh` where a demo has one.
- **Services aren't visible from the host**: set `RMW_IMPLEMENTATION=rmw_cyclonedds_cpp` and use the same `ROS_DOMAIN_ID` as the containers (default 0).
- **Updating the demos**: `git submodule update --remote demos`.

## License

The setup scripts in this repo are Apache-2.0. The demos are © their authors under their own licenses; see `demos/`.
