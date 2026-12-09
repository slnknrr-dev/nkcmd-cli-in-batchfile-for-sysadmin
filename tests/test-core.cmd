@rem nkcmd core tests. Usage: tests\test-core.cmd   (errorlevel = number of failed checks)
@rem Each run works on a copy of nkcmd.cmd in %TEMP% with its own LOCALAPPDATA, so the real cache is not touched.
@setlocal
@set "SRC=%~dp0..\nkcmd.cmd"
@set "FX=%~dp0fixtures"
@set "T=%TEMP%\nkcmd-test-%RANDOM%%RANDOM%"
@mkdir "%T%\lad"
@set "LOCALAPPDATA=%T%\lad"
@copy /y "%SRC%" "%T%\nkcmd.cmd" >NUL
@set "N=%T%\nkcmd.cmd"
@set /a "FAILS=0, CHECKS=0"

@rem ---- build test packages
@call "%N%" pm pack "%FX%\hello.js.bat" hello 1.0.0 js >"%T%\h100js.nkpkg"
@call :rc 0 "pm pack exits 0"
@call "%N%" pm pack "%FX%\hello.ps.bat" hello 1.0.0 ps >"%T%\h100ps.nkpkg"
@call "%N%" pm pack "%FX%\hello.ps.bat" hello 1.1.0 ps >"%T%\h110ps.nkpkg"
@call "%N%" pm pack "%FX%\hello.js.bat" someone/hello 2.0.0 js >"%T%\someone.nkpkg"
@call :lines "%T%\h100js.nkpkg" 2 "pack: one index line and one data line"
@rem a package whose data does not match its checksum
@set "BADSHA=0000000000000000000000000000000000000000000000000000000000000000"
@for /f "tokens=3 delims=:" %%A in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd:" "%T%\h100js.nkpkg"') do @set "B64=%%A"
@(echo :nkcmd-idx:broken@1.0.0+js=%BADSHA%:1&echo :nkcmd:broken@1.0.0+js=%BADSHA%:%B64%) >"%T%\broken.nkpkg"

@rem ---- calls without packages
@call "%N%" >"%T%\o.txt" 2>NUL
@call :rc -1 "no arguments: -1"
@call :lines "%T%\o.txt" 0 "no arguments: nothing on stdout"
@call "%N%" --version >"%T%\o.txt"
@call :rc 0 "--version: 0"
@call :first "%T%\o.txt" "nkcmd 0.3.0 abi 1" "--version prints the version"
@call "%N%" hello >"%T%\o.txt" 2>NUL
@call :rc -3 "not installed: -3"
@call "%N%" pm frob >NUL 2>NUL
@call :rc -1 "unknown pm command: -1"

@rem ---- pm add
@call "%N%" pm add "%T%\h100js.nkpkg" >"%T%\o.txt"
@call :rc 0 "pm add: 0 failures"
@call :first "%T%\o.txt" "hello@1.0.0+js OK ADD" "pm add prints OK ADD"
@call "%N%" pm add "%T%\h100js.nkpkg" >"%T%\o.txt"
@call :first "%T%\o.txt" "hello@1.0.0+js OK ADD PRESENT" "pm add twice: PRESENT"
@call "%N%" pm add "%T%\missing.nkpkg" >NUL 2>NUL
@call :rc -1 "pm add of a missing file: -1"

@rem ---- run
@call "%N%" hello a b >"%T%\o.txt"
@call :rc 2 "hello a b: errorlevel from the package (2 words)"
@call :first "%T%\o.txt" "HELLO-JS hello a b" "hello a b: output"
@set .nk. >NUL 2>NUL && (@call :fail "no .nk.* variables leak") || (@call :ok "no .nk.* variables leak")
@if defined .hello.leak (@call :fail "package variables .hello.* are swept") else (@call :ok "package variables .hello.* are swept")
@"%WinDir%\System32\cmd.exe" /D /C ""%N%" hello a b c" >NUL
@call :rc 3 "cmd /c nkcmd: the process exit code is the package errorlevel"
@"%WinDir%\System32\cmd.exe" /D /C ""%N%" nosuch" >NUL 2>NUL
@call :rc -3 "cmd /c nkcmd: negative codes reach the process"
@call "%N%" hello special >NUL 2>"%T%\e.txt"
@call :rc -9 "a command no installed build has: -9"
@call "%N%" .hello.method x >"%T%\o.txt"
@call :first "%T%\o.txt" "HELLO-JS .hello.method x" "api form .hello.method reaches the package"
@for /f "delims=" %%P in ('dir /b /s "%T%\lad\nkcmd.cli\hello@1.0.0+js\*.bat"') do @set "PAY=%%P"
@if exist "%PAY:~0,-4%.js" (@call :ok "a +js build gets a .js copy in the cache") else (@call :fail "a +js build gets a .js copy in the cache")
@set "NKCMD_VER="
@call "%PAY%" >NUL 2>NUL
@call :rc -1 "unpacked package run without nkcmd: -1"
@set "NKCMD_VER=9"
@call "%PAY%" hello >NUL 2>NUL
@call :rc -5 "package with another ABI: -5"
@set "NKCMD_VER="

