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

if (( ${#editable_projects[@]} == 0 )); then
    exit
fi

if [[ "${1-}" == --with-pyqt6 ]]; then
    "$venv_python" -m pip install --no-cache-dir "PyQt6>=6.4,<7" "${editable_projects[@]}"
else
    if ! "$venv_python" -c 'import packaging, sys; sys.version_info >= (3, 11) or __import__("tomli")'; then
        "$venv_python" -m pip install --no-cache-dir packaging 'tomli; python_version < "3.11"'
    fi
    "$venv_python" "${setup_dir}/ros_python_packages.py" \
        "${repository_dir}" "${repository_dir}" --dependencies-only
    "$venv_python" -m pip install --no-cache-dir --no-deps "${editable_projects[@]}"
fi
