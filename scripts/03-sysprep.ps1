# Generalise the VM. Must be the LAST provisioner.
# Waits for the Azure agents first, which is the step most broken builds miss.
$ErrorActionPreference = 'Stop'

Write-Output '==> Waiting for Azure guest agents'
while ((Get-Service RdAgent).Status -ne 'Running') { Start-Sleep -Seconds 5 }
while ((Get-Service WindowsAzureGuestAgent).Status -ne 'Running') { Start-Sleep -Seconds 5 }

# Remove any leftover answer file that would break sysprep
Remove-Item 'C:\Windows\Panther\unattend.xml' -Force -ErrorAction SilentlyContinue

Write-Output '==> Running sysprep'
& "$env:SystemRoot\System32\Sysprep\Sysprep.exe" /oobe /generalize /quiet /quit /mode:vm

while ($true) {
    $state = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Setup\State').ImageState
    if ($state -ne 'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE') {
        Write-Output "   state: $state"
        Start-Sleep -Seconds 10
    } else {
        break
    }
}
Write-Output '==> Sysprep finished, ready for capture'
