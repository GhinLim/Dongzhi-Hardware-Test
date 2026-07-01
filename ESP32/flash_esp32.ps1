<#
.SYNOPSIS
    Flash one ESP32 hardware-test firmware package without ESP-IDF.

.DESCRIPTION
    This script is intended for hardware test engineers. It uses the bundled
    tools/esptool/esptool.exe and the flash_args files in each firmware folder.
    ESP-IDF is not required.

    Firmware choices:
      4G, charge, lcd, sd, touch, flash, gpio, gpio21, audio

    Examples:
      .\flash_esp32.ps1
      .\flash_esp32.ps1 -Firmware sd -Port COM10
      .\flash_esp32.ps1 -ListPorts
      .\flash_esp32.ps1 -Firmware lcd -Port COM8 -EraseFlash
      .\flash_esp32.ps1 -Firmware touch -Port COM29 -DryRun
      .\flash_esp32.ps1 -ListPorts -IncludeReservedPorts
      .\flash_esp32.ps1 -Firmware charge -Port COM10 -NoMonitor
#>

[CmdletBinding()]
param(
    # Firmware folder to flash: 4G, charge, lcd, sd, touch, flash, gpio, gpio21, audio. Empty means interactive menu.
    [string]$Firmware = "",

    # Serial port, for example COM10. Empty means interactive menu.
    [string]$Port = "",

    # Esptool baud rate.
    [int]$Baud = 460800,

    # Serial monitor baud rate after flashing.
    [int]$MonitorBaud = 115200,

    # Seconds to wait for the serial port to reappear before opening the monitor.
    [int]$MonitorOpenTimeoutSeconds = 12,

    # Only list serial ports, then exit.
    [switch]$ListPorts,

    # Erase flash before writing firmware.
    [switch]$EraseFlash,

    # Do not open the serial monitor after flashing.
    [switch]$NoMonitor,

    # Do not prompt. Useful for automation; fails if required parameters are missing.
    [switch]$NoPrompt,

    # Print the esptool command without running it.
    [switch]$DryRun,

    # Also list COM names reserved in Windows registry. These are often old ports,
    # so they are hidden by default to avoid noisy menus.
    [switch]$IncludeReservedPorts
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path

$FirmwareList = @(
    [pscustomobject]@{ Id = "4G";     Label = "4G module";              Folder = "4G" },
    [pscustomobject]@{ Id = "charge"; Label = "charger and battery";    Folder = "charge" },
    [pscustomobject]@{ Id = "lcd";    Label = "CO5300 LCD";             Folder = "lcd" },
    [pscustomobject]@{ Id = "sd";     Label = "SD card";                Folder = "sd" },
    [pscustomobject]@{ Id = "touch";  Label = "touch detect";           Folder = "touch" },
    [pscustomobject]@{ Id = "flash";  Label = "GD5F SPI NAND flash";    Folder = "flash" },
    [pscustomobject]@{ Id = "gpio";   Label = "GPIO33-GPIO37 output";   Folder = "gpio" },
    [pscustomobject]@{ Id = "gpio21"; Label = "GPIO21 high output";      Folder = "gpio21" },
    [pscustomobject]@{ Id = "audio";  Label = "CI1306 audio module";    Folder = "audio" }
)

function Write-Section {
    param([string]$Message)
    Write-Host ""
    Write-Host "== $Message =="
}

function Add-SerialPortCandidate {
    param(
        [hashtable]$Ports,
        [string]$PortText,
        [string]$Source,
        [string]$Description = ""
    )

    if ([string]::IsNullOrWhiteSpace($PortText)) {
        return
    }

    foreach ($match in [regex]::Matches($PortText, "COM\d+", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        $portName = $match.Value.ToUpperInvariant()
        if (-not $Ports.ContainsKey($portName)) {
            $Ports[$portName] = [ordered]@{
                Port = $portName
                Sources = New-Object 'System.Collections.Generic.List[string]'
                Descriptions = New-Object 'System.Collections.Generic.List[string]'
            }
        }

        if (-not $Ports[$portName].Sources.Contains($Source)) {
            $Ports[$portName].Sources.Add($Source) | Out-Null
        }

        if (-not [string]::IsNullOrWhiteSpace($Description) -and -not $Ports[$portName].Descriptions.Contains($Description)) {
            $Ports[$portName].Descriptions.Add($Description) | Out-Null
        }
    }
}

function Get-SerialPorts {
    $ports = @{}

    try {
        [System.IO.Ports.SerialPort]::GetPortNames() | ForEach-Object {
            Add-SerialPortCandidate -Ports $ports -PortText $_ -Source ".NET SerialPort"
        }
    }
    catch {
        Write-Verbose ".NET SerialPort enumeration failed: $($_.Exception.Message)"
    }

    try {
        $serialPorts = Get-CimInstance -ClassName Win32_SerialPort -ErrorAction Stop
        foreach ($item in $serialPorts) {
            Add-SerialPortCandidate -Ports $ports -PortText "$($item.DeviceID) $($item.Name)" -Source "Win32_SerialPort" -Description $item.Name
        }
    }
    catch {
        try {
            $serialPorts = Get-WmiObject -Class Win32_SerialPort -ErrorAction Stop
            foreach ($item in $serialPorts) {
                Add-SerialPortCandidate -Ports $ports -PortText "$($item.DeviceID) $($item.Name)" -Source "Win32_SerialPort" -Description $item.Name
            }
        }
        catch {
            Write-Verbose "Win32_SerialPort enumeration failed: $($_.Exception.Message)"
        }
    }

    try {
        $pnpItems = Get-CimInstance -ClassName Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.Name -match "COM\d+" }
        foreach ($item in $pnpItems) {
            Add-SerialPortCandidate -Ports $ports -PortText $item.Name -Source "Win32_PnPEntity" -Description $item.Name
        }
    }
    catch {
        try {
            $pnpItems = Get-WmiObject -Class Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.Name -match "COM\d+" }
            foreach ($item in $pnpItems) {
                Add-SerialPortCandidate -Ports $ports -PortText $item.Name -Source "Win32_PnPEntity" -Description $item.Name
            }
        }
        catch {
            Write-Verbose "Win32_PnPEntity enumeration failed: $($_.Exception.Message)"
        }
    }

    try {
        $serialComm = Get-ItemProperty -Path "HKLM:\HARDWARE\DEVICEMAP\SERIALCOMM" -ErrorAction Stop
        foreach ($property in $serialComm.PSObject.Properties) {
            if ($property.Name -notlike "PS*" -and $null -ne $property.Value) {
                Add-SerialPortCandidate -Ports $ports -PortText ([string]$property.Value) -Source "Registry SERIALCOMM" -Description $property.Name
            }
        }
    }
    catch {
        Write-Verbose "Registry SERIALCOMM enumeration failed: $($_.Exception.Message)"
    }

    if ($IncludeReservedPorts) {
        try {
            $arbiterPath = "HKLM:\SYSTEM\CurrentControlSet\Control\COM Name Arbiter\Devices"
            if (Test-Path -LiteralPath $arbiterPath) {
                $arbiter = Get-ItemProperty -Path $arbiterPath -ErrorAction Stop
                foreach ($property in $arbiter.PSObject.Properties) {
                    if ($property.Name -notlike "PS*") {
                        Add-SerialPortCandidate -Ports $ports -PortText $property.Name -Source "Registry COM Arbiter"
                    }
                }
            }
        }
        catch {
            Write-Verbose "Registry COM Arbiter enumeration failed: $($_.Exception.Message)"
        }
    }

    try {
        $modeOutput = cmd /c mode 2>$null
        foreach ($line in $modeOutput) {
            Add-SerialPortCandidate -Ports $ports -PortText $line -Source "mode"
        }
    }
    catch {
        Write-Verbose "mode enumeration failed: $($_.Exception.Message)"
    }

    $result = foreach ($key in $ports.Keys) {
        $sourceText = ($ports[$key].Sources -join ", ")
        $descriptionText = ($ports[$key].Descriptions -join " | ")
        $isReservedOnly = ($ports[$key].Sources.Count -eq 1 -and $ports[$key].Sources[0] -eq "Registry COM Arbiter")
        if ($isReservedOnly -and [string]::IsNullOrWhiteSpace($descriptionText)) {
            $descriptionText = "reserved COM name; may be unavailable"
        }

        [pscustomobject]@{
            Port = $ports[$key].Port
            Active = (-not $isReservedOnly)
            Sources = $sourceText
            Description = $descriptionText
        }
    }

    return @($result | Sort-Object @{ Expression = { -not $_.Active } }, @{ Expression = { [int]($_.Port -replace "\D", "") } }, Port)
}

