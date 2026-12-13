# Baseline configuration for the Windows Server 2025 golden image.
$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'

Write-Output '==> Setting time zone'
$tz = if ($env:TIMEZONE) { $env:TIMEZONE } else { 'GMT Standard Time' }
Set-TimeZone -Id $tz

Write-Output '==> Setting UK regional format'
Set-Culture en-GB
Set-WinHomeLocation -GeoId 242

Write-Output '==> Enabling RDP Network Level Authentication'
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -Value 1

# Already off by default on Server 2025; kept so the setting is enforced.
Write-Output '==> Disabling SMBv1'
Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart -ErrorAction SilentlyContinue | Out-Null
Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force

# Already off by default on Server 2025; kept so the setting is enforced.
Write-Output '==> Disabling TLS 1.0 / 1.1'
foreach ($ver in 'TLS 1.0','TLS 1.1') {
    foreach ($side in 'Server','Client') {
        $path = "HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\$ver\$side"
        New-Item -Path $path -Force | Out-Null
        Set-ItemProperty -Path $path -Name Enabled -Value 0 -Type DWord
        Set-ItemProperty -Path $path -Name DisabledByDefault -Value 1 -Type DWord
    }
}

Write-Output '==> Making sure Windows Defender is on with fresh signatures'
Set-MpPreference -DisableRealtimeMonitoring $false
Update-MpSignature -ErrorAction SilentlyContinue

Write-Output '==> Installing common features'
Install-WindowsFeature -Name RSAT-AD-Tools, Telnet-Client | Out-Null

Write-Output '==> Turning off Server Manager at logon'
Get-ScheduledTask -TaskName ServerManager -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null

Write-Output '==> Baseline complete'
