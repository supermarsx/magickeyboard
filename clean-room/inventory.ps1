[CmdletBinding()]
param(
    [ValidateSet('Mouse', 'Keyboard', 'All')]
    [string] $Family = 'All'
)

# Candidate products from the upstream Linux HID ID inventory. This table
# identifies candidates only; it is not a Windows compatibility database.
function Select-AppleHidCandidates {
    param([object[]] $Inventory, [string] $SelectedFamily)
    $known = @{
        '030D' = @('Mouse', 'Magic Mouse (battery)')
        '0269' = @('Mouse', 'Magic Mouse 2')
        '0323' = @('Mouse', 'Magic Mouse (USB-C candidate)')
        '0267' = @('Keyboard', 'Magic Keyboard (2015)')
        '026C' = @('Keyboard', 'Magic Keyboard with Numeric Keypad (2017)')
        '029C' = @('Keyboard', 'Magic Keyboard (2021)')
        '029A' = @('Keyboard', 'Magic Keyboard with Touch ID (2021)')
        '029F' = @('Keyboard', 'Magic Keyboard with Touch ID and Numeric Keypad (2021)')
        '0320' = @('Keyboard', 'Magic Keyboard (2024 USB-C candidate)')
        '0321' = @('Keyboard', 'Magic Keyboard with Touch ID (2024 USB-C candidate)')
        '0322' = @('Keyboard', 'Magic Keyboard with Touch ID and Numeric Keypad (2024 USB-C candidate)')
    }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($entry in $Inventory) {
        $class = switch ($entry.Class) {
            'Mouse' { 'Mouse' }
            'Keyboard' { 'Keyboard' }
            'HIDClass' { 'HIDClass' }
            default { continue }
        }
        foreach ($hardwareId in @($entry.HardwareIds)) {
            # PnP IDs only; never use a display name as vendor evidence.
            if ($hardwareId -notmatch '(?i)(?:^|[\\&])VID_05AC&PID_([0-9A-F]{4})(?:[\\&]|$)') { continue }
            $pidHex = $Matches[1].ToUpperInvariant()
            if (-not $known.ContainsKey($pidHex)) { continue }
            $kind, $model = $known[$pidHex]
            if ($SelectedFamily -ne 'All' -and $SelectedFamily -ne $kind) { continue }
            if ($class -ne 'HIDClass' -and $class -ne $kind) { continue }
            if (-not $seen.Add("$pidHex/$class")) { continue }
            [PSCustomObject]@{
                Family = $kind
                ModelCandidate = $model
                VendorId = '05AC'
                ProductId = $pidHex
                WindowsClass = $class
            }
        }
    }
}

# Dot-sourcing defines only the pure selection helper for tests. Running the
# script explicitly queries present-device metadata; no input is registered.
if ($MyInvocation.InvocationName -eq '.') { return }
if (-not (Get-Command Get-PnpDevice, Get-PnpDeviceProperty -ErrorAction SilentlyContinue | Measure-Object).Count.Equals(2)) {
    throw 'Windows PnP PowerShell commands are required. No devices were queried.'
}
$devices = @(Get-PnpDevice -PresentOnly -Class 'Mouse','Keyboard','HIDClass' -ErrorAction Stop)
$skipped = 0
$inventory = foreach ($device in $devices) {
    try {
        $hardwareIds = (Get-PnpDeviceProperty -InstanceId $device.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction Stop).Data
        [PSCustomObject]@{ Class = $device.Class; HardwareIds = $hardwareIds }
    }
    catch {
        $skipped += 1
    }
}
$matches = @(Select-AppleHidCandidates -Inventory $inventory -SelectedFamily $Family)
if ($skipped) { Write-Warning "Could not read hardware IDs for $skipped present PnP rows." }
if (-not $matches.Count) {
    Write-Information 'No present Apple product ID in the candidate table was exposed by the queried Windows classes.' -InformationAction Continue
}
$matches
