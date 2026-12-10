@rem nkcmd: a command set for Windows in one batch file. Packages live inside this file.
@rem nkcmd 0.3.0, ABI 1. MIT License. https://github.com/slnknrr-dev/nkcmd-cli-in-batchfile-for-sysadmin
@rem Code style: no setlocal (except where marked), "@" on every line, ".nk.*" variables swept at :nk.exit.
@rem Layout: code first and it never falls through; package lines (":nkcmd...") only below the code.
@set "ERRORLEVEL="
@set ".nk.ver=0.3.0"&@set ".nk.abi=1"&@set ".nk.rc=0"&@set ".nk.own=slnknrr-dev"
@rem Hot path has no label jumps but one: on this platform every "call :label" or "goto" costs ~5 ms.
@rem %~f0 has no extension when the command was typed as "nkcmd"
@set ".nk.self=%~f0"
@if "%~x0" == "" @if exist "%~f0.cmd" (@set ".nk.self=%~f0.cmd") else (@if exist "%~f0.bat" @set ".nk.self=%~f0.bat")
@set ".nk.cache=%LOCALAPPDATA%\nkcmd.cli"
@if not defined LOCALAPPDATA @set ".nk.cache=%TEMP%\nkcmd.cli"
@set ".nk.dd=%.nk.cache%\core-%.nk.ver%"
@if "%~1" == "" (@goto nk.usage)
@if "%~1" == "--version" (@echo nkcmd %.nk.ver% abi %.nk.abi%&@goto nk.exit)
@if "%~1" == "pm" @if not "%~2" == "ls" (@goto nk.pm)

@rem ---- the map: name -> best build, cached per size and time of this file; read without calling a batch
@for %%F in ("%.nk.self%") do @set ".nk.key=%%~zF-%%~tF"
@set ".nk.key=%.nk.key::=%"
@set ".nk.key=%.nk.key:/=%"
@set ".nk.key=%.nk.key: =%"
@set ".nk.key=%.nk.key:.=%"
@set ".nk.map=%.nk.cache%\map-%.nk.key%.txt"
@if not exist "%.nk.map%" @call :nk.map.build
@if exist "%.nk.map%" @for /f "usebackq tokens=1* delims==" %%A in ("%.nk.map%") do @set "%%A=%%B"
@if "%~1" == "pm" (@goto nk.pm.ls)
@if "%~1" == "-h" (@goto nk.help)
@if "%~1" == "--help" (@goto nk.help)
@if "%~1" == "-?" (@goto nk.help)
@if "%~1" == "/?" (@goto nk.help)

@rem ---- run a package command: nkcmd <name> ... | nkcmd .<name>.<method> ...
@set ".nk.name=%~1"
@for /f "tokens=1 delims=." %%L in ("%~1") do @set ".nk.name=%%L"
@rem help comes from the most complete build, everything else from the fastest one that has the command
@if "%~2" == "--help" @set ".nk.wantfull=1"
@if "%~2" == "-h" @set ".nk.wantfull=1"
@if "%~2" == "-?" @set ".nk.wantfull=1"
@if "%~2" == "/?" @set ".nk.wantfull=1"
@call :nk.resolve
@if not defined .nk.pay (@goto nk.exit)
@set "NKCMD_VER=%.nk.abi%"&@set "NKCMD_SELF=%.nk.self%"
@rem a build answers -9 for a command it does not have: the next build of the chain gets the same call
:nk.run
@set ".nk.again="
@call "%.nk.pay%" %*
@set ".nk.rc=%ERRORLEVEL%"
@if "%.nk.rc%" == "-9" @if defined .nk.rest @call :nk.next
@if defined .nk.again (@goto nk.run)
@if "%.nk.rc%" == "-9" @echo nkcmd: no installed build of "%.nk.name%" does this. See: nkcmd pm ls>&2
@set "ERRORLEVEL="&@set "NKCMD_VER="&@set "NKCMD_SELF="
@rem same line as :nk.exit, repeated here to save a jump
@(for /f "delims==" %%V in ('@set . 2^>NUL') do @for /f "delims=." %%P in ("%%V") do @if "%%P" == "nk" (@set "%%V=") else @if "%%P" == "%.nk.name%" @set "%%V=")&@set "ERRORLEVEL="&@exit /b %.nk.rc%

:nk.help
@for /f "tokens=1* delims=:" %%A in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-help:" "%.nk.self%"') do @echo(%%B
@for /f "delims==" %%A in ('@set .nk.map. 2^>NUL') do @call :nk.help.one "%%A"
@set ".nk.rc=0"
@goto nk.exit

:nk.usage
@echo usage: nkcmd ^<command^> [args...]   or   nkcmd --help>&2
@set ".nk.rc=-1"
@goto nk.exit

@rem ---- package manager
:nk.pm
@if not exist "%.nk.cache%\" @mkdir "%.nk.cache%" 2>NUL
@if "%~2" == "ls" (@goto nk.pm.ls)
@if "%~2" == "add" (@goto nk.pm.add)
@if "%~2" == "del" (@goto nk.pm.del)
@if "%~2" == "pack" (@goto nk.pm.pack)
@if "%~2" == "find" (@goto nk.pm.find)
@if "%~2" == "up" (@goto nk.pm.up)
@if "%~2" == "self-update" (@goto nk.pm.selfup)
@echo nkcmd: unknown pm command "%~2". See: nkcmd --help>&2
@set ".nk.rc=-1"
@goto nk.exit

:nk.pm.ls
@set ".nk.rc=0"
@for /f "tokens=2,4 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.self%"') do @call :nk.pm.ls.one "%%K" "%%L"
@goto nk.exit

