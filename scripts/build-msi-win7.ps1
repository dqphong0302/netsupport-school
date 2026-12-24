param(
  [string]$Win7Dir,
  [string]$OutputDir
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Win7Dir) { $Win7Dir = Join-Path $root 'dist\student-win7' }
if (-not $OutputDir) { $OutputDir = Join-Path $root 'target\msi' }
$pkgDir = Join-Path $root 'packaging\windows'

if (-not (Test-Path "$Win7Dir\ClassroomStudent.exe")) {
  throw "Missing $Win7Dir\ClassroomStudent.exe. Build it first with scripts/build-student-win7.sh"
}
# Auto-bundle d3dcompiler_47.dll from Windows SDK or System32 if not already present.
if (-not (Test-Path "$Win7Dir\d3dcompiler_47.dll")) {
  foreach ($cand in @(
    'C:\Program Files (x86)\Windows Kits\10\Redist\D3D\x64\d3dcompiler_47.dll',
    'C:\Windows\System32\d3dcompiler_47.dll'
  )) {
    if (Test-Path $cand) {
      Copy-Item $cand "$Win7Dir\d3dcompiler_47.dll" -Force
      break
    }
  }
}
if (-not (Test-Path "$Win7Dir\d3dcompiler_47.dll")) {
  throw "d3dcompiler_47.dll not found; copy it into $Win7Dir first"
}

New-Item -ItemType Directory -Force $OutputDir | Out-Null
$outMsi = Join-Path $OutputDir 'ClassroomStudent-Win7-x64.msi'
Write-Host "Building $outMsi ..."
& wix build "$pkgDir\ClassroomStudentWin7.wxs" `
  -arch x64 `
  -d "Win7Dir=$Win7Dir" `
  -d "PackagingDir=$pkgDir" `
  -o $outMsi
if ($LASTEXITCODE -ne 0) { throw 'ClassroomStudent-Win7-x64.msi build failed' }
Get-Item $outMsi | Select-Object Name, @{N='SizeMB';E={[math]::Round($_.Length/1MB,2)}}, FullName | Format-Table -AutoSize