function Show-SerialPorts {
    param([object[]]$Ports)

    if ($Ports.Count -eq 0) {
        Write-Host "No serial ports were auto-detected. You can still type a COM port manually, for example COM10."
        return
    }

    for ($i = 0; $i -lt $Ports.Count; $i++) {
        $description = $Ports[$i].Description
        if ([string]::IsNullOrWhiteSpace($description)) {
            $description = "-"
        }
        $status = "visible"
        if (-not $Ports[$i].Active) {
            $status = "reserved"
        }
        Write-Host ("[{0}] {1,-8} {2,-8} {3}" -f ($i + 1), $Ports[$i].Port, $status, $description)
        Write-Host ("    Sources: {0}" -f $Ports[$i].Sources)
    }
}

function Select-Firmware {
    param([string]$RequestedFirmware)

    if (-not [string]::IsNullOrWhiteSpace($RequestedFirmware)) {
        $match = @($FirmwareList | Where-Object { $_.Id -ieq $RequestedFirmware -or $_.Folder -ieq $RequestedFirmware })
        if ($match.Count -eq 1) {
            return $match[0]
        }
        throw "Unknown firmware '$RequestedFirmware'. Choices: $($FirmwareList.Id -join ', ')"
    }

    if ($NoPrompt) {
        throw "Missing -Firmware. Choices: $($FirmwareList.Id -join ', ')"
    }

    Write-Section "Select firmware"
    for ($i = 0; $i -lt $FirmwareList.Count; $i++) {
        Write-Host ("[{0}] {1,-7} {2}" -f ($i + 1), $FirmwareList[$i].Id, $FirmwareList[$i].Label)
    }

    while ($true) {
        $answer = Read-Host "Enter number or firmware name"
        if ([string]::IsNullOrWhiteSpace($answer)) {
            continue
        }

        $number = 0
        if ([int]::TryParse($answer, [ref]$number) -and $number -ge 1 -and $number -le $FirmwareList.Count) {
            return $FirmwareList[$number - 1]
        }

        $match = @($FirmwareList | Where-Object { $_.Id -ieq $answer -or $_.Folder -ieq $answer })
        if ($match.Count -eq 1) {
            return $match[0]
        }

        Write-Host "Invalid input. Try again."
    }
}

