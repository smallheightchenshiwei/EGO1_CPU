# =====================================================================
#  run_xsim.ps1 - batch-run all Testbenches with Vivado 2019.1 xsim
#
#  Usage (from anywhere):
#      powershell -ExecutionPolicy Bypass -File sim\run_xsim.ps1
#      powershell -ExecutionPolicy Bypass -File sim\run_xsim.ps1 -Tests tb_pipeline_cpu
#
#  Notes:
#    * Looks for Vivado 2019.1 under D:\Xilinx or C:\Xilinx;
#    * Compiles every rtl/*.v and sim/tb_*.v;
#    * Full per-test output is stored in sim/xsim_work/logs/<test>.log;
#    * Only runs simulation and counts PASS/FAIL lines; test content untouched.
# =====================================================================
param(
    [string[]]$Tests = @()
)

$ErrorActionPreference = 'Continue'

# Allow comma-separated test list when invoked through powershell -File
if ($Tests.Count -eq 1 -and $Tests[0] -match ',') {
    $Tests = $Tests[0].Split(',') | ForEach-Object { $_.Trim() }
}

$simDir = $PSScriptRoot
$root   = Split-Path -Parent $simDir
$work   = Join-Path $simDir 'xsim_work'
$logs   = Join-Path $work 'logs'

function Find-VivadoBin {
    $candidates = @(
        'D:\Xilinx\Vivado\2019.1\bin',
        'C:\Xilinx\Vivado\2019.1\bin',
        'E:\Xilinx\Vivado\2019.1\bin'
    )
    foreach ($c in $candidates) {
        if (Test-Path (Join-Path $c 'xvlog.bat')) { return $c }
    }
    $cmd = Get-Command xvlog.bat -ErrorAction SilentlyContinue
    if ($cmd) { return (Split-Path -Parent $cmd.Source) }
    throw 'Vivado 2019.1 xvlog.bat not found.'
}

$vbin = Find-VivadoBin
$xelab = Join-Path $vbin 'xelab.bat'
$xsim  = Join-Path $vbin 'xsim.bat'

New-Item -ItemType Directory -Force -Path $work | Out-Null
New-Item -ItemType Directory -Force -Path $logs | Out-Null

if ($Tests.Count -eq 0) {
    $Tests = Get-ChildItem (Join-Path $simDir 'tb_*.v') |
             ForEach-Object { $_.BaseName }
}

$rtl = Get-ChildItem (Join-Path $root 'rtl\*.v') | ForEach-Object { $_.FullName }
$tbs = Get-ChildItem (Join-Path $simDir 'tb_*.v') | ForEach-Object { $_.FullName }

Push-Location $work
Write-Host '== Compile RTL and Testbenches =='
& (Join-Path $vbin 'xvlog.bat') ($rtl + $tbs) 2>&1 | Out-File -Encoding utf8 (Join-Path $logs '_compile.log')
$compileOk = ($LASTEXITCODE -eq 0)
if (-not $compileOk) {
    Write-Host 'Compile failed, see sim\xsim_work\logs\_compile.log'
    Get-Content (Join-Path $logs '_compile.log') | Select-Object -Last 30
    Pop-Location
    exit 1
}

$summary = @()
foreach ($t in $Tests) {
    $log = Join-Path $logs ($t + '.log')
    Write-Host "== Run $t =="
    & $xelab $t -s $t --timescale 1ns/1ps 2>&1 | Out-File -Encoding utf8 (Join-Path $logs ($t + '_elab.log'))
    if ($LASTEXITCODE -ne 0) {
        Write-Host "   ELAB FAIL: $t"
        $summary += [pscustomobject]@{ Test = $t; Status = 'ELAB_FAIL'; Pass = 0; Fail = 0; Log = $log }
        continue
    }
    & $xsim $t -runall 2>&1 | Out-File -Encoding utf8 $log
    $text = Get-Content -Encoding UTF8 $log -Raw
    $pass = 0; $fail = 0

    # Format 1: "Total tests: N" + "Errors: N" (decoder / divider / branch_unit)
    $mt = [regex]::Match($text, '(?im)^\s*Total tests\s*:\s*(\d+)')
    $me = [regex]::Match($text, '(?im)^\s*Errors\s*:\s*(\d+)')
    # Format 2: "PASS = N" / "FAIL = N" (single-cycle, pipeline, alu, data_ram)
    $mp = [regex]::Match($text, '(?im)^\s*PASS\s*[:=]\s*(\d+)\s*$')
    $mf = [regex]::Match($text, '(?im)^\s*FAIL\s*[:=]\s*(\d+)\s*$')

    if ($mt.Success -and $me.Success) {
        $total = [int]$mt.Groups[1].Value
        $errs  = [int]$me.Groups[1].Value
        $pass  = $total - $errs
        $fail  = $errs
    }
    elseif ($mp.Success) {
        $pass = [int]$mp.Groups[1].Value
        if ($mf.Success) { $fail = [int]$mf.Groups[1].Value }
    }
    else {
        # Old-style testbenches print one line per passed/failed check
        # (Chinese 'pass' = \u901a\u8fc7, 'error' = \u9519\u8bef).
        $pass = ([regex]::Matches($text, '(?m)^\s*\u901a\u8fc7')).Count
        $fail = ([regex]::Matches($text, '(?m)^\s*\u9519\u8bef')).Count
        if ($fail -eq 0 -and $text -match '(?im)\bFAIL(ED)?\b|\bERROR\b') { $fail = 1 }
    }

    if ($fail -gt 0) {
        $status = 'FAIL'
    } elseif ($pass -gt 0 -or $text -match '(?i)PASSED') {
        $status = 'PASS'
    } else {
        $status = 'NO_SUMMARY'
    }
    Write-Host ("   {0}  (PASS={1} FAIL={2})" -f $status, $pass, $fail)
    $summary += [pscustomobject]@{ Test = $t; Status = $status; Pass = $pass; Fail = $fail; Log = $log }
}
Pop-Location

Write-Host ''
Write-Host '================ Simulation summary ================'
$summary | Format-Table Test, Status, Pass, Fail -AutoSize | Out-String | Write-Host
$totalPass = ($summary | Measure-Object -Property Pass -Sum).Sum
$totalFail = ($summary | Measure-Object -Property Fail -Sum).Sum
$badTests = @($summary | Where-Object { $_.Status -notin @('PASS', 'PASSED') }).Count
Write-Host ("TOTAL: PASS={0}, FAIL={1}, abnormal tests={2}" -f $totalPass, $totalFail, $badTests)

if ($badTests -gt 0) { exit 1 } else { exit 0 }
