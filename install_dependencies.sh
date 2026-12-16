#!/usr/bin/env bash
set -euo pipefail

venv_python=$(command -v python3)

if [ ! -x "$venv_python" ]; then
    echo "Virtual environment Python not found in PATH." >&2
    exit 1
fi

if ! "$venv_python" -c 'import sys; raise SystemExit(sys.prefix == sys.base_prefix)'; then
    echo "Active Python is not a virtual environment." >&2
    exit 1
fi

setup_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repository_dir="${RPP_DEV_DIR:-${setup_dir}}"

editable_projects=()
for project_dir in "${repository_dir}"/src/*; do
    [ -f "${project_dir}/pyproject.toml" ] || continue
    editable_projects+=(-e "$project_dir")
done

dependencies_only=false
with_pyqt6=false
python_projects=()
while (( $# > 0 )); do
    case "$1" in
        --dependencies-only) dependencies_only=true; shift ;;
        --with-pyqt6) with_pyqt6=true; shift ;;
        --python-project) python_projects+=("$2"); shift 2 ;;
        *) echo "Unknown installer option: $1" >&2; exit 1 ;;
    esac
done

# Keep ROS workspace overlays out of pip's installed-package scan. Old colcon
# symlink installs can expose egg-info directories with missing metadata.
if ! env -u PYTHONPATH "$venv_python" -c 'import packaging, sys; sys.version_info >= (3, 11) or __import__("tomli")'; then
    env -u PYTHONPATH "$venv_python" -m pip install --no-cache-dir packaging 'tomli; python_version < "3.11"'
fi

# Install external dependencies together without asking pip to resolve local RPP projects.
"$venv_python" - "${repository_dir}" "${with_pyqt6}" "${python_projects[@]}" <<'PYTHON'
import os
import subprocess
import sys
from pathlib import Path

from packaging.requirements import Requirement
from packaging.utils import canonicalize_name

try:
    import tomllib
except ModuleNotFoundError:
    import tomli as tomllib

repository, with_pyqt6, *additional_projects = sys.argv[1:]
projects = [
    tomllib.loads(path.read_text())["project"]
    for path in sorted(Path(repository).glob("src/*/pyproject.toml"))
]
if additional_projects:
    from colcon_python_setup_py.package_identification.python_setup_py import get_setup_information

    for directory in additional_projects:
        setup = get_setup_information(Path(directory) / "setup.py")
        projects.append({
            "name": setup["metadata"]["name"],
            "dependencies": setup["install_requires"] or [],
        })

excluded = {canonicalize_name(project["name"]) for project in projects}
if with_pyqt6 == "false":
    excluded.add("pyqt6")  # Older revisions still declare Qt as a core dependency.
requirements = {
    dependency
    for project in projects
    for dependency in project.get("dependencies", [])
    if canonicalize_name(Requirement(dependency).name) not in excluded
}
if with_pyqt6 == "true":
    requirements.add("PyQt6>=6.4,<7")
if requirements:
    pip_environment = os.environ.copy()
    pip_environment.pop("PYTHONPATH", None)
    subprocess.run(
        [sys.executable, "-m", "pip", "install", "--no-cache-dir", *sorted(requirements)],
        check=True,
        env=pip_environment,
    )
PYTHON

if [[ "${dependencies_only}" == false && "${#editable_projects[@]}" -gt 0 ]]; then
    env -u PYTHONPATH "$venv_python" -m pip install --no-cache-dir --no-deps "${editable_projects[@]}"
fi
