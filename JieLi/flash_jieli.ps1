param(
    # Demo folder name under this directory, for example: motor or photoelectricity.
    # Leave it empty to show an interactive menu. New demo folders are picked up
    # automatically when they contain tools\download\standard\download.bat.
    [Parameter(Position = 0)]
    [string]$Demo = "",

    # Print available demo names and exit.
    [switch]$List,

    # Skip the "press Enter to start" prompt. Useful for automation.
    [switch]$NoPrompt,

    # Show what would run without invoking the JieLi downloader.
    [switch]$DryRun,

    # Flash without passing -key to the JieLi downloader. Use this for chips
    # that have not been programmed with a key.
    [switch]$NoKey,

    # Optional JieLi key file. If omitted, keys\198GW_AC632X-0514.key is used.
    # To change the default key, replace that file with the new key file.
    [string]$KeyFile = "",

    # Optional extra arguments passed through to the underlying download.bat.
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$DownloadArgs
)

$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path

function Get-JieLiDemoList {
    Get-ChildItem -LiteralPath $ScriptRoot -Directory |
        Where-Object {
            $downloadBat = Join-Path $_.FullName "tools\download\standard\download.bat"
            Test-Path -LiteralPath $downloadBat -PathType Leaf
        } |
        Sort-Object Name
}

function Write-JieLiDemoList {
    param([object[]]$Demos)

    Write-Host "Available JieLi demos:"
    for ($i = 0; $i -lt $Demos.Count; $i++) {
        Write-Host ("  [{0}] {1}" -f ($i + 1), $Demos[$i].Name)
    }
}

function Select-JieLiDemo {
    param(
        [object[]]$Demos,
        [string]$RequestedDemo
    )

    if (-not [string]::IsNullOrWhiteSpace($RequestedDemo)) {
        $match = $Demos | Where-Object { $_.Name -ieq $RequestedDemo } | Select-Object -First 1
        if ($null -eq $match) {
            throw "Unknown demo '$RequestedDemo'. Run with -List to see available demos."
        }
        return $match
    }

    Write-JieLiDemoList -Demos $Demos
    Write-Host ""
    while ($true) {
        $choice = Read-Host "Select demo by number or name"
        if ([string]::IsNullOrWhiteSpace($choice)) {
            continue
        }

        $index = 0
        if ([int]::TryParse($choice, [ref]$index)) {
            if ($index -ge 1 -and $index -le $Demos.Count) {
                return $Demos[$index - 1]
            }
        }

        $match = $Demos | Where-Object { $_.Name -ieq $choice } | Select-Object -First 1
        if ($null -ne $match) {
            return $match
        }

        Write-Host "Invalid selection. Try again."
    }
}

function Invoke-JieLiDownload {
    param(
        [string]$DownloadDir,
        [string[]]$Arguments,
        [switch]$NoKey
    )

    $output = New-Object System.Collections.Generic.List[string]
    $previousNoKey = $env:JIELI_NO_KEY
    $previousErrorActionPreference = $ErrorActionPreference

    Push-Location -LiteralPath $DownloadDir
    try {
        if ($NoKey) {
            $env:JIELI_NO_KEY = "1"
        } else {
            Remove-Item Env:\JIELI_NO_KEY -ErrorAction SilentlyContinue
        }

        $cmdArgs = @("/c", "call", "download.bat") + $Arguments
        $ErrorActionPreference = "Continue"
        & cmd.exe @cmdArgs 2>&1 | ForEach-Object {
            $line = $_.ToString()
            $output.Add($line)
            Write-Host $line
        }
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousErrorActionPreference
        if ($null -eq $previousNoKey) {
            Remove-Item Env:\JIELI_NO_KEY -ErrorAction SilentlyContinue
        } else {
            $env:JIELI_NO_KEY = $previousNoKey
        }
        Pop-Location
    }

    if ($null -eq $exitCode) {
        $exitCode = 0
    }

    $errorPattern = "ERROR|ERR_|Failed|FW|invalid|Invalid|找不到|系统找不到|Could Not Find|not found|KEY不匹配|错误:KEY|没有被烧写过KEY|KEY.*(mismatch|error|failed|fail)|mismatch.*KEY"
    $hasErrorOutput = $false
    foreach ($line in $output) {
        if ($line -match $errorPattern) {
            $hasErrorOutput = $true
            break
        }
    }

    if ($exitCode -ne 0 -or $hasErrorOutput) {
        throw "JieLi downloader reported an error. Check programmer connection, target power, and key file."
    }
}

