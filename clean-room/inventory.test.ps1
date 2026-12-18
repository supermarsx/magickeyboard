$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'inventory.ps1')
function Entry($Class, $Ids) { [PSCustomObject]@{Class=$Class; HardwareIds=$Ids} }
$fixture = @(
    (Entry 'Mouse' @('HID\VID_05AC&PID_030D&COL01','HID\VID_05AC&PID_030D')),
    (Entry 'Mouse' @('HID\VID_05AC&PID_0269')),
    (Entry 'HIDClass' @('HID\VID_05ac&PID_0323')),
    (Entry 'Keyboard' @('HID\VID_05AC&PID_0321&MI_00')),
    (Entry 'Keyboard' @('HID\VID_1234&PID_0321')),
    (Entry 'Keyboard' @('HID\VID_05AC&PID_03210')),
    (Entry 'Keyboard' @('HID\VID_05AC&PID_030D')),
    (Entry 'DiskDrive' @('HID\VID_05AC&PID_0267')),
    (Entry 'Mouse' @('HID\VID_05AC&PID_9999')),
    (Entry 'Mouse' @('Magic Mouse'))
)
$mouse = @(Select-AppleHidCandidates $fixture 'Mouse')
$keys = @(Select-AppleHidCandidates $fixture 'Keyboard')
$both = @(Select-AppleHidCandidates $fixture 'All')
if (($mouse.ProductId -join ',') -ne '030D,0269,0323') { throw 'Mouse recognition or dedup failed' }
if (($keys.ProductId -join ',') -ne '0321') { throw 'Keyboard filtering or HID validation failed' }
if ($both.Count -ne 4) { throw 'Wrong expanded result count' }
if ((@($both[0].PSObject.Properties.Name) -join ',') -ne 'Family,ModelCandidate,VendorId,ProductId,WindowsClass') { throw 'Private metadata surfaced' }
if (@(Select-AppleHidCandidates @() 'All').Count) { throw 'Empty fixture produced output' }
'Five synthetic inventory assertions passed'

# Execute the actual script entry point, but shadow both PnP cmdlets in
# PowerShell dispatch. The fixture never contacts a real OS/device.
function Get-PnpDevice {
    param([switch]$PresentOnly, [string[]]$Class, [string]$ErrorAction)
    if (-not $PresentOnly -or ($Class -join ',') -ne 'Mouse,Keyboard,HIDClass,Bluetooth') { throw 'Unexpected inventory request' }
    @([PSCustomObject]@{InstanceId='synthetic-private-mouse'; Class='Mouse'},
      [PSCustomObject]@{InstanceId='synthetic-private-error'; Class='HIDClass'})
}
function Get-PnpDeviceProperty {
    param([string]$InstanceId, [string]$KeyName, [string]$ErrorAction)
    if ($KeyName -ne 'DEVPKEY_Device_HardwareIds') { throw 'Unexpected property request' }
    if ($InstanceId -eq 'synthetic-private-error') { throw 'Arbitrary sensitive fixture metadata' }
    if ($InstanceId -ne 'synthetic-private-mouse') { throw 'Unexpected fixture instance' }
    [PSCustomObject]@{Data=@('HID\VID_05AC&PID_0269')}
}
$report = @(& (Join-Path $PSScriptRoot 'inventory.ps1') -Family Mouse 3>&1)
if (@($report | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }).Count -ne 1) { throw 'No sanitized warning for unreadable row' }
if (@($report | Where-Object ProductId -eq '0269').Count -ne 1) { throw 'Expected device not reported' }
if (($report | ConvertTo-Json -Depth 3) -match 'synthetic-private|Arbitrary sensitive') { throw 'Private metadata surfaced' }
'Eight synthetic assertions passed, including mocked entry point'

$classic = @(
    (Entry 'Bluetooth' @('BTHENUM\{00001124-0000-1000-8000-00805F9B34FB}_VID&000205AC_PID&0269')),
    (Entry 'Bluetooth' @('BTHENUM\{00001124-0000-1000-8000-00805f9b34fb}_VID&000205ac_PID&0267')),
    (Entry 'Bluetooth' @('BTHENUM\{00001124-0000-1000-8000-00805F9B34FB}_VID&000105AC_PID&0321')),
    (Entry 'Bluetooth' @('BTHENUM\{00001101-0000-1000-8000-00805F9B34FB}_VID&000205AC_PID&0321')),
    (Entry 'Bluetooth' @('BTHENUM\{00001124-0000-1000-8000-00805F9B34FB}_LOCALMFG&05AC')),
    (Entry 'Bluetooth' @('BTHENUM\{00001124-0000-1000-8000-00805F9B34FB}_VID&000205AC_PID&03210')),
    (Entry 'Bluetooth' @('HID\VID_05AC&PID_0321')),
    (Entry 'Mouse' @('BTHENUM\{00001124-0000-1000-8000-00805F9B34FB}_VID&000205AC_PID&0267')),
    (Entry 'Bluetooth' @($null, 123, ''))
)
$btRows = @(Select-AppleHidCandidates $classic 'All')
if (($btRows.ProductId -join ',') -ne '0269,0267') { throw 'Classic Bluetooth identity or namespace validation failed' }
if (($btRows.WindowsClass -join ',') -ne 'Bluetooth,Bluetooth') { throw 'Incorrect Bluetooth inventory class' }
if ((@(Select-AppleHidCandidates $classic 'Keyboard').ProductId -join ',') -ne '0267') { throw 'Bluetooth family filtering failed' }
'Three classic Bluetooth assertions passed'
