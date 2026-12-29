# 在 Windows 上編譯，用 Visual Studio（或 Build Tools）的編譯器和微軟自己的 .NET Framework 4.8 參考檔。公開的 exe 是這樣編出來的
# ./build.ps1            → build/Nyanshot.exe
# ./build.ps1 -SelfTest  → build/NyanshotTest.exe
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'; Set-Location $PSScriptRoot; New-Item build -ItemType Directory -Force | Out-Null
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
$ref = "${env:ProgramFiles(x86)}\Reference Assemblies\Microsoft\Framework\.NETFramework\v4.8"; if (-not (Test-Path "$ref\PresentationFramework.dll")) { throw "找不到 .NET Framework 4.8 的參考檔：$ref" }
$a = @('-nologo', '-utf8output', '-codepage:65001', '-langversion:7.3', '-deterministic', '-unsafe', '-nostdlib', '-noconfig', '-target:winexe', '-optimize', '-win32icon:../icon/Nyanshot.ico', '-win32manifest:app.manifest', '-resource:../Resources/words.json,words.json', '-resource:words.json,words.win.json', '-resource:../icon/Nyanshot.ico,icon.ico')
$a += 'mscorlib', 'System', 'System.Core', 'System.Drawing', 'System.Windows.Forms', 'System.Web.Extensions', 'PresentationCore', 'PresentationFramework', 'WindowsBase', 'System.Xaml', 'UIAutomationTypes', 'UIAutomationProvider' | ForEach-Object { "-r:$ref\$_.dll" }
$a += (Get-ChildItem *.cs).Name; if ($SelfTest) { $a += '-define:SELFTEST', '-out:build/NyanshotTest.exe', '../tests/SelfTest.cs' } else { $a += '-out:build/Nyanshot.exe' }
& "$vs\MSBuild\Current\Bin\Roslyn\csc.exe" @a; if ($LASTEXITCODE) { throw '編譯沒過' }
