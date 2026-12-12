# One-off: create the resource group, Compute Gallery and image definition.
# PowerShell version of setup-gallery.sh (uses the Azure CLI).
param(
    [string]$Location   = 'uksouth',
    [string]$Rg         = 'rg-golden-images',
    [string]$Gallery    = 'gal_golden_images',
    [string]$Definition = 'winsrv2022-azure-edition',
    [string]$Publisher  = 'MyCompany'
)
$ErrorActionPreference = 'Stop'

az group create --name $Rg --location $Location --output none
az sig create --resource-group $Rg --gallery-name $Gallery --location $Location --output none
az sig image-definition create `
  --resource-group $Rg `
  --gallery-name $Gallery `
  --gallery-image-definition $Definition `
  --publisher $Publisher `
  --offer WindowsServer `
  --sku 2022-datacenter-azure-edition `
  --os-type Windows `
  --os-state Generalized `
  --hyper-v-generation V2 `
  --features SecurityType=TrustedLaunchSupported `
  --location $Location `
  --output none

Write-Output "Done. Gallery: $Gallery, definition: $Definition"