:nk.pm.add
@if "%~3" == "" (@echo usage: nkcmd pm add ^<file.nkpkg^|name^|owner/name^>>&2&@set ".nk.rc=-1"&@goto nk.exit)
@mkdir "%.nk.cache%\lock" 2>NUL || (@echo nkcmd: another pm command is running ^(%.nk.cache%\lock^)>&2&@set ".nk.rc=-6"&@goto nk.exit)
@set ".nk.rc=0"&@set ".nk.n=0"&@set ".nk.dst=%.nk.self%"&@set ".nk.verb=ADD"&@set ".nk.expect="
@if exist "%~f3" (@set ".nk.f=%~f3"&@goto nk.pm.add.file)
@if /i "%~x3" == ".nkpkg" (@echo nkcmd: no such file: %3>&2&@set ".nk.rc=-1"&@goto nk.pm.unlock)
@rem not a file: a name from the index
@call :nk.ix.fetch
@if not defined .nk.ix (@goto nk.pm.unlock)
@set ".nk.want=%~3"
@call :nk.ix.get
@if not defined .nk.i.ver (@echo %~3 FAIL ADD NOT_IN_INDEX&@set ".nk.rc=1"&@goto nk.pm.unlock)
@call :nk.dl
@if not defined .nk.f (@echo %.nk.expect%@%.nk.i.ver% FAIL ADD %.nk.why%&@set ".nk.rc=1"&@goto nk.pm.unlock)
:nk.pm.add.file
@for /f "tokens=2 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.f%"') do @call :nk.pm.add.one "%%K"
@if "%.nk.n%" == "0" (@echo nkcmd: not a package: %3>&2&@set ".nk.rc=-1")
:nk.pm.unlock
@rmdir "%.nk.cache%\lock" 2>NUL
@goto nk.exit

:nk.pm.find
@call :nk.ix.fetch
@if not defined .nk.ix (@goto nk.exit)
@call :nk.inst
@set ".nk.rc=0"
@if "%~3" == "" (@copy /y "%.nk.ix%" "%.nk.ix%.q" >NUL) else (@"%WinDir%\System32\findstr.exe" /i /l /c:"%~3" "%.nk.ix%" >"%.nk.ix%.q")
@for /f "usebackq eol=# tokens=1-4*" %%A in ("%.nk.ix%.q") do @if /i not "%%A" == "nkcmd" @call :nk.pm.find.one "%%A" "%%B" "%%E"
@del /q "%.nk.ix%.q" 2>NUL
@goto nk.exit

:nk.pm.up
@mkdir "%.nk.cache%\lock" 2>NUL || (@echo nkcmd: another pm command is running ^(%.nk.cache%\lock^)>&2&@set ".nk.rc=-6"&@goto nk.exit)
@call :nk.ix.fetch
@if not defined .nk.ix (@goto nk.pm.unlock)
@call :nk.inst
@set ".nk.rc=0"&@set ".nk.ups=0"&@set ".nk.new=%.nk.self%.new"&@set ".nk.verb=UP"
@copy /y "%.nk.self%" "%.nk.new%" >NUL
@set ".nk.dst=%.nk.new%"
@if "%~3" == "" (@for /f "delims==" %%A in ('@set .nk.ivs. 2^>NUL') do @call :nk.pm.up.one "%%A") else (@for %%N in (%3 %4 %5 %6 %7 %8 %9) do @call :nk.pm.up.one ".nk.ivs.%%N")
@if "%.nk.ups%" == "0" (@del /q "%.nk.new%" 2>NUL&@goto nk.pm.unlock)
@del /q "%.nk.cache%\map-*.txt" 2>NUL
@rmdir "%.nk.cache%\lock" 2>NUL
@rem replace the file after leaving this batch context; the errorlevel is the number of failures
@(for /f "delims==" %%V in ('@set .nk. 2^>NUL') do @set "%%V=")&@set "ERRORLEVEL="&(goto) 2>NUL&@move /y "%.nk.new%" "%.nk.self%" >NUL&@"%WinDir%\System32\cmd.exe" /D /C exit /b %.nk.rc%

:nk.pm.selfup
@mkdir "%.nk.cache%\lock" 2>NUL || (@echo nkcmd: another pm command is running ^(%.nk.cache%\lock^)>&2&@set ".nk.rc=-6"&@goto nk.exit)
@call :nk.ix.fetch
@if not defined .nk.ix (@goto nk.pm.unlock)
@set ".nk.i.ver="
@for /f "usebackq eol=# tokens=1-4" %%A in ("%.nk.ix%") do @if /i "%%A" == "nkcmd" (@set ".nk.i.ver=%%B"&@set ".nk.i.sha=%%C"&@set ".nk.i.url=%%D")
@if not defined .nk.i.ver (@echo nkcmd FAIL SELF-UPDATE NOT_IN_INDEX&@set ".nk.rc=1"&@goto nk.pm.unlock)
@call :nk.vnum "%.nk.i.ver%"
@set ".nk.t.nv=%.nk.vn%"
@call :nk.vnum "%.nk.ver%"
@if %.nk.t.nv% LEQ %.nk.vn% (@echo nkcmd@%.nk.ver% OK SELF-UPDATE CURRENT&@goto nk.pm.unlock)
@set ".nk.i.full=nkcmd"
@call :nk.dl
@if not defined .nk.f (@echo nkcmd@%.nk.i.ver% FAIL SELF-UPDATE %.nk.why%&@set ".nk.rc=1"&@goto nk.pm.unlock)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-help:" "%.nk.f%" >NUL 2>NUL || (@echo nkcmd@%.nk.i.ver% FAIL SELF-UPDATE NOT_NKCMD&@set ".nk.rc=1"&@goto nk.pm.unlock)
@rem new code from the download, package lines from this file
@set ".nk.new=%.nk.self%.new"
@"%WinDir%\System32\findstr.exe" /v /b /l /c:":nkcmd-idx:" "%.nk.f%" >"%.nk.new%.1"
@"%WinDir%\System32\findstr.exe" /v /b /l /c:":nkcmd:" "%.nk.new%.1" >"%.nk.new%"
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.self%" >>"%.nk.new%"
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd:" "%.nk.self%" >>"%.nk.new%"
@del /q "%.nk.new%.1" 2>NUL
@del /q "%.nk.cache%\map-*.txt" 2>NUL
@rmdir "%.nk.cache%\lock" 2>NUL
@echo nkcmd@%.nk.i.ver% OK SELF-UPDATE
@(for /f "delims==" %%V in ('@set .nk. 2^>NUL') do @set "%%V=")&@set "ERRORLEVEL="&(goto) 2>NUL&@move /y "%.nk.new%" "%.nk.self%" >NUL

