@rem nkcmd: a command set for Windows in one batch file. Packages live inside this file.
@rem nkcmd 0.1.0, ABI 1. MIT License. https://github.com/slnknrr-dev/nkcmd-cli-in-batchfile
@rem Code style: no setlocal (except where marked), "@" on every line, ".nk.*" variables swept at :nk.exit.
@rem Layout: code first and it never falls through; package lines (":nkcmd...") only below the code.
@set "ERRORLEVEL="
@set ".nk.ver=0.1.0"&@set ".nk.abi=1"&@set ".nk.rc=0"
@rem Hot path has no label jumps but one: on this platform every "call :label" or "goto" costs ~5 ms.
@rem %~f0 has no extension when the command was typed as "nkcmd"
@set ".nk.self=%~f0"
@if "%~x0" == "" @if exist "%~f0.cmd" (@set ".nk.self=%~f0.cmd") else (@if exist "%~f0.bat" @set ".nk.self=%~f0.bat")
@set ".nk.cache=%LOCALAPPDATA%\nkcmd.cli"
@if not defined LOCALAPPDATA @set ".nk.cache=%TEMP%\nkcmd.cli"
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
@call :nk.resolve
@if not defined .nk.pay (@goto nk.exit)
@set "NKCMD_VER=%.nk.abi%"&@set "NKCMD_SELF=%.nk.self%"
@call "%.nk.pay%" %*
@set ".nk.rc=%ERRORLEVEL%"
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
@echo nkcmd: unknown pm command "%~2". See: nkcmd --help>&2
@set ".nk.rc=-1"
@goto nk.exit

:nk.pm.ls
@set ".nk.rc=0"
@for /f "tokens=2 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.self%"') do @call :nk.pm.ls.one "%%K"
@goto nk.exit

:nk.pm.add
@if "%~3" == "" (@echo usage: nkcmd pm add ^<file.nkpkg^>>&2&@set ".nk.rc=-1"&@goto nk.exit)
@set ".nk.f=%~f3"
@if not exist "%~f3" (@echo nkcmd: no such file: %3>&2&@set ".nk.rc=-1"&@goto nk.exit)
@mkdir "%.nk.cache%\lock" 2>NUL || (@echo nkcmd: another pm command is running ^(%.nk.cache%\lock^)>&2&@set ".nk.rc=-6"&@goto nk.exit)
@set ".nk.rc=0"&@set ".nk.n=0"
@for /f "tokens=2 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.f%"') do @call :nk.pm.add.one "%%K"
@if "%.nk.n%" == "0" (@echo nkcmd: not a package: %3>&2&@set ".nk.rc=-1")
@rmdir "%.nk.cache%\lock" 2>NUL
@goto nk.exit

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
@set ".nk.t.e=%TEMP%\nkcmd-pack-%RANDOM%%RANDOM%.b64"
@"%WinDir%\System32\certutil.exe" -f -encode "%~f3" "%.nk.t.e%" >NUL 2>NUL
@if not exist "%.nk.t.e%" (@echo nkcmd: cannot encode %3>&2&@set ".nk.rc=-4"&@goto nk.exit)
@echo :nkcmd-idx:%.nk.t.k%:%.nk.t.z%
@call :nk.pack.lines
@del /q "%.nk.t.e%" 2>NUL
@set ".nk.rc=0"
@goto nk.exit

@rem ---- single exit: one child cmd sweeps .nk.* and .<package>.*; exit /b also reaches "cmd /c nkcmd ..."
:nk.exit
@if not defined .nk.rc @set ".nk.rc=0"
@(for /f "delims==" %%V in ('@set . 2^>NUL') do @for /f "delims=." %%P in ("%%V") do @if "%%P" == "nk" (@set "%%V=") else @if "%%P" == "%.nk.name%" @set "%%V=")&@set "ERRORLEVEL="&@exit /b %.nk.rc%

@rem ==== subroutines: each is called only from lines above it (labels are searched forward first)

@rem nk.map.build(): void, writes the map (lines "variable=value"): best version per name, engines js > ps > vbs
:nk.map.build
@if not exist "%.nk.cache%\" @mkdir "%.nk.cache%" 2>NUL
@if exist "%WinDir%\System32\cscript.exe" (
  @if exist "%WinDir%\System32\jscript.dll" @set ".nk.e.js=1"
  @if exist "%WinDir%\System32\vbscript.dll" @set ".nk.e.vbs=1"
)
@if exist "%WinDir%\System32\WindowsPowerShell\v1.0\powershell.exe" @set ".nk.e.ps=1"
@for /f "tokens=2 delims=:" %%K in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.self%"') do @call :nk.map.add "%%K"
@del /q "%.nk.cache%\map-*.txt" 2>NUL
@set ".nk.t=%.nk.map%.%RANDOM%.tmp"
@(
  @for %%E in (js ps vbs) do @if defined .nk.e.%%E @echo .nk.e.%%E=1
  @for /f "tokens=1* delims==" %%A in ('@set .nk.map. 2^>NUL') do @echo %%A=%%B
) >"%.nk.t%"
@move /y "%.nk.t%" "%.nk.map%" >NUL 2>NUL
@if exist "%.nk.t%" @del /q "%.nk.t%" 2>NUL
@goto :eof

