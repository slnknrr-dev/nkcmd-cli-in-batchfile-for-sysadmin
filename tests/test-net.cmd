@rem nkcmd network tests: index, pm find/add/up/self-update, download methods, the index builder.
@rem Everything is served from file:// URLs in %TEMP%, so no network is needed. errorlevel = number of failed checks.
@setlocal
@set "SRC=%~dp0..\nkcmd.cmd"
@set "T=%TEMP%\nkcmd-net-%RANDOM%%RANDOM%"
@mkdir "%T%\lad"
@set "LOCALAPPDATA=%T%\lad"
@copy /y "%SRC%" "%T%\nkcmd.cmd" >NUL
@set "N=%T%\nkcmd.cmd"
@set PS="%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0net-setup.ps1" -T "%T%" -N "%N%"
@set "NKCMD_INDEX=file:///%T:\=/%/index.txt"
@set "NKCMD_GET="
@set /a "FAILS=0, CHECKS=0"

@rem ---- stage 1: hello 1.0.0 in the index
@%PS% -Stage 1
@call :rc 0 "index builder runs"
@"%WinDir%\System32\findstr.exe" /c:"skip evil/x" "%T%\build-index.log" >NUL && (@call :ok "builder refuses a package outside its owner's namespace") || (@call :fail "builder refuses a package outside its owner's namespace")
@call "%N%" pm find >"%T%\o.txt"
@call :rc 2 "pm find: errorlevel = 2 packages"
@call :first "hello@1.0.0 NEW test package demo" "pm find: own package by short name, description cleaned"
@call "%N%" pm find someone >"%T%\o.txt"
@call :first "someone/hello@2.0.0 NEW other hello" "pm find TEXT filters"
@call "%N%" pm add evil/x >"%T%\o.txt"
@call :rc 1 "pm add of a refused package: 1 failure"
@call :first "evil/x FAIL ADD NOT_IN_INDEX" "refused package is not in the index"
@call "%N%" pm add hello >"%T%\o.txt"
@call :rc 0 "pm add hello from the index"
@call :first "hello@1.0.0+js OK ADD" "pm add hello: line"
@call "%N%" hello a >"%T%\o.txt"
@call :first "HELLO-JS hello a" "downloaded package runs"
@call "%N%" pm find hello >"%T%\o.txt"
@call :first "hello@1.0.0 INSTALLED test package demo" "pm find: INSTALLED"
@call "%N%" pm add someone/hello >"%T%\o.txt"
@call :first "someone/hello@2.0.0+js FAIL ADD CONFLICT hello" "another owner's package with the same name is refused"
@call "%N%" pm up >"%T%\o.txt"
@call :rc 0 "pm up with nothing new"
@call :first "hello@1.0.0 OK UP CURRENT" "pm up: CURRENT"
@call "%N%" pm self-update >"%T%\o.txt"
@call :first "nkcmd@0.3.0 OK SELF-UPDATE CURRENT" "self-update: CURRENT"

@rem ---- stage 2: hello 1.1.0 and nkcmd 0.3.1
@%PS% -Stage 2
@call "%N%" pm find hello >"%T%\o.txt"
@call :first "hello@1.1.0 UPDATE test package demo" "pm find: UPDATE"
@call "%N%" pm up hello >"%T%\o.txt"
@call :rc 0 "pm up hello: 0 failures"
@call :first "hello@1.1.0+js OK UP" "pm up: line"
@call "%N%" pm ls >"%T%\o.txt"
@call :rc 1 "after pm up only the new build is left"
@call :first "hello@1.1.0+js ACTIVE greet" "after pm up: active build"
@call "%N%" hello b >"%T%\o.txt"
@call :first "HELLO-JS hello b" "updated package runs"
@if exist "%T%\lad\nkcmd.cli\hello@1.0.0+js" (@call :fail "pm up drops the cache of the old version") else (@call :ok "pm up drops the cache of the old version")
@call "%N%" pm self-update >"%T%\o.txt"
@call :rc 0 "self-update: 0"
@call :first "nkcmd@0.3.1 OK SELF-UPDATE" "self-update: line"
@call "%N%" --version >"%T%\o.txt"
@call :first "nkcmd 0.3.1 abi 1" "self-update: the new version runs"
@call "%N%" hello c >"%T%\o.txt"
@call :first "HELLO-JS hello c" "self-update keeps the packages"
@call "%N%" pm self-update >"%T%\o.txt"
@call :first "nkcmd@0.3.1 OK SELF-UPDATE CURRENT" "self-update twice: CURRENT"

@rem ---- stage 3: lines the builder would refuse
@%PS% -Stage 3
@call "%N%" pm add bad >"%T%\o.txt"
@call :rc 1 "checksum mismatch: 1 failure"
@call :first "bad@1.0.0 FAIL ADD CHECKSUM" "checksum mismatch: line"
@call "%N%" pm add evil/y >"%T%\o.txt"
@call :first "hello@1.0.0+js FAIL ADD WRONG_ID" "a file with another id than its index line is refused"

@rem ---- download methods and offline work
@set "NKCMD_GET=js"
@call "%N%" pm find someone >"%T%\o.txt"
@call :rc 1 "download with JScript"
@set "NKCMD_GET=ps"
@call "%N%" pm find someone >"%T%\o.txt"
@call :rc 1 "download with PowerShell"
@set "NKCMD_GET=curl"
@call "%N%" pm find someone >"%T%\o.txt"
@call :rc 1 "download with curl"
@set "NKCMD_GET="
@set "NKCMD_INDEX=file:///%T:\=/%/no-such-index.txt"
@call "%N%" pm find someone >"%T%\o.txt" 2>"%T%\e.txt"
@call :rc 1 "no index online: the cached copy is used"
@"%WinDir%\System32\findstr.exe" /c:"using the copy from" "%T%\e.txt" >NUL && (@call :ok "no index online: a warning on stderr") || (@call :fail "no index online: a warning on stderr")
@mkdir "%T%\lad2"
@set "LOCALAPPDATA=%T%\lad2"
@call "%N%" pm find >NUL 2>NUL
@call :rc -8 "no index and no copy: -8"
@set "LOCALAPPDATA=%T%\lad"

@rem ---- the full file from the builder
@call "%T%\full.cmd" pm ls >"%T%\o.txt"
@call :rc 1 "full file: own packages only"
@call :first "hello@1.1.0+js ACTIVE greet" "full file: hello inside"

@echo # %CHECKS% checks, %FAILS% failed
@rmdir /s /q "%T%" 2>NUL
@endlocal&@exit /b %FAILS%
@goto :eof

:rc
@set "GOT=%ERRORLEVEL%"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (errorlevel %GOT%)")
@goto :eof

:first
@set "GOT="
@set /p GOT=<"%T%\o.txt"
@if "%GOT%" == "%~1" (@call :ok "%~2") else (@call :fail "%~2 (got: %GOT%)")
@goto :eof

:ok
@set /a "CHECKS+=1"
@echo ok %CHECKS% - %~1
@goto :eof

:fail
@set /a "CHECKS+=1, FAILS+=1"
@echo not ok %CHECKS% - %~1
@goto :eof
