@rem hello: nkcmd test package, PowerShell build, ABI 1..1
@rem nkcmd-features: greet special
@if not defined NKCMD_VER (@echo hello - part of nkcmd. Install it with: nkcmd pm add hello.nkpkg>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -1&@goto :eof)
@if "%~2" == "--help" (@echo hello - test package, PowerShell build&@goto :eof)
@set "HELLO_ARGS=%*"
@"%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "Write-Output ('HELLO-PS ' + $env:HELLO_ARGS)"
@set "HELLO_ARGS="
@"%WinDir%\System32\cmd.exe" /D /C exit /b 0
@goto :eof
