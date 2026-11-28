@echo off
if exist "%~dp0runtime\Godot.exe" (
  start "Astro Explorer" "%~dp0runtime\Godot.exe" --path "%~dp0."
) else (
  echo Open project.godot in Godot 4 and press F6 with main.tscn open, or F5.
  pause
)