@rem nk.map.add(key): void, key = [owner/]name@version+engine=sha256
:nk.map.add
@set ".nk.t.k=%~1"&@set ".nk.t.eng="&@set ".nk.t.s=0"
@for /f "tokens=1-4 delims=@+=" %%A in ("%~1") do @(@set ".nk.t.id=%%A"&@set ".nk.t.ver=%%B"&@set ".nk.t.eng=%%C")
@if not defined .nk.t.eng (@goto :eof)
@set ".nk.t.name=%.nk.t.id%"
@for /f "tokens=2 delims=/" %%N in ("%.nk.t.id%") do @set ".nk.t.name=%%N"
@if not defined .nk.map.%.nk.t.name% @set ".nk.map.%.nk.t.name%=-"
@if not defined .nk.e.%.nk.t.eng% (@goto :eof)
@set ".nk.t.r=0"
@if "%.nk.t.eng%" == "js" @set ".nk.t.r=3"
@if "%.nk.t.eng%" == "ps" @set ".nk.t.r=2"
@if "%.nk.t.eng%" == "vbs" @set ".nk.t.r=1"
@for /f "tokens=1-3 delims=." %%A in ("%.nk.t.ver%") do @set /a ".nk.t.s=((%%A*1000+%%B)*1000+%%C)*10+%.nk.t.r%" 2>NUL
@set ".nk.t.b="
@call set ".nk.t.b=%%.nk.s.%.nk.t.name%%%"
@if not defined .nk.t.b @set ".nk.t.b=-1"
@if %.nk.t.s% GTR %.nk.t.b% (@set ".nk.s.%.nk.t.name%=%.nk.t.s%"&@set ".nk.map.%.nk.t.name%=%.nk.t.k%")
@goto :eof

