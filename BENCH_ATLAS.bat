@echo off
rem Runs the built-in benchmark (about 1-2 minutes), writes benchmark_result.txt, then quits.
start "" "C:\Users\-omar\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "%~dp0." -- bench