@rem ---- version and host choice
@call "%N%" pm add "%T%\h100ps.nkpkg" >NUL
@call "%N%" pm ls >"%T%\o.txt"
@call :rc 2 "pm ls: errorlevel = 2 builds"
@call :first "%T%\o.txt" "hello@1.0.0+js ACTIVE greet" "same version: the faster build is active"
@call :has "%T%\o.txt" "hello@1.0.0+ps FALLBACK greet,special" "same version: the more complete build is the fallback"
@call "%N%" hello x >"%T%\o.txt"
@call :first "%T%\o.txt" "HELLO-JS hello x" "a command the fast build has runs there"
@call "%N%" hello special >"%T%\o.txt"
@call :first "%T%\o.txt" "HELLO-PS hello special" "-9 from the fast build: the call goes to the next build"
@call "%N%" hello --help >"%T%\o.txt"
@call :first "%T%\o.txt" "hello - test package, PowerShell build" "--help comes from the most complete build"
@set "NKCMD_HOST=ps"
@call "%N%" hello x >"%T%\o.txt"
@call :first "%T%\o.txt" "HELLO-PS hello x" "NKCMD_HOST=ps puts the ps build first"
@set "NKCMD_HOST="
@call "%N%" pm add "%T%\h110ps.nkpkg" >NUL
@call "%N%" hello q >"%T%\o.txt"
@call :first "%T%\o.txt" "HELLO-PS hello q" "higher version wins over the host order"
@call "%N%" pm add "%T%\someone.nkpkg" >"%T%\o.txt"
@call :rc 1 "conflicting owner: 1 failure"
@call :first "%T%\o.txt" "someone/hello@2.0.0+js FAIL ADD CONFLICT hello" "conflicting owner is refused"

@rem ---- help
@call "%N%" --help >"%T%\o.txt"
@call :rc 0 "--help: 0"
@call :has "%T%\o.txt" "nkcmd - a command set for Windows in one batch file" "--help: core help"
@call :has "%T%\o.txt" "hello - test package, PowerShell build" "--help: help of the active package build"

@rem ---- broken package
@call "%N%" pm add "%T%\broken.nkpkg" >NUL
@call "%N%" broken >NUL 2>NUL
@call :rc -7 "checksum mismatch: -7"

@rem ---- PATH call without the extension: self path must resolve to nkcmd.cmd
@set "PATH=%T%;%PATH%"
@pushd "%TEMP%"
@call nkcmd --version >"%T%\o.txt"
@call :first "%T%\o.txt" "nkcmd 0.3.0 abi 1" "called through PATH as nkcmd"
@call nkcmd pm del broken >NUL
@popd
@if exist "%T%\nkcmd" (@call :fail "no extension-less file is created") else (@call :ok "no extension-less file is created")

@rem ---- pm del restores the original bytes
@call "%N%" pm del hello >"%T%\o.txt"
@call :first "%T%\o.txt" "hello OK DEL" "pm del prints OK DEL"
@call "%N%" hello >NUL 2>NUL
@call :rc -3 "after pm del: not installed"
@"%WinDir%\System32\fc.exe" /b "%SRC%" "%N%" >NUL 2>NUL && (@call :ok "after pm del the file equals the original") || (@call :fail "after pm del the file equals the original")
@if exist "%T%\lad\nkcmd.cli\hello@1.0.0+js" (@call :fail "pm del clears the cache") else (@call :ok "pm del clears the cache")
@call "%N%" pm del hello >"%T%\o.txt"
@call :rc 1 "pm del of a missing package: 1"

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
@set /p GOT=<"%~1"
@if "%GOT%" == "%~2" (@call :ok "%~3") else (@call :fail "%~3 (got: %GOT%)")
@goto :eof

:lines
@for /f %%C in ('@type "%~1" ^| "%WinDir%\System32\find.exe" /c /v ""') do @set "GOT=%%C"
@if "%GOT%" == "%~2" (@call :ok "%~3") else (@call :fail "%~3 (lines: %GOT%)")
@goto :eof

:has
@"%WinDir%\System32\findstr.exe" /x /l /c:"%~2" "%~1" >NUL && (@call :ok "%~3") || (@call :fail "%~3")
@goto :eof

:ok
@set /a "CHECKS+=1"
@echo ok %CHECKS% - %~1
@goto :eof

:fail
@set /a "CHECKS+=1, FAILS+=1"
@echo not ok %CHECKS% - %~1
@goto :eof