@rem nk.help.one(var): void, var = .nk.map.<name>; prints that package's own help
:nk.help.one
@set ".nk.name=%~1"
@set ".nk.name=%.nk.name:~8%"
@call :nk.resolve
@if not defined .nk.pay (@goto :eof)
@echo(
@set "NKCMD_VER=%.nk.abi%"&@set "NKCMD_SELF=%.nk.self%"
@call "%.nk.pay%" %.nk.name% --help
@set "NKCMD_VER="&@set "NKCMD_SELF="
@for /f "delims==" %%V in ('@set .%.nk.name%. 2^>NUL') do @set "%%V="
@goto :eof

@rem nk.resolve(): S in env:.nk.pay, the unpacked file for .nk.name; on failure .nk.pay is empty and .nk.rc < 0
:nk.resolve
@set ".nk.pay="&@set ".nk.k="
@call set ".nk.k=%%.nk.map.%.nk.name%%%"
@if not defined .nk.k (@echo nkcmd: "%.nk.name%" is not installed. See: nkcmd pm ls>&2&@set ".nk.rc=-3"&@goto :eof)
@if "%.nk.k%" == "-" (@echo nkcmd: "%.nk.name%" has no build for the script hosts of this system>&2&@set ".nk.rc=-4"&@goto :eof)
@for /f "tokens=1,2 delims==" %%A in ("%.nk.k%") do @(@set ".nk.dir=%%A"&@set ".nk.sha=%%B")
@set ".nk.dir=%.nk.cache%\%.nk.dir:/=~%"
@set ".nk.pay=%.nk.dir%\%.nk.sha%.bat"
@if not exist "%.nk.pay%" @call :nk.unpack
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

@rem nk.dec.extract(): void, writes dec.js and dec.ps1 from the ":nkcmd-dec.*:" lines of this file
:nk.dec.extract
@if not exist "%.nk.dd%\" @mkdir "%.nk.dd%" 2>NUL
@set ".nk.r=%RANDOM%%RANDOM%"
@(for /f "tokens=1* delims=:" %%A in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-dec.ps1:" "%.nk.self%"') do @echo(%%B) >"%.nk.dd%\dec.ps1.%.nk.r%"
@move /y "%.nk.dd%\dec.ps1.%.nk.r%" "%.nk.dd%\dec.ps1" >NUL 2>NUL
@(for /f "tokens=1* delims=:" %%A in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-dec.js:" "%.nk.self%"') do @echo(%%B) >"%.nk.dd%\dec.js.%.nk.r%"
@move /y "%.nk.dd%\dec.js.%.nk.r%" "%.nk.dd%\dec.js" >NUL 2>NUL
@goto :eof

@rem nk.hash(file): S in env:.nk.h, lower-case sha256 hex or "-"
:nk.hash
@set ".nk.h="
@for /f "skip=1 delims=" %%H in ('@"%WinDir%\System32\certutil.exe" -hashfile "%~1" SHA256 2^>NUL') do @if not defined .nk.h @set ".nk.h=%%H"
@if not defined .nk.h @set ".nk.h=-"
@set ".nk.h=%.nk.h: =%"
@goto :eof

@rem nk.pm.ls.one(key): void, prints "<name@version+engine> <ACTIVE|IDLE|NOHOST>", counts in .nk.rc
:nk.pm.ls.one
@set ".nk.t.k=%~1"&@set ".nk.t.eng="
@for /f "tokens=1-4 delims=@+=" %%A in ("%~1") do @(@set ".nk.t.id=%%A"&@set ".nk.t.ver=%%B"&@set ".nk.t.eng=%%C")
@set ".nk.t.name=%.nk.t.id%"
@for /f "tokens=2 delims=/" %%N in ("%.nk.t.id%") do @set ".nk.t.name=%%N"
@set ".nk.t.st=IDLE"
@call set ".nk.t.b=%%.nk.map.%.nk.t.name%%%"
@if "%.nk.t.b%" == "%.nk.t.k%" @set ".nk.t.st=ACTIVE"
@if not defined .nk.e.%.nk.t.eng% @set ".nk.t.st=NOHOST"
@echo %.nk.t.id%@%.nk.t.ver%+%.nk.t.eng% %.nk.t.st%
@set /a ".nk.rc+=1"
@goto :eof

@rem nk.pm.add.one(key): void, appends one package build from .nk.f; prints "<key> OK|FAIL ADD [REASON]"
:nk.pm.add.one
@set /a ".nk.n+=1"
@set ".nk.t.k=%~1"&@set ".nk.t.id="&@set ".nk.t.ver="&@set ".nk.t.eng="&@set ".nk.t.sha="
@for /f "tokens=1-4 delims=@+=" %%A in ("%~1") do @(@set ".nk.t.id=%%A"&@set ".nk.t.ver=%%B"&@set ".nk.t.eng=%%C"&@set ".nk.t.sha=%%D")
@set ".nk.t.show=%.nk.t.id%@%.nk.t.ver%+%.nk.t.eng%"
@if not defined .nk.t.sha (@echo %~1 FAIL ADD BAD_HEADER&@set /a ".nk.rc+=1"&@goto :eof)
@set ".nk.t.ok="
@for %%E in (js ps vbs) do @if "%.nk.t.eng%" == "%%E" @set ".nk.t.ok=1"
@if not defined .nk.t.ok (@echo %.nk.t.show% FAIL ADD BAD_ENGINE&@set /a ".nk.rc+=1"&@goto :eof)
@set ".nk.t.name=%.nk.t.id%"
@for /f "tokens=2 delims=/" %%N in ("%.nk.t.id%") do @set ".nk.t.name=%%N"
@for %%R in (pm help nk) do @if /i "%.nk.t.name%" == "%%R" @set ".nk.t.ok="
@if not defined .nk.t.ok (@echo %.nk.t.show% FAIL ADD RESERVED_NAME&@set /a ".nk.rc+=1"&@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:%.nk.t.k%:" "%.nk.self%" >NUL 2>NUL && (@echo %.nk.t.show% OK ADD PRESENT&@goto :eof)
@set ".nk.t.cf="
@for /f "tokens=2 delims=:@" %%I in ('@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:" "%.nk.self%"') do @call :nk.pm.add.cf "%%I"
@if defined .nk.t.cf (@echo %.nk.t.show% FAIL ADD CONFLICT %.nk.t.cf%&@set /a ".nk.rc+=1"&@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd:%.nk.t.k%:" "%.nk.f%" >NUL 2>NUL || (@echo %.nk.t.show% FAIL ADD NO_DATA&@set /a ".nk.rc+=1"&@goto :eof)
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd-idx:%.nk.t.k%:" "%.nk.f%" >>"%.nk.self%"
@"%WinDir%\System32\findstr.exe" /b /l /c:":nkcmd:%.nk.t.k%:" "%.nk.f%" >>"%.nk.self%"
@echo %.nk.t.show% OK ADD
@goto :eof

@rem nk.pm.add.cf(id): void, sets .nk.t.cf when an installed id has the same name and another owner
:nk.pm.add.cf
@set ".nk.t.cn=%~1"
@for /f "tokens=2 delims=/" %%N in ("%~1") do @set ".nk.t.cn=%%N"
@if /i "%.nk.t.cn%" == "%.nk.t.name%" @if /i not "%~1" == "%.nk.t.id%" @set ".nk.t.cf=%~1"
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
:nkcmd-help:  nkcmd pm ls                        installed builds: <name@version+host> ACTIVE|IDLE|NOHOST
:nkcmd-help:  nkcmd pm add <file.nkpkg>          add the package lines of a file to nkcmd itself
:nkcmd-help:  nkcmd pm del <name|owner/name>     remove a package and its cache
:nkcmd-help:  nkcmd pm pack <file> <name> <version> <js|ps|vbs>  >out.nkpkg
:nkcmd-help:
:nkcmd-help:from another batch file always use "call nkcmd ...".
:nkcmd-help:output: one record per line, the key first. errorlevel: see each command; below zero is an nkcmd error:
:nkcmd-help:  -1 bad call   -3 not installed   -4 no script host   -5 unsupported   -6 busy   -7 broken package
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
