@if (@X)==(@Y) @end /* hello: nkcmd test package, JScript build
@rem hello: nkcmd package, ABI 1..1
@rem nkcmd-features: greet
@if not defined NKCMD_VER (@echo hello - part of nkcmd. Install it with: nkcmd pm add hello.nkpkg>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -1&@goto :eof)
@set /a ".hello.bad=((NKCMD_VER-1)|(1-NKCMD_VER))>>31"
@if not "%.hello.bad%" == "0" (@set ".hello.bad="&@echo hello: needs nkcmd ABI 1>&2&@"%WinDir%\System32\cmd.exe" /D /C exit /b -5&@goto :eof)
@set ".hello.bad="&@set ".hello.leak=1"
@if exist "%~dpn0.js" (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~dpn0.js" %*) else (@"%WinDir%\System32\cscript.exe" //nologo //E:JScript "%~f0" %*)
@goto :eof
*/
var a=WScript.Arguments,n=a.length,w=[];
if(n>1&&a(1)=="--help"){WScript.Echo("hello - test package");WScript.Echo("  hello [words...]   prints HELLO-JS and the words; errorlevel = number of words");WScript.Quit(0);}
if(n>1&&a(1)=="special")WScript.Quit(-9);
for(var i=1;i<n;i++)w.push(a(i));
WScript.Echo("HELLO-JS "+a(0)+(w.length?" "+w.join(" "):""));
WScript.Quit(w.length);