function Select-Port {
    param(
        [string]$RequestedPort,
        [object[]]$DetectedPorts
    )

    if (-not [string]::IsNullOrWhiteSpace($RequestedPort)) {
        $match = [regex]::Match($RequestedPort, "COM\d+", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($match.Success) {
            return $match.Value.ToUpperInvariant()
        }
        throw "Invalid serial port: $RequestedPort. Use COMx, for example COM10."
    }

    if ($NoPrompt) {
        throw "Missing -Port."
    }

    Write-Section "Select serial port"
    Show-SerialPorts -Ports $DetectedPorts

    while ($true) {
        $answer = Read-Host "Enter number or COM port"
        if ([string]::IsNullOrWhiteSpace($answer)) {
            continue
        }

        $number = 0
        if ([int]::TryParse($answer, [ref]$number) -and $number -ge 1 -and $number -le $DetectedPorts.Count) {
            return $DetectedPorts[$number - 1].Port
        }

        $match = [regex]::Match($answer, "COM\d+", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($match.Success) {
            return $match.Value.ToUpperInvariant()
        }

        Write-Host "Invalid input. Use a value such as COM10."
    }
}

function Resolve-Esptool {
    $candidates = @(
        (Join-Path $ScriptRoot "tools\esptool\esptool.exe"),
        (Join-Path $ScriptRoot "esptool.exe")
    )

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }

    $fromPath = Get-Command esptool.exe -ErrorAction SilentlyContinue
    if ($null -ne $fromPath) {
        return $fromPath.Source
    }

    throw "esptool.exe was not found. Make sure tools\esptool\esptool.exe exists."
}

function Get-FlashArgTokens {
    param([string]$FlashArgsPath)

    $tokens = New-Object 'System.Collections.Generic.List[string]'
    $lines = Get-Content -Encoding UTF8 -LiteralPath $FlashArgsPath
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith("#")) {
            continue
        }

        foreach ($token in [regex]::Split($trimmed, "\s+")) {
            if (-not [string]::IsNullOrWhiteSpace($token)) {
                $tokens.Add($token) | Out-Null
            }
        }
    }

    return @($tokens)
}

