# rpp_dev

Integration checkout and pinned submodules for the Robotics [Plugin][glossary-plugin] Platform.

With ROS 2 sourced and `RPP_USE_ROS2_COMPILATION=true`, `./setup.sh` installs
the RPP Python projects through colcon. Source the resulting
`${WORKSPACE_PATH}/install/setup.bash` before building the native packages.
If `WORKSPACE_PATH` is unset, setup uses this checkout as the workspace.
For standalone RPP, setup installs the Python projects with pip.
PyQt6 is optional. Pass `--with-pyqt6` to install the GUI dependencies.

Both Docker profiles call `./setup.sh --ros-build` after cloning their sources
and initializing the submodules. The installer installs system dependencies,
builds the workspace packages selected by the profile, and registers the RPP
libraries. An image that copies an existing colcon install can run
`./setup.sh --ros-dependencies` to install its system and venv dependencies.

Documentation is maintained in `rpp_docs`:

- [Documentation](rpp_docs/README.md).
- [Installation and first run](rpp_docs/docs/getting-started.md).
- [Development image (recommended for tutorials)](rpp_docs/docs/development-image.md).
- [Tutorials](rpp_docs/docs/tutorials/README.md).
- [Integration and CI](rpp_docs/docs/integration.md).
- [Repository catalog](rpp_docs/docs/repositories.md).

[Read the guide on GitHub](https://github.com/coe-marble/rpp_docs/blob/develop/docs/getting-started.md).

[glossary-plugin]: https://github.com/coe-marble/rpp_docs/blob/develop/docs/glossary.md#plugin "Plugin: a concrete implementation of a Plugin Type."
