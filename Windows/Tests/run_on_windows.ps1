# Runs the built-in tests on a Windows PC or virtual machine, from the unzipped game folder:
#   powershell -ExecutionPolicy Bypass -File run_on_windows.ps1 -Game C:\path\to\SHADOWLINE.exe
param([string]$Game = ".\SHADOWLINE.exe")
$runs = @(
  @{ name = "unit"; args = "--headless --fixed-fps 60 -- --tool=unit" },
  @{ name = "mission 1"; args = "--headless --fixed-fps 60 -- --tool=playthrough --only=1" },
  @{ name = "mission 2"; args = "--headless --fixed-fps 60 -- --tool=playthrough --only=2" },
  @{ name = "mission 3"; args = "--headless --fixed-fps 60 -- --tool=playthrough --only=3" },
  @{ name = "mission 4"; args = "--headless --fixed-fps 60 -- --tool=playthrough --only=4" },
  @{ name = "standard renderer"; args = "--resolution 1280x720 -- --tool=render_check --windowed" },
  @{ name = "OpenGL renderer"; args = "--rendering-method gl_compatibility --resolution 1280x720 -- --tool=render_check --safe-mode --windowed" }
)
$failed = 0
foreach ($r in $runs) {
  $p = Start-Process -FilePath $Game -ArgumentList $r.args -PassThru -Wait
  if ($p.ExitCode -eq 0) { "pass  $($r.name)" } else { "FAIL  $($r.name)"; $failed++ }
}
exit $failed