function Test-FirmwarePackage {
    param(
        [string]$FirmwarePath,
        [object]$FlasherArgs
    )

    $flashArgsPath = Join-Path $FirmwarePath "flash_args"
    if (-not (Test-Path -LiteralPath $flashArgsPath -PathType Leaf)) {
        throw "Missing flash_args: $flashArgsPath"
    }

    $missing = New-Object 'System.Collections.Generic.List[string]'
    if ($null -ne $FlasherArgs.flash_files) {
        foreach ($property in $FlasherArgs.flash_files.PSObject.Properties) {
            $relative = ([string]$property.Value) -replace "/", "\"
            $filePath = Join-Path $FirmwarePath $relative
            if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
                $missing.Add($relative) | Out-Null
            }
        }
    }

    if ($missing.Count -gt 0) {
        throw "Firmware package files are missing: $($missing -join ', ')"
    }
}

function Invoke-Esptool {
    param(
        [string]$Esptool,
        [string]$WorkingDirectory,
        [string[]]$Arguments
    )

    Write-Host ""
    Write-Host "Run: $Esptool $($Arguments -join ' ')"

    if ($DryRun) {
        Write-Host "Dry run: command not executed."
        return
    }

    Push-Location -LiteralPath $WorkingDirectory
    try {
        & $Esptool @Arguments
        if ($LASTEXITCODE -ne 0) {
            throw "esptool failed with exit code $LASTEXITCODE"
        }
    }
    finally {
        Pop-Location
    }
}

function Reset-TargetApp {
    param([System.IO.Ports.SerialPort]$SerialPort)

    try {
        # Common ESP32 auto-reset wiring: RTS controls EN, DTR controls GPIO0.
        # Keep GPIO0 released, pulse EN low, then release EN to boot the app.
        $SerialPort.DtrEnable = $false
        Start-Sleep -Milliseconds 50
        $SerialPort.RtsEnable = $true
        Start-Sleep -Milliseconds 100
        $SerialPort.RtsEnable = $false
        Start-Sleep -Milliseconds 150
        Write-Host ""
        Write-Host "[monitor] reset requested"
    }
    catch {
        Write-Host ""
        Write-Host "[monitor] reset failed: $($_.Exception.Message)"
        Write-Host "[monitor] if the board has no auto-reset wiring, press the reset button manually."
    }
}

function New-MonitorSerialPort {
    param(
        [string]$PortName,
        [int]$BaudRate
    )

    $serial = New-Object System.IO.Ports.SerialPort
    $serial.PortName = $PortName
    $serial.BaudRate = $BaudRate
    $serial.Parity = [System.IO.Ports.Parity]::None
    $serial.DataBits = 8
    $serial.StopBits = [System.IO.Ports.StopBits]::One
    $serial.Handshake = [System.IO.Ports.Handshake]::None
    $serial.ReadTimeout = 100
    $serial.WriteTimeout = 100
    $serial.DtrEnable = $false
    $serial.RtsEnable = $false
    $serial.Encoding = [System.Text.Encoding]::UTF8
    return $serial
}

function Start-SerialMonitor {
    param(
        [string]$PortName,
        [int]$BaudRate
    )

    Write-Section "Serial monitor"
    Write-Host "Opening $PortName at $BaudRate baud."
    Write-Host "Keys: r = reset app, q = quit monitor"
    Write-Host "The monitor will reset the board once after opening so boot logs are visible."
    Write-Host ""

    $serial = $null

    try {
        $deadline = (Get-Date).AddSeconds($MonitorOpenTimeoutSeconds)
        while ($null -eq $serial -or -not $serial.IsOpen) {
            $serial = New-MonitorSerialPort -PortName $PortName -BaudRate $BaudRate
            try {
                $serial.Open()
            }
            catch {
                $message = $_.Exception.Message
                $serial.Dispose()
                $serial = $null

                if ((Get-Date) -ge $deadline) {
                    throw "Could not open $PortName for monitor: $message"
                }

                Start-Sleep -Milliseconds 500
            }
        }

        Reset-TargetApp -SerialPort $serial

        while ($serial.IsOpen) {
            try {
                $text = $serial.ReadExisting()
                if (-not [string]::IsNullOrEmpty($text)) {
                    [Console]::Write($text)
                }
            }
            catch [TimeoutException] {
            }

            if ($Host.UI.RawUI.KeyAvailable) {
                $key = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
                $character = [string]$key.Character

                if ($character -eq "q" -or $character -eq "Q") {
                    Write-Host ""
                    Write-Host "[monitor] quit"
                    break
                }

                if ($character -eq "r" -or $character -eq "R") {
                    Reset-TargetApp -SerialPort $serial
                }
            }

            Start-Sleep -Milliseconds 20
        }
    }
    finally {
        if ($null -ne $serial -and $serial.IsOpen) {
            $serial.Close()
        }
        if ($null -ne $serial) {
            $serial.Dispose()
        }
    }
}

