$ErrorActionPreference = 'Stop'

$deviceDir = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$alrCommand = Get-Command alr -ErrorAction SilentlyContinue
if ($alrCommand) {
    $alr = $alrCommand.Source
} elseif (Test-Path -LiteralPath 'C:\ALIRE\bin\alr.exe') {
    $alr = 'C:\ALIRE\bin\alr.exe'
} else {
    throw 'Alire was not found. Install Alire or add C:\ALIRE\bin to PATH.'
}

Push-Location $deviceDir
try {
    & $alr -n exec -- gprbuild -P legder_file_device.gpr
    if ($LASTEXITCODE -ne 0) { throw "File-device build failed: $LASTEXITCODE" }

    & $alr -n exec -- gprbuild -P file_device_test.gpr
    if ($LASTEXITCODE -ne 0) { throw "File-device test build failed: $LASTEXITCODE" }
} finally {
    Pop-Location
}

$tempRoot = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath())
$tempPath = Join-Path $tempRoot ('legder-file-check-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempPath | Out-Null

function Invoke-Driver([string[]] $Arguments) {
    & (Join-Path $deviceDir 'bin\file_device_crash_driver.exe') @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Crash driver failed ($($Arguments -join ' ')): $LASTEXITCODE"
    }
}

function Invoke-CrashCase([string] $Phase, [string] $VerifyMode) {
    $marker = Join-Path $tempPath "$Phase.ready"
    Invoke-Driver -Arguments @('prepare', (Join-Path $tempPath 'unused.marker'))

    $driver = Join-Path $deviceDir 'bin\file_device_crash_driver.exe'
    $quotedMarker = '"' + $marker.Replace('"', '\"') + '"'
    $process = Start-Process -FilePath $driver `
        -ArgumentList @($Phase, $quotedMarker) `
        -WorkingDirectory $tempPath -PassThru -WindowStyle Hidden

    $deadline = [DateTime]::UtcNow.AddSeconds(10)
    while (-not (Test-Path -LiteralPath $marker)) {
        if ($process.HasExited) {
            throw "Crash driver exited before writing marker for $Phase"
        }
        if ([DateTime]::UtcNow -ge $deadline) {
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
            throw "Timed out waiting for crash marker for $Phase"
        }
        Start-Sleep -Milliseconds 50
        $process.Refresh()
    }

    Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
    Wait-Process -Id $process.Id -Timeout 10 -ErrorAction SilentlyContinue
    Invoke-Driver -Arguments @($VerifyMode, (Join-Path $tempPath 'unused.marker'))
}

try {
    Push-Location $tempPath
    try {
        & (Join-Path $deviceDir 'test_bin\file_device_test.exe')
        if ($LASTEXITCODE -ne 0) { throw "File-device tests failed: $LASTEXITCODE" }

        & (Join-Path $deviceDir 'bin\file_device_showcase.exe')
        if ($LASTEXITCODE -ne 0) { throw "File-device showcase failed: $LASTEXITCODE" }
        & (Join-Path $deviceDir 'bin\file_device_showcase.exe')
        if ($LASTEXITCODE -ne 0) { throw "Repeated file-device showcase failed: $LASTEXITCODE" }

        Invoke-CrashCase 'before-sync' 'verify-before'
        Invoke-CrashCase 'after-sync' 'verify-after'
        Write-Output 'File-device process-crash checks passed (process termination, not power-loss testing).'
    } finally {
        Pop-Location
    }
} finally {
    $resolvedTemp = (Resolve-Path -LiteralPath $tempPath).Path
    $tempLeaf = Split-Path -Leaf $resolvedTemp
    if ($resolvedTemp.StartsWith($tempRoot, [System.StringComparison]::OrdinalIgnoreCase) -and
        $tempLeaf.StartsWith('legder-file-check-')) {
        Remove-Item -LiteralPath $resolvedTemp -Recurse -Force
    }
}
