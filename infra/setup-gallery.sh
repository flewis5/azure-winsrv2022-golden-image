#!/usr/bin/env bash
# One-off: create the resource group, Compute Gallery and image definition.
# Run from Azure Cloud Shell (Bash) or any shell with the Azure CLI signed in.
set -euo pipefail

LOCATION="${LOCATION:-uksouth}"
RG="${RG:-rg-golden-images}"
GALLERY="${GALLERY:-gal_golden_images}"
DEFINITION="${DEFINITION:-winsrv2022-azure-edition}"
PUBLISHER="${PUBLISHER:-MyCompany}"

echo "==> Resource group $RG"
az group create --name "$RG" --location "$LOCATION" --output none

echo "==> Compute Gallery $GALLERY"
az sig create --resource-group "$RG" --gallery-name "$GALLERY" --location "$LOCATION" --output none

echo "==> Image definition $DEFINITION"
az sig image-definition create \
  --resource-group "$RG" \
  --gallery-name "$GALLERY" \
  --gallery-image-definition "$DEFINITION" \
  --publisher "$PUBLISHER" \
  --offer WindowsServer \
  --sku 2022-datacenter-azure-edition \
  --os-type Windows \
  --os-state Generalized \
  --hyper-v-generation V2 \
  --features SecurityType=TrustedLaunchSupported \
  --location "$LOCATION" \
  --output none

echo "Done. Gallery: $GALLERY, definition: $DEFINITION"