:nk.pm.del
@if "%~3" == "" (@echo usage: nkcmd pm del ^<name^|owner/name^>>&2&@set ".nk.rc=-1"&@goto nk.exit)
@mkdir "%.nk.cache%\lock" 2>NUL || (@echo nkcmd: another pm command is running ^(%.nk.cache%\lock^)>&2&@set ".nk.rc=-6"&@goto nk.exit)
@set ".nk.new=%.nk.self%.new"
@"%WinDir%\System32\findstr.exe" /v /b /l /c:":nkcmd-idx:%~3@" "%.nk.self%" >"%.nk.new%.1"
@"%WinDir%\System32\findstr.exe" /v /b /l /c:":nkcmd:%~3@" "%.nk.new%.1" >"%.nk.new%"
@del /q "%.nk.new%.1" 2>NUL
@for %%F in ("%.nk.self%") do @set ".nk.z1=%%~zF"
@for %%F in ("%.nk.new%") do @set ".nk.z2=%%~zF"
@if "%.nk.z1%" == "%.nk.z2%" (@del /q "%.nk.new%" 2>NUL&@rmdir "%.nk.cache%\lock" 2>NUL&@echo %~3 FAIL DEL NOT_INSTALLED&@set ".nk.rc=1"&@goto nk.exit)
@set ".nk.t.id=%~3"
@for /d %%D in ("%.nk.cache%\%.nk.t.id:/=~%@*") do @rmdir /s /q "%%D" 2>NUL
@del /q "%.nk.cache%\map-*.txt" 2>NUL
@rmdir "%.nk.cache%\lock" 2>NUL
@echo %~3 OK DEL
@rem the file is replaced after this batch context is left: (goto) pops it, move runs from the caller
@(for /f "delims==" %%V in ('@set .nk. 2^>NUL') do @set "%%V=")&@set "ERRORLEVEL="&(goto) 2>NUL&@move /y "%.nk.new%" "%.nk.self%" >NUL

:nk.pm.pack
@if "%~6" == "" (@echo usage: nkcmd pm pack ^<file^> ^<name^> ^<version^> ^<js^|ps^|vbs^> ^>out.nkpkg>&2&@set ".nk.rc=-1"&@goto nk.exit)
@if not exist "%~f3" (@echo nkcmd: no such file: %3>&2&@set ".nk.rc=-1"&@goto nk.exit)
@call :nk.hash "%~f3"
@set ".nk.t.k=%~4@%~5+%~6=%.nk.h%"
@for %%F in ("%~f3") do @set ".nk.t.z=%%~zF"
@rem what this build can do, from the line "@rem nkcmd-features: a b c" of the file
@set ".nk.t.f="
@for /f "tokens=1* delims=:" %%A in ('@"%WinDir%\System32\findstr.exe" /b /l /c:"@rem nkcmd-features:" "%~f3"') do @set ".nk.t.f=%%B"
@if not defined .nk.t.f @set ".nk.t.f=-"
@set ".nk.t.f=%.nk.t.f: =,%"
@if "%.nk.t.f:~0,1%" == "," @set ".nk.t.f=%.nk.t.f:~1%"
@if not defined .nk.t.f @set ".nk.t.f=-"
@set ".nk.t.e=%TEMP%\nkcmd-pack-%RANDOM%%RANDOM%.b64"
@"%WinDir%\System32\certutil.exe" -f -encode "%~f3" "%.nk.t.e%" >NUL 2>NUL
@if not exist "%.nk.t.e%" (@echo nkcmd: cannot encode %3>&2&@set ".nk.rc=-4"&@goto nk.exit)
@echo :nkcmd-idx:%.nk.t.k%:%.nk.t.z%:%.nk.t.f%
@call :nk.pack.lines
@del /q "%.nk.t.e%" 2>NUL
@set ".nk.rc=0"
@goto nk.exit

@rem ---- single exit: one child cmd sweeps .nk.* and .<package>.*; exit /b also reaches "cmd /c nkcmd ..."
:nk.exit
@if not defined .nk.rc @set ".nk.rc=0"
@(for /f "delims==" %%V in ('@set . 2^>NUL') do @for /f "delims=." %%P in ("%%V") do @if "%%P" == "nk" (@set "%%V=") else @if "%%P" == "%.nk.name%" @set "%%V=")&@set "ERRORLEVEL="&@exit /b %.nk.rc%

@rem ==== subroutines: each is called only from lines above it (labels are searched forward first)

@rem nk.map.build(): void, writes the map (lines "variable=value"): .nk.map.<name> = the builds of the highest
@rem version as "key|key|...", fastest first (js > ps > vbs; a build answers -9 for what it lacks and the next one
@rem runs); .nk.full.<name> = the host of the build with the most features (used for --help); "-" when none can run

:nk.map.build
@if not exist "%.nk.cache%\" @mkdir "%.nk.cache%" 2>NUL
@if exist "%WinDir%\System32\cscript.exe" (
  @if exist "%WinDir%\System32\jscript.dll" @set ".nk.e.js=1"
  @if exist "%WinDir%\System32\vbscript.dll" @set ".nk.e.vbs=1"
)
@if exist "%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" @set ".nk.e.ps=1"
@for /f "tokens=2,4 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.self%"') do @call :nk.map.add "%%K" "%%L"
@for /f "delims==" %%A in ('@set .nk.v. 2^>NUL') do @call :nk.map.chain "%%A"
@del /q "%.nk.cache%\map-*.txt" 2>NUL
@set ".nk.t=%.nk.map%.%RANDOM%.tmp"
@(
  @for %%E in (js ps vbs) do @if defined .nk.e.%%E @echo .nk.e.%%E=1
  @for /f "tokens=1* delims==" %%A in ('@set .nk.map. 2^>NUL') do @echo %%A=%%B
  @for /f "tokens=1* delims==" %%A in ('@set .nk.full. 2^>NUL') do @echo %%A=%%B
) >"%.nk.t%"
@move /y "%.nk.t%" "%.nk.map%" >NUL 2>NUL
@if exist "%.nk.t%" @del /q "%.nk.t%" 2>NUL
@goto :eof

