#!/usr/bin/env bash
set -euo pipefail

setup_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repository_dir="${RPP_DEV_DIR:-${setup_dir}}"
mode=setup
pyqt6_args=()
ros_packages=()
ros_libraries=()
plugin_libraries=()
python_projects=()

usage() {
    echo "Usage: $0 [--install|--ros-dependencies|--ros-build [--ros-package DIR|--ros-library DIR|--plugin-library DIR|--python-project DIR]...] [--with-pyqt6]" >&2
    exit 1
}

case "${1-}" in
    --install|--instal|--ros-dependencies|--ros-build)
        mode="$1"
        shift
        ;;
esac
while (( $# > 0 )); do
    case "$1" in
        --with-pyqt6)
            pyqt6_args=(--with-pyqt6)
            shift
            ;;
        --ros-package|--ros-library|--plugin-library|--python-project)
            [[ "${mode}" == --ros-build ]] && (( $# >= 2 )) || usage
            project_dir=$(cd -- "$2" && pwd)
            case "$1" in
                --ros-package) ros_packages+=("${project_dir}") ;;
                --ros-library) ros_libraries+=("${project_dir}") ;;
                --plugin-library) plugin_libraries+=("${project_dir}") ;;
                --python-project) python_projects+=("${project_dir}") ;;
            esac
            shift 2
            ;;
        *) usage ;;
    esac
done

venv_python=$(command -v python3 || true)

if [ ! -x "$venv_python" ]; then
    echo "Virtual environment Python not found in PATH..." >&2
    exit 1
fi

if ! "$venv_python" -c 'import sys; raise SystemExit(sys.prefix == sys.base_prefix)'; then
    echo "Active Python is not a virtual environment..." >&2
    exit 1
fi

install_system_dependencies() {
    local -a gui_packages=()
    if (( ${#pyqt6_args[@]} > 0 )); then
        gui_packages+=(python3-pyqt6)
    fi
    sudo apt-get update
    sudo apt-get install --no-install-recommends -y \
        capnproto=1.1.0-2.1 \
        libcapnp-dev=1.1.0-2.1 \
        libeigen3-dev \
        libspdlog-dev \
        nlohmann-json3-dev \
        pybind11-dev \
        python3-dev \
        gdb "${gui_packages[@]}"
}

source_ros_setup() {
    set +u
    source "$1"
    set -u
}

build_ros_packages() {
    local source_dir
    local -a packages=()
    for source_dir in "$@"; do
        packages+=("${source_dir##*/}")
    done
    "${venv_python}" "${colcon_entrypoint}" build \
        --base-paths "${python_sources}" "${python_projects[@]}" \
            "${repository_dir}/src/"{rpp_cpp,rpp_interfaces,rpp_ros2} \
            "${ros_packages[@]}" "${ros_libraries[@]}" \
        --packages-select "${packages[@]}" --symlink-install --parallel-workers 2 \
        --cmake-args -DBUILD_TESTING=OFF -DCMAKE_BUILD_TYPE=RelWithDebInfo \
            "-DPython3_EXECUTABLE=${venv_python}"
    source_ros_setup "${workspace_dir}/install/setup.bash"
}

if [[ "${mode}" == setup || "${mode}" == --ros-build || "${mode}" == --ros-dependencies ]]; then
    install_system_dependencies
fi
if [[ "${mode}" == setup ]]; then
    git -C "${repository_dir}" submodule update --init --recursive
fi

ros_compilation="${RPP_USE_ROS2_COMPILATION:-false}"
if [[ "${ros_compilation,,}" != true && "${mode}" != --ros-build && "${mode}" != --ros-dependencies ]]; then
    RPP_DEV_DIR="${repository_dir}" bash "${setup_dir}/install_dependencies.sh" "${pyqt6_args[@]}"
    exit
fi

repository_dir=$(cd -- "${repository_dir}" && pwd)
workspace_dir=$(cd -- "${WORKSPACE_PATH:-${repository_dir}}" && pwd)
python_sources="${workspace_dir}/build/rpp_python_sources"
if [[ "${mode}" == --ros-dependencies ]]; then
    "$venv_python" "${setup_dir}/ros_python_packages.py" \
        "${repository_dir}" "${python_sources}" --dependencies-only "${pyqt6_args[@]}"
    exit
fi

if [[ "${mode}" == --ros-build ]]; then
    source_ros_setup "/opt/ros/${ROS_DISTRO:-lyrical}/setup.bash"
    export RPP_USE_ROS2_COMPILATION=true
fi
colcon_entrypoint="$(command -v colcon)"
cd "${workspace_dir}"
python_project_args=()
for project_dir in "${python_projects[@]}"; do
    python_project_args+=(--python-project "${project_dir}")
done
"$venv_python" "${setup_dir}/ros_python_packages.py" \
    "${repository_dir}" "${python_sources}" "${python_project_args[@]}" "${pyqt6_args[@]}"
"$venv_python" "${colcon_entrypoint}" build --paths "${python_sources}"/* "${python_projects[@]}"

if [[ "${mode}" == --ros-build ]]; then
    source_ros_setup "${workspace_dir}/install/setup.bash"
    build_ros_packages "${repository_dir}/src/rpp_cpp" "${ros_packages[@]}"
    rpp init-home
    rpp registry config set RPP_CPP_CORE_PATH "${workspace_dir}/build/rpp_cpp"
    rpp library register "${repository_dir}/src/rpp_interfaces" --link --jobs 2
    build_ros_packages "${repository_dir}/src/rpp_interfaces"
    build_ros_packages "${repository_dir}/src/rpp_ros2"
    # Older rpp_ros2 revisions provide a ROS package without an RPP plugin library.
    if [[ -f "${repository_dir}/src/rpp_ros2/plugins.json" ]]; then
        rpp library register "${repository_dir}/src/rpp_ros2" --link --jobs 2
    fi
    for project_dir in "${plugin_libraries[@]}"; do
        rpp library register "${project_dir}" --link --jobs 2
    done
    if (( ${#ros_libraries[@]} > 0 )); then
        build_ros_packages "${ros_libraries[@]}"
        for project_dir in "${ros_libraries[@]}"; do
            rpp library register "${project_dir}" --link --jobs 2
        done
    fi
fi
