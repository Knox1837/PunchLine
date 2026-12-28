# PunchLine (Godot 4.4 or newer, standard version)

## How to run

1. Install Godot 4.4 or newer (standard version, not .NET) from https://godotengine.org/download.
2. Open Godot, click Import, select this folder's `project.godot`, then Import & Edit.
3. Press F5 (or the Play button). The main scene is `main.tscn`.

Or from a terminal (use the path to your Godot program):

    godot --path .

## Tests

Tests (use the path to your Godot program):

    godot --headless --path . --import
    godot --headless --path . --script res://tests/run_tests.gd

DevOps: .github/workflows/godot-ci.yml tests each pull request, and a tag such as
v0.1.0 publishes a release containing the project source.