@rem nk.map.add(key, features): void, key = [owner/]name@version+engine=sha256, features = "a,b,c" or "-"
@rem keeps .nk.v.<name> = highest version number and .nk.s.<name>.<engine> = "<weight>:<key>" for that version
:nk.map.add
@set ".nk.t.k=%~1"&@set ".nk.t.eng="&@set ".nk.t.f=%~2"
@for /f "tokens=1-4 delims=@+=" %%A in ("%~1") do @(@set ".nk.t.id=%%A"&@set ".nk.t.ver=%%B"&@set ".nk.t.eng=%%C")
@if not defined .nk.t.eng (@goto :eof)
@set ".nk.t.name=%.nk.t.id%"
@for /f "tokens=2 delims=/" %%N in ("%.nk.t.id%") do @set ".nk.t.name=%%N"
@if not defined .nk.map.%.nk.t.name% @set ".nk.map.%.nk.t.name%=-"
@if not defined .nk.e.%.nk.t.eng% (@goto :eof)
@call :nk.vnum "%.nk.t.ver%"
@set ".nk.t.b="
@call set ".nk.t.b=%%.nk.v.%.nk.t.name%%%"
@if not defined .nk.t.b @set ".nk.t.b=-1"
@if %.nk.vn% LSS %.nk.t.b% (@goto :eof)
@if %.nk.vn% GTR %.nk.t.b% (@set ".nk.v.%.nk.t.name%=%.nk.vn%"&@set ".nk.s.%.nk.t.name%.js="&@set ".nk.s.%.nk.t.name%.ps="&@set ".nk.s.%.nk.t.name%.vbs="&@set ".nk.full.%.nk.t.name%="&@set ".nk.fw.%.nk.t.name%=-1")
@if not defined .nk.t.f @set ".nk.t.f=-"
@set /a ".nk.t.n=0"
@if not "%.nk.t.f%" == "-" @for %%X in (%.nk.t.f:,= %) do @set /a ".nk.t.n+=1"
@set ".nk.t.r=1"
@if "%.nk.t.eng%" == "js" @set ".nk.t.r=3"
@if "%.nk.t.eng%" == "ps" @set ".nk.t.r=2"
@rem the chain goes by speed; the most complete build (ties: the faster one) answers --help
@set ".nk.s.%.nk.t.name%.%.nk.t.eng%=%.nk.t.r%:%.nk.t.k%"
@set /a ".nk.t.w=%.nk.t.n%*10+%.nk.t.r%"
@set ".nk.t.fw="
@call set ".nk.t.fw=%%.nk.fw.%.nk.t.name%%%"
@if not defined .nk.t.fw @set ".nk.t.fw=-1"
@if %.nk.t.w% GTR %.nk.t.fw% (@set ".nk.fw.%.nk.t.name%=%.nk.t.w%"&@set ".nk.full.%.nk.t.name%=%.nk.t.eng%")
@goto :eof

@rem nk.map.chain(var): void, var = .nk.v.<name>; orders the kept builds by weight into .nk.map.<name>
:nk.map.chain
@set ".nk.t.name=%~1"
@set ".nk.t.name=%.nk.t.name:~6%"
@set ".nk.t.c="
@for %%I in (1 2 3) do @call :nk.map.pick
@if defined .nk.t.c @set ".nk.map.%.nk.t.name%=%.nk.t.c%"
@goto :eof
:nk.map.pick
@set ".nk.t.bw=-1"&@set ".nk.t.be="
@for %%E in (js ps vbs) do @call :nk.map.cmp %%E
@if not defined .nk.t.be (@goto :eof)
@call set ".nk.t.x=%%.nk.s.%.nk.t.name%.%.nk.t.be%%%"
@for /f "tokens=1* delims=:" %%A in ("%.nk.t.x%") do @set ".nk.t.key=%%B"
@if defined .nk.t.c (@set ".nk.t.c=%.nk.t.c%|%.nk.t.key%") else (@set ".nk.t.c=%.nk.t.key%")
@set ".nk.s.%.nk.t.name%.%.nk.t.be%="
@goto :eof
:nk.map.cmp
@set ".nk.t.x="
@call set ".nk.t.x=%%.nk.s.%.nk.t.name%.%~1%%"
@if not defined .nk.t.x (@goto :eof)
@for /f "delims=:" %%W in ("%.nk.t.x%") do @if %%W GTR %.nk.t.bw% (@set ".nk.t.bw=%%W"&@set ".nk.t.be=%~1")
@goto :eof

