Clear-Host
Write-Host "Autopilot HardwareHash Tool 1.1 - MyVilla 2026"
Write-Host ""

# Vaste instellingen
$GroupTag = "SWC"
$UsbPath = "$PSScriptRoot"

# Admin check
If (-NOT ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")) {
    Write-Host "Start PowerShell als administrator." -ForegroundColor Red
    Exit
}

# Hardware info
$SerialNumber = (Get-CimInstance Win32_BIOS).SerialNumber
$HardwareHash = (Get-CimInstance -Namespace root/cimv2/mdm/dmmap `
-Class MDM_DevDetail_Ext01 -Filter "InstanceID='Ext' AND ParentID='./DevDetail'").DeviceHardwareData

Write-Host "Serialnumber:" $SerialNumber
Write-Host "Group Tag:" $GroupTag
Write-Host ""
Write-Host "Maak een keuze:"
Write-Host "1 - Hardwarehash opslaan op USB"
Write-Host "2 - Hardwarehash direct schrijven naar Intune"
Write-Host ""

$Choice = Read-Host "Voer 1 of 2 in"

# OPTIE 1 - USB
if ($Choice -eq "1") {

    $File = "$UsbPath\$SerialNumber.csv"

    "Device Serial Number,Windows Product ID,Hardware Hash,Group Tag" | Out-File $File -Encoding UTF8
    "$SerialNumber,,${HardwareHash},$GroupTag" | Out-File $File -Append -Encoding UTF8

    Write-Host ""
    Write-Host "Export geslaagd." -ForegroundColor Green
    Write-Host "Bestand:" $File
    Exit
}

# OPTIE 2 - INTUNE
if ($Choice -eq "2") {

    $Modules = @(
        "Microsoft.Graph.Authentication",
        "Microsoft.Graph.DeviceManagement"
    )

    foreach ($Module in $Modules) {
        if (-not (Get-Module -ListAvailable -Name $Module)) {
            Install-Module $Module -Force -Scope CurrentUser
        }
    }

    Import-Module Microsoft.Graph.Authentication
    Import-Module Microsoft.Graph.DeviceManagement

    Connect-MgGraph -Scopes `
    "DeviceManagementServiceConfig.ReadWrite.All",
    "Device.Read.All"

    $Body = @{
        "@odata.type" = "#microsoft.graph.importedWindowsAutopilotDeviceIdentity"
        serialNumber = $SerialNumber
        hardwareIdentifier = $HardwareHash
        groupTag = $GroupTag
    }

    try {
        Invoke-MgGraphRequest `
            -Method POST `
            -Uri "https://graph.microsoft.com/v1.0/deviceManagement/importedWindowsAutopilotDeviceIdentities" `
            -Body ($Body | ConvertTo-Json -Depth 5)

        Write-Host ""
        Write-Host "Autopilot registratie voltooid." -ForegroundColor Green
    }
    catch {
        Write-Host ""
        Write-Host "Autopilot registratie mislukt." -ForegroundColor Red
        Write-Host $_
        Exit
    }

    Write-Host ""
    Write-Host "Wacht enkele minuten."
    Write-Host "Het apparaat verschijnt daarna in Autopilot."
    Write-Host "Druk op Enter voor herstart."
    Read-Host
    Restart-Computer -Force
}

Write-Host ""
Write-Host "Ongeldige keuze." -ForegroundColor Red
