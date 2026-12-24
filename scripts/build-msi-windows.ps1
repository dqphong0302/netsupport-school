param(
  [string]$BundleDir,
  [string]$OutputDir
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $BundleDir) { $BundleDir = Join-Path $root 'target\Classroom-Console-Windows-x64' }
if (-not $OutputDir) { $OutputDir = Join-Path $root 'target\msi' }
$binDir = Join-Path $root 'target\x86_64-pc-windows-msvc\release'
$pkgDir = Join-Path $root 'packaging\windows'

if (-not (Get-Command wix -ErrorAction SilentlyContinue)) {
  throw 'WiX Toolset v4+ (wix.exe) is required. Install with: dotnet tool install --global wix'
}
New-Item -ItemType Directory -Force $OutputDir | Out-Null

# Ensure Firewall extension is available (ignore error if already installed)
& wix extension add -g WixToolset.Firewall.wixext 2>$null | Out-Null

$studentMsi = Join-Path $OutputDir 'ClassroomStudent-x64.msi'
$teacherMsi = Join-Path $OutputDir 'ClassroomTeacher-x64.msi'

Write-Host "Building $studentMsi ..."
& wix build "$pkgDir\ClassroomStudent.wxs" `
  -ext WixToolset.Firewall.wixext `
  -arch x64 `
  -d "BinDir=$binDir" `
  -d "PackagingDir=$pkgDir" `
  -o $studentMsi
if ($LASTEXITCODE -ne 0) { throw 'ClassroomStudent.msi build failed' }

Write-Host "Building $teacherMsi ..."
& wix build "$pkgDir\ClassroomTeacher.wxs" `
  -ext WixToolset.Firewall.wixext `
  -arch x64 `
  -d "TeacherBundleDir=$BundleDir" `
  -d "PackagingDir=$pkgDir" `
  -o $teacherMsi
if ($LASTEXITCODE -ne 0) { throw 'ClassroomTeacher.msi build failed' }

Write-Host "Built MSIs:"
Get-Item $studentMsi, $teacherMsi | Select-Object Name, Length, FullName | Format-Table -AutoSize
