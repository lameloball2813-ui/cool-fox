@echo off
rem Builds Pelican.exe and "Pelican Setup.exe" into the Pelican folder from PelicanLauncher.cs, with the C# compiler
rem that is part of Windows (.NET Framework 4): nothing to install.
setlocal
set CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe
set ROOT=%~dp0..\..
set REFS=/r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll /r:Microsoft.CSharp.dll /r:System.Core.dll
"%CSC%" /nologo /target:winexe /optimize+ %REFS% /out:"%ROOT%\Pelican.exe" "%~dp0PelicanLauncher.cs" || exit /b 1
"%CSC%" /nologo /target:winexe /optimize+ /define:SETUP %REFS% /out:"%ROOT%\Pelican Setup.exe" "%~dp0PelicanLauncher.cs" || exit /b 1
echo Built Pelican.exe and "Pelican Setup.exe".
