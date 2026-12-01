@echo off
rem Builds Pelican.exe and "Pelican Setup.exe" into the Pelican folder from PelicanLauncher.cs, with the C# compiler
rem that is part of Windows (.NET Framework 4): nothing to install.
setlocal
set CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
if not exist "%CSC%" set CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe
set ROOT=%~dp0..\..
"%CSC%" /nologo /target:winexe /optimize+ /r:System.Windows.Forms.dll /out:"%ROOT%\Pelican.exe" "%~dp0PelicanLauncher.cs" || exit /b 1
"%CSC%" /nologo /target:winexe /optimize+ /define:SETUP /r:System.Windows.Forms.dll /out:"%ROOT%\Pelican Setup.exe" "%~dp0PelicanLauncher.cs" || exit /b 1
echo Built Pelican.exe and "Pelican Setup.exe".