@rem nk.help.one(var): void, var = .nk.map.<name>; prints that package's own help
:nk.help.one
@set ".nk.name=%~1"
@set ".nk.name=%.nk.name:~8%"
@set ".nk.wantfull=1"
@call :nk.resolve
@set ".nk.wantfull="
@if not defined .nk.pay (@goto :eof)
@echo(
@set "NKCMD_VER=%.nk.abi%"&@set "NKCMD_SELF=%.nk.self%"
@call "%.nk.pay%" %.nk.name% --help
@set "NKCMD_VER="&@set "NKCMD_SELF="
@for /f "delims==" %%V in ('@set .%.nk.name%. 2^>NUL') do @set "%%V="
@goto :eof

@rem nk.resolve(): S in env:.nk.pay, the unpacked first build for .nk.name, .nk.rest = the other builds;
@rem on failure .nk.pay is empty and .nk.rc < 0. NKCMD_HOST=js|ps|vbs moves that host's build to the front.
:nk.resolve
@set ".nk.pay="&@set ".nk.k="&@set ".nk.rest="
@call set ".nk.k=%%.nk.map.%.nk.name%%%"
@if not defined .nk.k (@echo nkcmd: "%.nk.name%" is not installed. See: nkcmd pm ls>&2&@set ".nk.rc=-3"&@goto :eof)
@if "%.nk.k%" == "-" (@echo nkcmd: "%.nk.name%" has no build for the script hosts of this system>&2&@set ".nk.rc=-4"&@goto :eof)
@set ".nk.hx=%NKCMD_HOST%"
@if not defined .nk.hx @if defined .nk.wantfull @call set ".nk.hx=%%.nk.full.%.nk.name%%%"
@if defined .nk.hx @call :nk.host
@for /f "tokens=1* delims=|" %%A in ("%.nk.k%") do @(@set ".nk.k=%%A"&@set ".nk.rest=%%B")
@rem falls through into nk.resolve.key: one label jump less on every run
@rem nk.resolve.key(): .nk.k (one key) -> .nk.pay, unpacking it when needed
:nk.resolve.key
@for /f "tokens=1,2 delims==" %%A in ("%.nk.k%") do @(@set ".nk.dir=%%A"&@set ".nk.sha=%%B")
@set ".nk.dir=%.nk.cache%\%.nk.dir:/=~%"
@set ".nk.pay=%.nk.dir%\%.nk.sha%.bat"
@if not exist "%.nk.pay%" @call :nk.unpack
@goto :eof

@rem nk.next(): the next build of .nk.rest into .nk.pay; .nk.again=1 when there is one
:nk.next
@set ".nk.k=%.nk.rest%"&@set ".nk.rest="&@set ".nk.pay="
@for /f "tokens=1* delims=|" %%A in ("%.nk.k%") do @(@set ".nk.k=%%A"&@set ".nk.rest=%%B")
@call :nk.resolve.key
@if defined .nk.pay @set ".nk.again=1"
@goto :eof

@rem nk.host(): reorders .nk.k so that the build for NKCMD_HOST comes first
:nk.host
@set ".nk.t.h="&@set ".nk.t.o="
@for %%K in ("%.nk.k:|=" "%") do @call :nk.host.one "%%~K"
@if not defined .nk.t.h (@goto :eof)
@if defined .nk.t.o (@set ".nk.k=%.nk.t.h%|%.nk.t.o%") else (@set ".nk.k=%.nk.t.h%")
@goto :eof
:nk.host.one
@set ".nk.t.y=%~1"&@set ".nk.t.ye="
@for /f "tokens=2 delims=+=" %%E in ("%~1") do @set ".nk.t.ye=%%E"
@if /i "%.nk.t.ye%" == "%.nk.hx%" (@set ".nk.t.h=%.nk.t.y%"&@goto :eof)
@if defined .nk.t.o (@set ".nk.t.o=%.nk.t.o%|%.nk.t.y%") else (@set ".nk.t.o=%.nk.t.y%")
@goto :eof

@rem nk.unpack(): void, unpacks .nk.k into .nk.pay through a temporary file, checks sha256, renames
:nk.unpack
@if not exist "%.nk.dir%\" @mkdir "%.nk.dir%" 2>NUL
@set ".nk.tmp=%.nk.pay%.%RANDOM%%RANDOM%.tmp"
@set "NKCMD_PREFIX=:nkcmd:%.nk.k%:"
@call :nk.dec
@set "NKCMD_PREFIX="
@if not exist "%.nk.tmp%" (@echo nkcmd: cannot unpack %.nk.k%>&2&@set ".nk.pay="&@set ".nk.rc=-7"&@goto :eof)
@call :nk.hash "%.nk.tmp%"
@if /i not "%.nk.h%" == "%.nk.sha%" (@del /q "%.nk.tmp%" 2>NUL&@echo nkcmd: checksum mismatch for %.nk.k%>&2&@set ".nk.pay="&@set ".nk.rc=-7"&@goto :eof)
@rem a +js build also gets <sha>.js: cscript starts a .bat file ~70 ms slower than the same text as .js
@if /i "%.nk.dir:~-3%" == "+js" (@copy /y "%.nk.tmp%" "%.nk.tmp%.js" >NUL 2>NUL&@move /y "%.nk.tmp%.js" "%.nk.dir%\%.nk.sha%.js" >NUL 2>NUL)
@move /y "%.nk.tmp%" "%.nk.pay%" >NUL 2>NUL
@if exist "%.nk.tmp%" @del /q "%.nk.tmp%" 2>NUL
@goto :eof

@rem nk.dec(): void, base64 lines with prefix NKCMD_PREFIX -> .nk.tmp; JScript, then PowerShell, then certutil
:nk.dec
@set ".nk.dd=%.nk.cache%\core-%.nk.ver%"
@if not exist "%.nk.dd%\dec.js" @call :nk.dec.extract
@if defined .nk.e.js @"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%.nk.dd%\dec.js" "%.nk.self%" "%.nk.tmp%" >NUL 2>NUL
@if exist "%.nk.tmp%" (@goto :eof)
@if defined .nk.e.ps @"%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%.nk.dd%\dec.ps1" "%.nk.self%" "%.nk.tmp%" >NUL 2>NUL
@if exist "%.nk.tmp%" (@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:"%NKCMD_PREFIX%" "%.nk.self%" >"%.nk.tmp%.l"
@(for /f "usebackq tokens=3 delims=:" %%L in ("%.nk.tmp%.l") do @echo(%%L) >"%.nk.tmp%.b"
@"%WinDir%\System32\certutil.exe" -f -decode "%.nk.tmp%.b" "%.nk.tmp%" >NUL 2>NUL
@del /q "%.nk.tmp%.l" "%.nk.tmp%.b" 2>NUL
@goto :eof

@rem nk.dec.extract(): void, writes dec.* and get.* from the ":nkcmd-dec.*:" and ":nkcmd-get.*:" lines of this file
:nk.dec.extract
@if not exist "%.nk.dd%\" @mkdir "%.nk.dd%" 2>NUL
@set ".nk.r=%RANDOM%%RANDOM%"
@for %%X in (dec.ps1 get.ps1 get.js dec.js) do @(
  @(for /f "tokens=1* delims=:" %%A in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-%%X:" "%.nk.self%"') do @echo(%%B) >"%.nk.dd%\%%X.%.nk.r%"
  @move /y "%.nk.dd%\%%X.%.nk.r%" "%.nk.dd%\%%X" >NUL 2>NUL
)
@goto :eof

@rem nk.hash(file): S in env:.nk.h, lower-case sha256 hex or "-"
:nk.hash
@set ".nk.h="
@for /f "skip=1 delims=" %%H in ('@"%WinDir%\System32\certutil.exe" -hashfile "%~1" SHA256 2^>NUL') do @if not defined .nk.h @set ".nk.h=%%H"
@if not defined .nk.h @set ".nk.h=-"
@set ".nk.h=%.nk.h: =%"
@goto :eof

@rem nk.pm.ls.one(key, features): void, prints "<name@version+engine> ACTIVE|FALLBACK|IDLE|NOHOST <features>"
@rem ACTIVE runs first, FALLBACK gets the commands the active build answers with -9, IDLE is an older version
:nk.pm.ls.one
@set ".nk.t.k=%~1"&@set ".nk.t.eng="&@set ".nk.t.f=%~2"
@if not defined .nk.t.f @set ".nk.t.f=-"
@for /f "tokens=1-4 delims=@+=" %%A in ("%~1") do @(@set ".nk.t.id=%%A"&@set ".nk.t.ver=%%B"&@set ".nk.t.eng=%%C")
@set ".nk.t.name=%.nk.t.id%"
@for /f "tokens=2 delims=/" %%N in ("%.nk.t.id%") do @set ".nk.t.name=%%N"
@set ".nk.t.st=IDLE"&@set ".nk.t.b="
@call set ".nk.t.b=%%.nk.map.%.nk.t.name%%%"
@if not defined .nk.t.b @set ".nk.t.b=-"
@for %%K in ("%.nk.t.b:|=" "%") do @if "%%~K" == "%.nk.t.k%" @set ".nk.t.st=FALLBACK"
@for /f "tokens=1 delims=|" %%A in ("%.nk.t.b%") do @if "%%A" == "%.nk.t.k%" @set ".nk.t.st=ACTIVE"
@if not defined .nk.e.%.nk.t.eng% @set ".nk.t.st=NOHOST"
@echo %.nk.t.id%@%.nk.t.ver%+%.nk.t.eng% %.nk.t.st% %.nk.t.f%
@set /a ".nk.rc+=1"
@goto :eof

@rem nk.pm.add.one(key): void, appends one build from .nk.f to .nk.dst; prints "<key> OK|FAIL <.nk.verb> [REASON]"
@rem .nk.expect, when set, is the only id the file may contain (a package from the index)
:nk.pm.add.one
@set /a ".nk.n+=1"
@set ".nk.t.k=%~1"&@set ".nk.t.id="&@set ".nk.t.ver="&@set ".nk.t.eng="&@set ".nk.t.sha="
@for /f "tokens=1-4 delims=@+=" %%A in ("%~1") do @(@set ".nk.t.id=%%A"&@set ".nk.t.ver=%%B"&@set ".nk.t.eng=%%C"&@set ".nk.t.sha=%%D")
@set ".nk.t.show=%.nk.t.id%@%.nk.t.ver%+%.nk.t.eng%"
@if not defined .nk.t.sha (@echo %~1 FAIL %.nk.verb% BAD_HEADER&@set /a ".nk.rc+=1"&@goto :eof)
@if defined .nk.expect @if /i not "%.nk.t.id%" == "%.nk.expect%" (@echo %.nk.t.show% FAIL %.nk.verb% WRONG_ID&@set /a ".nk.rc+=1"&@goto :eof)
@set ".nk.t.ok="
@for %%E in (js ps vbs) do @if "%.nk.t.eng%" == "%%E" @set ".nk.t.ok=1"
@if not defined .nk.t.ok (@echo %.nk.t.show% FAIL %.nk.verb% BAD_ENGINE&@set /a ".nk.rc+=1"&@goto :eof)
@set ".nk.t.name=%.nk.t.id%"
@for /f "tokens=2 delims=/" %%N in ("%.nk.t.id%") do @set ".nk.t.name=%%N"
@for %%R in (pm help nk nkcmd) do @if /i "%.nk.t.name%" == "%%R" @set ".nk.t.ok="
@if not defined .nk.t.ok (@echo %.nk.t.show% FAIL %.nk.verb% RESERVED_NAME&@set /a ".nk.rc+=1"&@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:%.nk.t.k%:" "%.nk.dst%" >NUL 2>NUL && (@echo %.nk.t.show% OK %.nk.verb% PRESENT&@goto :eof)
@set ".nk.t.cf="
@for /f "tokens=2 delims=:@" %%I in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.dst%"') do @call :nk.pm.add.cf "%%I"
@if defined .nk.t.cf (@echo %.nk.t.show% FAIL %.nk.verb% CONFLICT %.nk.t.cf%&@set /a ".nk.rc+=1"&@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd:%.nk.t.k%:" "%.nk.f%" >NUL 2>NUL || (@echo %.nk.t.show% FAIL %.nk.verb% NO_DATA&@set /a ".nk.rc+=1"&@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:%.nk.t.k%:" "%.nk.f%" >>"%.nk.dst%"
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd:%.nk.t.k%:" "%.nk.f%" >>"%.nk.dst%"
@echo %.nk.t.show% OK %.nk.verb%
@goto :eof

@rem nk.pm.add.cf(id): void, sets .nk.t.cf when an installed id has the same name and another owner
:nk.pm.add.cf
@set ".nk.t.cn=%~1"
@for /f "tokens=2 delims=/" %%N in ("%~1") do @set ".nk.t.cn=%%N"
@if /i "%.nk.t.cn%" == "%.nk.t.name%" @if /i not "%~1" == "%.nk.t.id%" @set ".nk.t.cf=%~1"
@goto :eof

@rem ==== network: index, download

@rem nk.ix.fetch(): S in env:.nk.ix, the local copy of the index; empty and .nk.rc=-8 when there is none
:nk.ix.fetch
@set ".nk.ix=%.nk.cache%\index.txt"
@set ".nk.g.url=%NKCMD_INDEX%"
@if not defined .nk.g.url @set ".nk.g.url=https://raw.githubusercontent.com/slnknrr-dev/nkcmd-cli-in-batchfile-for-sysadmin/main/index.txt"
@set ".nk.g.out=%.nk.ix%"
@call :nk.get
@if defined .nk.g.ok (@goto :eof)
@if exist "%.nk.ix%" (@for %%F in ("%.nk.ix%") do @echo nkcmd: cannot download the index; using the copy from %%~tF>&2)
@if exist "%.nk.ix%" (@goto :eof)
@echo nkcmd: cannot download the index %.nk.g.url%>&2
@set ".nk.ix="&@set ".nk.rc=-8"
@goto :eof

@rem nk.ix.get(): finds .nk.want (name or owner/name) in the index: .nk.i.full .nk.i.ver .nk.i.sha .nk.i.url, .nk.expect = local id
:nk.ix.get
@set ".nk.i.ver="&@set ".nk.i.full=%.nk.want%"
@if "%.nk.want:/=%" == "%.nk.want%" @set ".nk.i.full=%.nk.own%/%.nk.want%"
@set ".nk.expect=%.nk.i.full%"
@for /f "tokens=1,2 delims=/" %%O in ("%.nk.i.full%") do @if /i "%%O" == "%.nk.own%" @set ".nk.expect=%%P"
@for /f "usebackq eol=# tokens=1-4" %%A in ("%.nk.ix%") do @if /i "%%A" == "%.nk.i.full%" (@set ".nk.i.ver=%%B"&@set ".nk.i.sha=%%C"&@set ".nk.i.url=%%D")
@goto :eof

@rem nk.dl(): S in env:.nk.f, the downloaded and checked file of .nk.i.*; empty and .nk.why = DOWNLOAD|CHECKSUM on failure
:nk.dl
@if not exist "%.nk.cache%\dl\" @mkdir "%.nk.cache%\dl" 2>NUL
@set ".nk.f=%.nk.cache%\dl\%.nk.i.full:/=~%@%.nk.i.ver%.nkpkg"
@set ".nk.g.url=%.nk.i.url%"&@set ".nk.g.out=%.nk.f%"
@call :nk.get
@if not defined .nk.g.ok (@set ".nk.f="&@set ".nk.why=DOWNLOAD"&@goto :eof)
@call :nk.hash "%.nk.f%"
@if /i not "%.nk.h%" == "%.nk.i.sha%" (@del /q "%.nk.f%" 2>NUL&@set ".nk.f="&@set ".nk.why=CHECKSUM")
@goto :eof

@rem nk.get(): downloads .nk.g.url to .nk.g.out; .nk.g.ok=1 on success. Methods: NKCMD_GET or "curl js ps"
:nk.get
@set ".nk.g.ok="&@set ".nk.g.tmp=%.nk.g.out%.%RANDOM%%RANDOM%.part"
@if not exist "%.nk.dd%\get.js" @call :nk.dec.extract
@set ".nk.g.m=%NKCMD_GET%"
@if not defined .nk.g.m @set ".nk.g.m=curl js ps"
@for %%M in (%.nk.g.m%) do @if not exist "%.nk.g.tmp%" @call :nk.get.%%M 2>NUL
@if not exist "%.nk.g.tmp%" (@goto :eof)
@move /y "%.nk.g.tmp%" "%.nk.g.out%" >NUL 2>NUL
@if exist "%.nk.g.tmp%" (@del /q "%.nk.g.tmp%" 2>NUL&@goto :eof)
@set ".nk.g.ok=1"
@goto :eof
:nk.get.curl
@if exist "%WinDir%\System32\curl.exe" (@"%WinDir%\System32\curl.exe" -fsSL --retry 2 -H "Cache-Control: no-cache" -o "%.nk.g.tmp%" "%.nk.g.url%" >NUL 2>NUL || @del /q "%.nk.g.tmp%" 2>NUL)
@goto :eof
:nk.get.js
@if exist "%WinDir%\System32\cscript.exe" (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%.nk.dd%\get.js" "%.nk.g.url%" "%.nk.g.tmp%" >NUL 2>NUL || @del /q "%.nk.g.tmp%" 2>NUL)
@goto :eof
:nk.get.ps
@if exist "%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" (@"%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%.nk.dd%\get.ps1" "%.nk.g.url%" "%.nk.g.tmp%" >NUL 2>NUL || @del /q "%.nk.g.tmp%" 2>NUL)
@goto :eof

@rem nk.inst(): sets .nk.iv.<id> (number) and .nk.ivs.<id> (text) to the highest installed version of each id
:nk.inst
@for /f "tokens=2 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.self%"') do @call :nk.inst.one "%%K"
@goto :eof
:nk.inst.one
@for /f "tokens=1,2 delims=@+=" %%A in ("%~1") do @(@set ".nk.t.id=%%A"&@set ".nk.t.ver=%%B")
@call :nk.vnum "%.nk.t.ver%"
@set ".nk.t.b="
@call set ".nk.t.b=%%.nk.iv.%.nk.t.id%%%"
@if not defined .nk.t.b @set ".nk.t.b=-1"
@if %.nk.vn% GTR %.nk.t.b% (@set ".nk.iv.%.nk.t.id%=%.nk.vn%"&@set ".nk.ivs.%.nk.t.id%=%.nk.t.ver%")
@goto :eof

@rem nk.vnum(version): N in env:.nk.vn, (major*1000+minor)*1000+patch
:nk.vnum
@set ".nk.vn=0"
@for /f "tokens=1-3 delims=." %%A in ("%~1") do @set /a ".nk.vn=(%%A*1000+%%B)*1000+%%C" 2>NUL
@goto :eof

@rem nk.pm.find.one(name, version, description): prints "<id@version> NEW|INSTALLED|UPDATE <description>"
:nk.pm.find.one
@set ".nk.t.id=%~1"
@for /f "tokens=1,2 delims=/" %%O in ("%~1") do @if /i "%%O" == "%.nk.own%" @set ".nk.t.id=%%P"
@call :nk.vnum "%~2"
@set ".nk.t.iv="
@call set ".nk.t.iv=%%.nk.iv.%.nk.t.id%%%"
@if not defined .nk.t.iv @set ".nk.t.iv=-1"
@set ".nk.t.st=NEW"
@if not "%.nk.t.iv%" == "-1" @set ".nk.t.st=INSTALLED"
@if not "%.nk.t.iv%" == "-1" @if %.nk.vn% GTR %.nk.t.iv% @set ".nk.t.st=UPDATE"
@echo %.nk.t.id%@%~2 %.nk.t.st% %~3
@set /a ".nk.rc+=1"
@goto :eof

@rem nk.pm.up.one(var): var = .nk.ivs.<id>; replaces the builds of <id> in .nk.new by the index version when it is newer
:nk.pm.up.one
@set ".nk.t.uid=%~1"
@set ".nk.t.uid=%.nk.t.uid:~8%"
@set ".nk.t.cur="
@call set ".nk.t.cur=%%.nk.ivs.%.nk.t.uid%%%"
@if not defined .nk.t.cur (@echo %.nk.t.uid% FAIL UP NOT_INSTALLED&@set /a ".nk.rc+=1"&@goto :eof)
@set ".nk.want=%.nk.t.uid%"
@call :nk.ix.get
@if not defined .nk.i.ver (@echo %.nk.t.uid%@%.nk.t.cur% FAIL UP NOT_IN_INDEX&@set /a ".nk.rc+=1"&@goto :eof)
@call :nk.vnum "%.nk.i.ver%"
@set ".nk.t.nv=%.nk.vn%"
@call :nk.vnum "%.nk.t.cur%"
@if %.nk.t.nv% LEQ %.nk.vn% (@echo %.nk.t.uid%@%.nk.t.cur% OK UP CURRENT&@goto :eof)
@call :nk.dl
@if not defined .nk.f (@echo %.nk.t.uid%@%.nk.i.ver% FAIL UP %.nk.why%&@set /a ".nk.rc+=1"&@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:%.nk.expect%@%.nk.i.ver%+" "%.nk.f%" >NUL 2>NUL || (@echo %.nk.t.uid%@%.nk.i.ver% FAIL UP WRONG_ID&@set /a ".nk.rc+=1"&@goto :eof)
@rem drop the old builds of this id from the new file, then append the new ones
@"%WinDir%\System32\findstr.exe" /v /b /l /c:":nkcmd-idx:%.nk.t.uid%@" "%.nk.new%" >"%.nk.new%.1"
@"%WinDir%\System32\findstr.exe" /v /b /l /c:":nkcmd:%.nk.t.uid%@" "%.nk.new%.1" >"%.nk.new%"
@del /q "%.nk.new%.1" 2>NUL
@set ".nk.n=0"
@for /f "tokens=2 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.f%"') do @call :nk.pm.add.one "%%K"
@for /d %%D in ("%.nk.cache%\%.nk.t.uid:/=~%@*") do @rmdir /s /q "%%D" 2>NUL
@set /a ".nk.ups+=1"
@goto :eof

@rem nk.pack.lines(): prints ":nkcmd:<key>:<base64>" lines of up to 60x64 characters
@rem style exception (CODE_STYLE 13): joining lines needs delayed expansion; scoped to this subroutine
:nk.pack.lines
@setlocal EnableDelayedExpansion
@set "l="&@set /a "n=0"
@for /f "usebackq delims=" %%L in ("%.nk.t.e%") do @(
  @set "x=%%L"
  @if not "!x:~0,5!" == "-----" (@set "l=!l!%%L"&@set /a "n+=1")
  @if !n! GEQ 60 (@echo :nkcmd:!.nk.t.k!:!l!&@set "l="&@set /a "n=0")
)
@if defined l @echo :nkcmd:!.nk.t.k!:!l!
@endlocal
@goto :eof

@goto :eof
:nkcmd-help:nkcmd - a command set for Windows in one batch file
:nkcmd-help:
:nkcmd-help:usage:
:nkcmd-help:  nkcmd <command> [args...]          run an installed command
:nkcmd-help:  nkcmd <command> --help             help for one command
:nkcmd-help:  nkcmd -h | --help | -? | /?          this help and help for every installed command
:nkcmd-help:  nkcmd --version
:nkcmd-help:
:nkcmd-help:package manager:
:nkcmd-help:  nkcmd pm find [text]               packages in the index: <name@version> NEW|INSTALLED|UPDATE <description>
:nkcmd-help:  nkcmd pm add <name|owner/name>     download a package from the index and add it to nkcmd itself
:nkcmd-help:  nkcmd pm add <file.nkpkg>          add a package from a local file
:nkcmd-help:  nkcmd pm up [name...]              update installed packages from the index
:nkcmd-help:  nkcmd pm self-update               update nkcmd itself; installed packages are kept
:nkcmd-help:  nkcmd pm ls                        builds: <name@version+host> ACTIVE|FALLBACK|IDLE|NOHOST <features>
:nkcmd-help:  nkcmd pm del <name|owner/name>     remove a package and its cache
:nkcmd-help:  nkcmd pm pack <file> <name> <version> <js|ps|vbs>  >out.nkpkg
:nkcmd-help:
:nkcmd-help:from another batch file always use "call nkcmd ...".
:nkcmd-help:output: one record per line, the key first. errorlevel: see each command; below zero is an nkcmd error:
:nkcmd-help:  -1 bad call  -3 not installed  -4 no script host  -5 unsupported  -6 busy  -7 broken package  -8 no network  -9 no build does this
:nkcmd-help:builds: the fastest one runs first (js, ps, vbs); a command it lacks (-9) goes to the next build;
:nkcmd-help:        --help comes from the build with the most features.
:nkcmd-help:environment: NKCMD_INDEX=<url> another index;  NKCMD_GET=curl|js|ps  download methods to try, in order
:nkcmd-help:             NKCMD_HOST=js|ps|vbs  try the build for this script host first
:nkcmd-dec.js:var a=WScript.Arguments,p=new ActiveXObject("WScript.Shell").Environment("PROCESS")("NKCMD_PREFIX"),b=[],l;
:nkcmd-dec.js:var f=new ActiveXObject("Scripting.FileSystemObject").OpenTextFile(a(0),1);
:nkcmd-dec.js:while(!f.AtEndOfStream){l=f.ReadLine();if(l.substr(0,p.length)==p)b.push(l.substr(p.length));}
:nkcmd-dec.js:f.Close();if(!b.length)WScript.Quit(2);
:nkcmd-dec.js:var x=new ActiveXObject("MSXML2.DOMDocument").createElement("b");x.dataType="bin.base64";x.text=b.join("");
:nkcmd-dec.js:var s=new ActiveXObject("ADODB.Stream");s.Type=1;s.Open();s.Write(x.nodeTypedValue);s.SaveToFile(a(1),2);s.Close();
:nkcmd-dec.ps1:$p=$env:NKCMD_PREFIX;$b=New-Object Text.StringBuilder
:nkcmd-dec.ps1:foreach($l in [IO.File]::ReadAllLines($args[0])){if($l.StartsWith($p)){[void]$b.Append($l.Substring($p.Length))}}
:nkcmd-dec.ps1:if($b.Length -eq 0){exit 2}
:nkcmd-dec.ps1:[IO.File]::WriteAllBytes($args[1],[Convert]::FromBase64String($b.ToString()))
:nkcmd-get.js:var a=WScript.Arguments,u=a(0),x;try{x=new ActiveXObject("MSXML2.XMLHTTP");x.open("GET",u,false);
:nkcmd-get.js:if(/^https?:/i.test(u)){x.setRequestHeader("Cache-Control","no-cache");x.setRequestHeader("Pragma","no-cache");}
:nkcmd-get.js:x.send();if(x.status!=200&&!(x.status==0&&/^file:/i.test(u)))WScript.Quit(1);
:nkcmd-get.js:var s=new ActiveXObject("ADODB.Stream");s.Type=1;s.Open();s.Write(x.responseBody);s.SaveToFile(a(1),2);s.Close();}catch(e){WScript.Quit(1);}
:nkcmd-get.ps1:try{[Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor 3072}catch{}
:nkcmd-get.ps1:try{$w=New-Object Net.WebClient;if($args[0] -match '^https?:'){$w.Headers.Add('Cache-Control','no-cache')};$w.DownloadFile($args[0],$args[1])}catch{exit 1}
