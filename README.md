# nkcmd: a command set for Windows in one batch file

`nkcmd.cmd` is a single batch file, in the spirit of nircmd but with no `.exe`. Commands come as packages, and the packages live **inside the file itself**: `nkcmd pm add` appends them, `nkcmd pm del` removes them. Copy one file to a machine and every command you added comes with it.

Packages are written in batch, JScript, PowerShell or VBScript and use only what Windows already has. nkcmd picks the best build for the system it runs on.

| | |
|---|---|
| version | 0.3.0 |
| package ABI | 1 |
| runs on | Windows 7 SP1 and newer (tested on Windows 11) |
| needs | `cmd.exe`, `findstr`, `certutil`; JScript, PowerShell or VBScript for the packages; `curl`, JScript or PowerShell for downloads |

## Get it

Download [`nkcmd.cmd`](https://raw.githubusercontent.com/slnknrr-dev/nkcmd-cli-in-batchfile-for-sysadmin/main/nkcmd.cmd) (no packages, updates itself) or `nkcmd-full.cmd` from the release [full](https://github.com/slnknrr-dev/nkcmd-cli-in-batchfile-for-sysadmin/releases/tag/full) (every package of this project already inside). Put it anywhere on `PATH`.

## Use

```
nkcmd <command> [args...]           run an installed command
nkcmd <command> --help              help for one command
nkcmd --help                        help for nkcmd and for every installed command
nkcmd --version

nkcmd pm find [text]                packages in the index: <name@version> NEW|INSTALLED|UPDATE <description>
nkcmd pm add <name|owner/name>      download a package from the index and add it to nkcmd itself
nkcmd pm add <file.nkpkg>           add a package from a local file
nkcmd pm up [name...]               update installed packages from the index
nkcmd pm self-update                update nkcmd itself; installed packages are kept
nkcmd pm ls                         builds: <name@version+host> ACTIVE|FALLBACK|IDLE|NOHOST <features>
nkcmd pm del <name|owner/name>      remove a package and its cache
nkcmd pm pack <file> <name> <version> <js|ps|vbs> >out.nkpkg
```

Example with the [cdrom](https://github.com/slnknrr-dev/cdromapi-lib-in-batchfile-for-pm_nkcmd) package:

```
> nkcmd pm add cdrom
cdrom@0.1.0+js OK ADD

> nkcmd cdrom c: e: state
C:\ NOTCDROM
E:\ LOADED
```

### From another batch file

Always use `call`, or control does not come back to your script:

```bat
call nkcmd cdrom d:
if errorlevel 1 echo D: is a CD/DVD drive
```

`for /f` reads the output but loses the errorlevel. Take the errorlevel from a direct `call`.

### Output and errorlevel

- One record per line, the key first (`D:\ LOADED`), English upper-case words, nothing else on stdout. Messages go to stderr.
- Each command says in its help what its errorlevel means: a count of lines, a bit mask of states, a value, or a number of failures.
- **Below zero is an error of nkcmd itself:**

| errorlevel | meaning |
|---|---|
| -1 | bad call |
| -3 | the command is not installed |
| -4 | no build for the script hosts of this system |
| -5 | not supported (by this build or this Windows) |
| -6 | another `pm` command is running |
| -7 | broken package (checksum mismatch or cannot unpack) |
| -8 | no network and no saved copy of the index |
| -9 | no installed build of the package does this command |

`pm add`, `pm up` and `pm self-update` print one line per package build, `<name@version+host> OK|FAIL ADD|UP [REASON]`, and their errorlevel is the number of failures. `pm find` and `pm ls` return the number of lines.

### Environment

| variable | effect |
|---|---|
| `NKCMD_INDEX` | another index URL (a mirror, or `file:///…` for offline use) |
| `NKCMD_GET` | download methods to try, in order: `curl`, `js` (MSXML2.XMLHTTP), `ps` (PowerShell). Default: `curl js ps` |
| `NKCMD_HOST` | `js`, `ps` or `vbs`: run the build for this script host first (for speed, or to test one build) |

## Compared with nircmd

nircmd is the closest tool: one `.exe` with more than a hundred actions. nkcmd covers its most used ones with the packages of this project, adds commands that read the state of the system, and prints it in a form a script can parse. nircmd starts faster and still has more actions.

| nircmd | nkcmd |
|---|---|
| `setsysvolume`, `changesysvolume` | `audio volume <0..100\|+N\|-N>` (`--mic` for the microphone) |
| `mutesysvolume 1\|0\|2` | `audio mute\|unmute\|toggle` |
| `setdefaultsounddevice` | `audio default <n\|name text>` |
| `setappvolume`, `changeappvolume` | `audio app <process\|pid> volume <0..100\|+N\|-N>` |
| `muteappvolume` | `audio app <process\|pid> mute\|unmute\|toggle` (not on Windows 11 26H1) |
| `mediaplay`, `beep` | `audio play <file.wav>` (PCM wav only) |
| `cdrom open\|close` | `cdrom [drive...] eject\|close` |
| `clipboard set\|clear` | `clipboard set\|clear` |
| `monitor off\|on`, `setbrightness` | `monitor off\|on`, `monitor brightness <0..100>` |
| `exitwin poweroff\|reboot\|logoff`, `standby`, `hibernate`, `lockws` | `powoff shutdown\|reboot\|logoff\|sleep\|hibernate\|lock` |
| `killprocess`, `setprocesspriority`, `waitprocess` | `process <name\|pid> kill\|priority\|wait` |
| `regsetval`, `regdelval`, `regdelkey` | `registry set\|del` |
| `savescreenshot`, `savescreenshotfull` | `screenshot <out> [monitor <n>\|region ...]` |
| `service start\|stop\|restart` | `service <name> start\|stop\|restart` |
| `shortcut`, `urlshortcut` | `shortcut <out.lnk\|out.url> ...` |
| `speak text` | `tts <text>` |
| `elevate` | `uac elevate <command>` |
| `infobox`, `qbox`, `trayballoon` | `ui msgbox`, `ui toast` |
| `win activate\|min\|max\|normal\|hide\|show\|close\|settopmost` | `win <hwnd\|pid\|title> activate\|min\|max\|restore\|hide\|show\|close\|top\|untop` |
| `sendkeypress` | `win sendkeys` (WScript SendKeys syntax) |

Only in nkcmd: the lists and states behind these actions (`audio` devices and apps, `muted`, `cdrom state`, `clipboard` text and copied files, `monitor` layout, `powoff battery`, `process` list, `registry get\|type\|exists\|ls`, `service` states and `wait`, `win` list and `wait`, `uac` and `uac level`, `shortcut read`, `tts voices`), and the packages `datetime` (ISO 8601, epoch, add, diff) and `file` (size, hash, locked, touch, 8.3 names). `ui` also asks for text, files and folders.

Not in nkcmd yet: display resolution (`setdisplay`), the mouse (`movecursor`, `sendmouse`), window size, position and transparency, the recycle bin, ini files, the screen saver.

## How it works

```
nkcmd.cmd
  code ... ends with exit /b          never falls through into the data
  :nkcmd-idx:cdrom@0.1.0+js=<sha256>:<bytes>
  :nkcmd:cdrom@0.1.0+js=<sha256>:<base64, up to 60x64 characters>
  :nkcmd:...
```

- **Package lines are batch labels**: cmd never runs them. `pm add` appends only lines that start with `:nkcmd-idx:` or `:nkcmd:`, so adding a package cannot add code to nkcmd itself.
- **Appending is safe while the file runs**: cmd reads a batch file by offset, and the data sits after the last line of code. `pm del` writes a new file and swaps it in after the running batch context has been left.
- **Names:** `name` for packages of this project, `owner/name` for others. A name cannot be added twice by different owners.
- **First run of a command** unpacks its build into `%LOCALAPPDATA%\nkcmd.cli\<name>@<version>+<host>\<sha256>.bat` and checks the SHA-256. Later runs use the cache. Decoding uses JScript, then PowerShell, then `certutil`.
- **Choice of build: the fastest one that can do it.** The highest version wins. Its builds form a chain by speed: JScript, then PowerShell, then VBScript (JScript starts fastest; VBScript is being removed from Windows). When a build answers a command with -9 ("not in this build"), nkcmd runs the same call with the next one, so a command missing from the fast build still works. `--help` comes from the build that declares the most features, so it lists every command. `nkcmd pm ls` shows the chain (ACTIVE, then FALLBACK) and the features of each build. Only builds written in the file itself are used, never other folders of the cache.
- **The map** of name to build is cached per size and time of `nkcmd.cmd`, so a normal run does not search the file.

## Writing a package

A package is one batch file. nkcmd calls it as `call <file> <command> [args...]` (or `<.name.method> [args...]`) with:

| variable | value |
|---|---|
| `NKCMD_VER` | the package ABI of nkcmd (now 1) |
| `NKCMD_SELF` | the full path of `nkcmd.cmd` |

The package:

1. exits with -1 and a short help on stderr when `NKCMD_VER` is not set (run without nkcmd);
2. checks the ABI without external programs and exits with -5 when it does not fit:
   ```bat
   @set /a ".name.bad=((NKCMD_VER-1)|(1-NKCMD_VER))>>31"
   ```
3. declares what it can do in a line of its own: `@rem nkcmd-features: list state eject` (`pm pack` copies it into the index line; `pm ls` shows it, and the build with the most features answers `--help`);
4. answers a command it does not have with exit code -9 and no output, so nkcmd can pass the call to another build;
5. keeps its variables under `.name.*`: nkcmd clears them after the call;
6. follows the output rules above and documents its errorlevel in `--help`.

A JScript build is a batch/JScript hybrid. nkcmd also writes `<sha256>.js` next to it, because cscript starts a `.js` file about 70 ms faster than a `.bat` file:

```bat
@if (@X)==(@Y) @end /* name: what it does
...checks...
@if exist "%~dpn0.js" (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~dpn0.js" %*) else (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~f0" %*)
@goto :eof
*/
// JScript from here
```

Build the package file and add it:

```bat
nkcmd pm pack src\name.js.bat name 0.1.0 js >dist\name.nkpkg
nkcmd pm add dist\name.nkpkg
```

Keep batch files with CRLF line ends (`.gitattributes`: `*.cmd -text`, `*.bat -text`): with LF, cmd cannot find labels.

## Publishing a package

1. A GitHub repository with the topic **`nkcmd-package`**.
2. A release whose assets include one `*.nkpkg` file. All builds in it have the same version and one id:
   - packages of this project use the short id (`cdrom`);
   - everyone else uses `owner/name`, where `owner` is the GitHub owner of the repository. Users install it as `nkcmd pm add owner/name`.
3. The index picks the latest release up within 15 minutes, or at once if the release sends a `repository_dispatch` (`event_type: nkcmd-package`) to this repository. See `.github/workflows/release.yml` in the cdrom repository for a complete example.

The index (`index.txt` on `main`, rebuilt by `.github/workflows/index.yml`) checks every package before listing it: only package lines, the owner's own namespace, and each build decodes to its SHA-256. A short name belongs to one owner: when nkcmd already has `hello`, `someone/hello` is refused.

```
# nkcmd package index. Fields: name version sha256 url description
nkcmd 0.2.0 <sha256 of nkcmd.cmd> https://raw.githubusercontent.com/.../main/nkcmd.cmd
slnknrr-dev/cdrom 0.1.0 <sha256 of the .nkpkg> https://github.com/.../releases/download/v0.1.0/cdrom.nkpkg CD/DVD drives
```

Build it locally with `tools\build-index.ps1` (Windows PowerShell 5.1 or PowerShell 7).

## Tests

```bat
tests\test-core.cmd       :: core and the local package manager
tests\test-net.cmd        :: index, find, add, up, self-update, download methods, the index builder (file:// URLs, no network)
```

The errorlevel is the number of failed checks. The tests run on a copy of `nkcmd.cmd` in `%TEMP%` with their own `LOCALAPPDATA`. `.github/workflows/test.yml` runs both on Windows.

## License

MIT, see [LICENSE](LICENSE).
