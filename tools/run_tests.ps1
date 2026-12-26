# Runs every headless Godot test scene and the TaskSpec validator. Exit code 1 on any failure.
$godot = "D:\Vineet\RnD\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe"
if ($env:GODOT_BIN) { $godot = $env:GODOT_BIN }
elseif (-not (Test-Path -LiteralPath $godot)) {
  $godot = "$HOME\Downloads\Godot_v4.6.3-stable_win64.exe\Godot_v4.6.3-stable_win64_console.exe"
}
if (-not (Test-Path -LiteralPath $godot)) { throw "Set GODOT_BIN to the Godot console executable." }
$root = Split-Path -Parent $PSScriptRoot
$failed = 0
& $godot --headless --path $root --import 2>&1 | Out-Null   # registers new class_name scripts
& python -I "$root\tools\validate_content.py"
if ($LASTEXITCODE -ne 0) { $failed = 1 }
& python -I "$root\tools\validate_taskspec.py"
if ($LASTEXITCODE -ne 0) { $failed = 1 }
foreach ($scene in @("res://tests/sim_test.tscn", "res://tests/back_nav_test.tscn", "res://tests/touch_test.tscn", "res://tests/people_test.tscn", "res://tests/assessment_test.tscn", "res://tests/planner_test.tscn", "res://tests/task_conformance_test.tscn", "res://tests/ui_smoke_test.tscn", "res://tests/session_flow_test.tscn", "res://tests/presentation_conformance_test.tscn", "res://tests/reports_test.tscn", "res://tests/wording_test.tscn", "res://tests/howto_test.tscn", "res://tests/word_recall_test.tscn", "res://tests/pair_review_test.tscn", "res://tests/listening_test.tscn", "res://tests/reading_test.tscn", "res://tests/breathe_test.tscn", "res://tests/levels_test.tscn", "res://tests/names_faces_test.tscn", "res://tests/flip_match_test.tscn", "res://tests/visual_memory_test.tscn", "res://tests/timed_choices_test.tscn", "res://tests/score_test.tscn", "res://tests/v2_completion_test.tscn", "res://tests/route_planner_test.tscn", "res://tests/assessment_list_test.tscn")) {
  Write-Host "=== $scene ==="
  $out = & $godot --headless --path $root $scene 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE
  $out | Where-Object { $_ -match "^(ok|FAIL|ALL PASSED|\d+ FAILURES|test dir)" }
  # 14 Dec: a script error stops a test function midway without a FAIL line, so it fails the run too
  # (-cmatch: Godot writes SCRIPT ERROR in capitals; "ok   no engine or script errors" is a pass)
  $errs = @($out | Where-Object { $_ -cmatch "SCRIPT ERROR" })
  if (-not ($out -contains "ALL PASSED")) { Write-Host "Missing completion marker for $scene"; $failed = 1 }
  if ($errs.Count -gt 0) { $errs | ForEach-Object { Write-Host "  $_" }; Write-Host "  $($errs.Count) script error(s)"; $failed = 1 }
  if ($code -ne 0) { $failed = 1 }
}
$dataRoot = [System.IO.Path]::GetFullPath("$env:APPDATA\Godot\app_userdata\Avadhan")
Get-ChildItem -LiteralPath $dataRoot -Directory -Filter "test_*" | ForEach-Object {
  $testPath = [System.IO.Path]::GetFullPath($_.FullName)
  if ($_.Name.StartsWith("test_") -and $testPath.StartsWith($dataRoot + [System.IO.Path]::DirectorySeparatorChar)) {
    Remove-Item -LiteralPath $testPath -Recurse -Force
  }
}
if ($failed) { Write-Host "SOME TESTS FAILED"; exit 1 } else { Write-Host "ALL TEST SCENES PASSED"; exit 0 }