function Resolve-JieLiKeyFile {
    param([string]$RequestedKeyFile)

    if (-not [string]::IsNullOrWhiteSpace($RequestedKeyFile)) {
        if (-not (Test-Path -LiteralPath $RequestedKeyFile -PathType Leaf)) {
            throw "Key file not found: $RequestedKeyFile"
        }
        return (Resolve-Path -LiteralPath $RequestedKeyFile).Path
    }

    $defaultKey = Join-Path $ScriptRoot "keys\198GW_AC632X-0514.key"
    if (Test-Path -LiteralPath $defaultKey -PathType Leaf) {
        return (Resolve-Path -LiteralPath $defaultKey).Path
    }

    throw "Default key file not found: $defaultKey"
}

function Install-JieLiKeyFile {
    param(
        [string]$SourceKeyFile,
        [string]$DownloadDir
    )

    $targetKey = Join-Path $DownloadDir "198GW_AC632X-0514.key"
    Copy-Item -LiteralPath $SourceKeyFile -Destination $targetKey -Force
}

$demos = @(Get-JieLiDemoList)
if ($demos.Count -eq 0) {
    Write-Error "No JieLi demo folders found. Expected tools\download\standard\download.bat under a demo folder."
    exit 1
}

if ($List) {
    Write-JieLiDemoList -Demos $demos
    exit 0
}

try {
    $selected = Select-JieLiDemo -Demos $demos -RequestedDemo $Demo
    $downloadDir = Join-Path $selected.FullName "tools\download\standard"
    $downloadBat = Join-Path $downloadDir "download.bat"

    if ($NoKey -and -not [string]::IsNullOrWhiteSpace($KeyFile)) {
        throw "Use either -NoKey or -KeyFile, not both."
    }

    $resolvedKeyFile = $null
    if (-not $NoKey) {
        $resolvedKeyFile = Resolve-JieLiKeyFile -RequestedKeyFile $KeyFile
    }

    Write-Host ""
    Write-Host ("Selected demo : {0}" -f $selected.Name)
    Write-Host ("Downloader    : {0}" -f $downloadBat)
    if ($NoKey) {
        Write-Host "Key file      : <none> (-NoKey)"
    } else {
        Write-Host ("Key file      : {0}" -f $resolvedKeyFile)
    }
    if ($DownloadArgs.Count -gt 0) {
        Write-Host ("Extra args    : {0}" -f ($DownloadArgs -join " "))
    }
    Write-Host ""

    if ($DryRun) {
        $dryRunPrefix = ""
        if ($NoKey) {
            $dryRunPrefix = "set JIELI_NO_KEY=1 && "
        }
        Write-Host ("Dry run only. Command: {0}cmd.exe /c call download.bat {1}" -f $dryRunPrefix, ($DownloadArgs -join " "))
        exit 0
    }

    if (-not $NoPrompt) {
        Read-Host "Connect the JieLi programmer and target board, then press Enter to flash"
    }

    if (-not $NoKey) {
        Install-JieLiKeyFile -SourceKeyFile $resolvedKeyFile -DownloadDir $downloadDir
    }
    Invoke-JieLiDownload -DownloadDir $downloadDir -Arguments $DownloadArgs -NoKey:$NoKey

    Write-Host ""
    Write-Host "Flash completed."
    exit 0
} catch {
    Write-Error $_.Exception.Message
    exit 1
}
