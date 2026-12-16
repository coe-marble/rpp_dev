# syntax=docker/dockerfile:1.7
FROM osrf/ros:lyrical-desktop

ARG USERNAME=ubuntu
ARG USER_UID=1000
ARG USER_GID=${USER_UID}
ARG RPP_DEV_REPOSITORY=git@github.com:coe-marble/rpp_dev.git
ARG RPP_DEV_REF=develop

ENV DEBIAN_FRONTEND=noninteractive
ENV ROS_DISTRO=lyrical
ENV USE_ROS2_COMPILATION=true
ENV WORKSPACE_PATH=/workspaces/rpp/ros2_ws

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN apt-get update --error-on=any \
    && apt-get install --no-install-recommends -y \
        bash-completion \
        build-essential \
        ca-certificates \
        clang-format \
        clang-tidy \
        cmake \
        git \
        less \
        libxcb-cursor0 \
        openssh-client \
        python3-colcon-argcomplete \
        python3-colcon-common-extensions \
        python3-pip \
        python3-venv \
        ros-lyrical-nav2-msgs \
        sudo \
    && rm -rf /var/lib/apt/lists/*

RUN if ! getent group "${USER_GID}" > /dev/null; then groupadd --gid "${USER_GID}" "${USERNAME}"; fi \
    && if ! id -u "${USERNAME}" > /dev/null 2>&1; then useradd --uid "${USER_UID}" --gid "${USER_GID}" --create-home --shell /bin/bash "${USERNAME}"; fi \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${USERNAME}" \
    && chmod 0440 "/etc/sudoers.d/${USERNAME}"

RUN python3 -m venv --system-site-packages /opt/rpp-venv \
    && chown -R "${USERNAME}:${USER_GID}" /opt/rpp-venv

ENV PATH="/opt/rpp-venv/bin:${PATH}"
ENV PYTHONPATH="/opt/rpp-venv/lib/python3.14/site-packages:${PYTHONPATH}"

COPY setup.sh install_dependencies.sh /opt/rpp-setup/

# This development image is the recommended environment for running the tutorials:
# it includes their sources, RPP runtime, and native registration dependencies.
RUN --mount=type=ssh \
    install -d -m 0700 /root/.ssh \
    && ssh-keyscan github.com > /root/.ssh/known_hosts \
    && mkdir -p /workspaces/rpp/ros2_ws/src/rpp_libraries \
    && git clone --recurse-submodules --branch "${RPP_DEV_REF}" "${RPP_DEV_REPOSITORY}" "${WORKSPACE_PATH}/src/rpp_dev" \
    && git clone --recurse-submodules git@github.com:MOREnvironment/more_common.git /workspaces/rpp/ros2_ws/src/rpp_libraries/more_common \
    && git clone --recurse-submodules git@github.com:MOREnvironment/more_sensors.git /workspaces/rpp/ros2_ws/src/rpp_libraries/more_sensors \
    && git clone --recurse-submodules git@github.com:MOREnvironment/more_dynamics.git /workspaces/rpp/ros2_ws/src/rpp_libraries/more_dynamics \
    && git clone --recurse-submodules git@github.com:MOREnvironment/more_simulation.git /workspaces/rpp/ros2_ws/src/rpp_libraries/more_simulation \
    && git clone --recurse-submodules git@github.com:coe-marble/rpp_control.git /workspaces/rpp/ros2_ws/src/rpp_libraries/rpp_control \
    && git clone --recurse-submodules git@github.com:coe-marble/rpp_ros_interfaces.git "${WORKSPACE_PATH}/src/rpp_ros_interfaces" \
    && git clone --recurse-submodules git@github.com:coe-marble/marble_control_msgs.git "${WORKSPACE_PATH}/src/marble_ros2_interfaces" \
    # && git clone --recurse-submodules git@github.com:coe-marble/rpp_localization.git /workspaces/rpp/ros2_ws/src/rpp_libraries/rpp_localization \
    && chown -R "${USERNAME}:${USER_GID}" /workspaces

USER ${USERNAME}


RUN RPP_DEV_DIR="${WORKSPACE_PATH}/src/rpp_dev" bash /opt/rpp-setup/setup.sh --ros-build --with-pyqt6 \
    --ros-package "${WORKSPACE_PATH}/src/marble_ros2_interfaces" \
    --ros-package "${WORKSPACE_PATH}/src/rpp_ros_interfaces" \
    --python-project "${WORKSPACE_PATH}/src/rpp_libraries/more_common" \
    --python-project "${WORKSPACE_PATH}/src/rpp_libraries/more_sensors" \
    --python-project "${WORKSPACE_PATH}/src/rpp_libraries/more_dynamics" \
    --python-project "${WORKSPACE_PATH}/src/rpp_libraries/more_simulation" \
    --plugin-library "${WORKSPACE_PATH}/src/rpp_libraries/more_sensors" \
    --plugin-library "${WORKSPACE_PATH}/src/rpp_libraries/more_dynamics" \
    --plugin-library "${WORKSPACE_PATH}/src/rpp_libraries/more_simulation" \
    --ros-library "${WORKSPACE_PATH}/src/rpp_libraries/rpp_control"

RUN printf '%s\n' \
        'source /opt/ros/lyrical/setup.bash' \
        'if [ -f /workspaces/rpp/ros2_ws/install/setup.bash ]; then' \
        '    source /workspaces/rpp/ros2_ws/install/setup.bash' \
        'fi' \
        'source /usr/share/colcon_argcomplete/hook/colcon-argcomplete.bash' \
        'if command -v rpp >/dev/null 2>&1; then' \
        '    eval "$(rpp completion --shell bash)"' \
        'fi' \
        >> "/home/${USERNAME}/.bashrc"

WORKDIR /workspaces/rpp_dev
