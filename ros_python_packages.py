"""Prepare the RPP Python projects for colcon's ament_python build task."""

import argparse
import ast
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET

try:
    import tomllib
except ModuleNotFoundError:
    import tomli as tomllib

from packaging.requirements import Requirement
from packaging.utils import canonicalize_name


def package_version(source: Path, project: dict) -> str:
    if "version" in project:
        return project["version"]
    module = source / source.name / "__init__.py"
    for statement in ast.parse(module.read_text()).body:
        if isinstance(statement, ast.Assign) and any(
            isinstance(target, ast.Name) and target.id == "__version__"
            for target in statement.targets
        ):
            return ast.literal_eval(statement.value)
    raise ValueError(f"No static package version found in {module}")


def prepare_package(source: Path, destination: Path, project: dict) -> None:
    destination.mkdir(parents=True, exist_ok=True)
    for name in (source.name, "pyproject.toml"):
        link = destination / name
        if not link.is_symlink() or link.readlink() != source / name:
            if link.is_symlink():
                link.unlink()
            link.symlink_to(source / name)

    manifest_path = source / "package.xml"
    if manifest_path.is_file():
        manifest = ET.parse(manifest_path).getroot()
    else:
        manifest = ET.Element("package", format="3")
        ET.SubElement(manifest, "maintainer", email="luka.mandic@fer.hr").text = "RPP maintainers"
        ET.SubElement(manifest, "license").text = "Apache-2.0"
        ET.SubElement(manifest, "buildtool_depend").text = "ament_python"
        ET.SubElement(ET.SubElement(manifest, "export"), "build_type").text = "ament_python"
    for key, value in {
        "name": source.name,
        "version": package_version(source, project),
        "description": project["description"],
    }.items():
        element = manifest.find(key)
        if element is None:
            element = ET.SubElement(manifest, key)
        element.text = value
    ET.indent(manifest)
    ET.ElementTree(manifest).write(destination / "package.xml", encoding="utf-8")

    (destination / "resource").mkdir(exist_ok=True)
    (destination / "resource" / source.name).touch()
    # Keep setuptools metadata, package data and entry points in pyproject.toml.
    (destination / "setup.py").write_text(
        "import sys\n\n"
        "from setuptools import setup\n\n"
        "distribution = setup(data_files=["
        f"('share/ament_index/resource_index/packages', ['resource/{source.name}']), "
        f"('share/{source.name}', ['package.xml'])])\n\n"
        "# Colcon reads the dry-run distribution metadata with ast.literal_eval.\n"
        'if sys.argv[1:] == ["--dry-run"] and distribution.python_requires is not None:\n'
        "    python_requires = str(distribution.python_requires)\n"
        "    distribution.python_requires = python_requires\n"
        "    distribution.metadata.python_requires = python_requires\n"
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repository", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--python-project", type=Path, action="append", default=[])
    parser.add_argument("--dependencies-only", action="store_true")
    parser.add_argument("--with-pyqt6", action="store_true")
    args = parser.parse_args()

    projects = {
        path.parent: tomllib.loads(path.read_text())["project"]
        for path in sorted(args.repository.resolve().glob("src/*/pyproject.toml"))
    }
    if not projects:
        parser.error("no RPP Python projects found; initialize the submodules first")

    metadata = list(projects.values())
    if args.python_project:
        from colcon_python_setup_py.package_identification.python_setup_py import get_setup_information

        for directory in args.python_project:
            setup = get_setup_information(directory / "setup.py")
            metadata.append({
                "name": setup["metadata"]["name"],
                "dependencies": setup["install_requires"] or [],
            })

    excluded_names = {canonicalize_name(project["name"]) for project in metadata}
    if not args.with_pyqt6:
        # Older submodule revisions still declare Qt as a core dependency.
        excluded_names.add("pyqt6")
    dependencies = sorted({
        dependency
        for project in metadata
        for dependency in project.get("dependencies", [])
        if canonicalize_name(Requirement(dependency).name) not in excluded_names
    })
    if args.with_pyqt6:
        dependencies.append("PyQt6>=6.4,<7")
    if dependencies:
        subprocess.run(
            [sys.executable, "-m", "pip", "install", "--no-cache-dir", *dependencies],
            check=True,
        )
    if not args.dependencies_only:
        for source, project in projects.items():
            prepare_package(source, args.destination / source.name, project)


if __name__ == "__main__":
    main()