try {
    $detectedPorts = Get-SerialPorts
    if ($ListPorts) {
        Write-Section "Serial ports"
        Show-SerialPorts -Ports $detectedPorts
        exit 0
    }

    $selectedFirmware = Select-Firmware -RequestedFirmware $Firmware
    $firmwarePath = Join-Path $ScriptRoot $selectedFirmware.Folder
    if (-not (Test-Path -LiteralPath $firmwarePath -PathType Container)) {
        throw "Firmware folder does not exist: $firmwarePath"
    }

    $flasherArgsPath = Join-Path $firmwarePath "flasher_args.json"
    if (-not (Test-Path -LiteralPath $flasherArgsPath -PathType Leaf)) {
        throw "Missing flasher_args.json: $flasherArgsPath"
    }

    $flasherArgs = Get-Content -Raw -Encoding UTF8 -LiteralPath $flasherArgsPath | ConvertFrom-Json
    Test-FirmwarePackage -FirmwarePath $firmwarePath -FlasherArgs $flasherArgs

    $selectedPort = Select-Port -RequestedPort $Port -DetectedPorts $detectedPorts
    $esptool = Resolve-Esptool
    $flashTokens = Get-FlashArgTokens -FlashArgsPath (Join-Path $firmwarePath "flash_args")

    $chip = "esp32s3"
    $before = "default_reset"
    $after = "hard_reset"
    if ($null -ne $flasherArgs.extra_esptool_args) {
        if (-not [string]::IsNullOrWhiteSpace($flasherArgs.extra_esptool_args.chip)) {
            $chip = [string]$flasherArgs.extra_esptool_args.chip
        }
        if (-not [string]::IsNullOrWhiteSpace($flasherArgs.extra_esptool_args.before)) {
            $before = [string]$flasherArgs.extra_esptool_args.before
        }
        if (-not [string]::IsNullOrWhiteSpace($flasherArgs.extra_esptool_args.after)) {
            $after = [string]$flasherArgs.extra_esptool_args.after
        }
    }

    Write-Section "Flash information"
    Write-Host "Firmware: $($selectedFirmware.Id) - $($selectedFirmware.Label)"
    Write-Host "Folder: $firmwarePath"
    Write-Host "Port: $selectedPort"
    Write-Host "Baud: $Baud"
    Write-Host "Monitor baud: $MonitorBaud"
    Write-Host "Chip: $chip"
    Write-Host "Dry run: $DryRun"

    $baseArgs = @("--chip", $chip, "--port", $selectedPort, "--baud", [string]$Baud, "--before", $before, "--after", $after)

    if ($EraseFlash) {
        Write-Section "Erase flash"
        Invoke-Esptool -Esptool $esptool -WorkingDirectory $firmwarePath -Arguments ($baseArgs + @("erase_flash"))
    }

    Write-Section "Write firmware"
    Invoke-Esptool -Esptool $esptool -WorkingDirectory $firmwarePath -Arguments ($baseArgs + @("write_flash") + $flashTokens)

    Write-Host ""
    Write-Host "Flash completed."

    if (-not $DryRun -and -not $NoMonitor) {
        Start-Sleep -Milliseconds 500
        try {
            Start-SerialMonitor -PortName $selectedPort -BaudRate $MonitorBaud
        }
        catch {
            Write-Host ""
            Write-Host "Monitor failed: $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host "Flash was already completed. Close other serial tools, then run again or open your serial tool manually."
        }
    }
}
catch {
    Write-Host ""
    Write-Host "Flash failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
