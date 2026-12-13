# Azure Windows Server 2025 Golden Image

Build a patched, hardened Windows Server 2025 image in Azure, store it in an **Azure Compute Gallery**, and deploy VMs from it. Built with **Packer**, so every image is repeatable and the same every time.

Written for people who don't get much hands-on time with this in their day job. Every step says what to run and why.

> **Now builds Windows Server 2025** (Datacenter: Azure Edition, Gen 2), the latest Windows Server release on Azure. The repo name still says 2022 so existing links keep working. Already ran the 2022 version? Re-run Step 4: it creates the new `winsrv2025-azure-edition` image definition next to the old one.

---

## What is a golden image?

A golden image is a "master copy" of a server. Instead of building every VM by hand (install updates, set the time zone, turn off old protocols...), you do it once, capture it, and every new VM starts from that known-good state.

```
Azure Marketplace image  ->  Packer build VM  ->  configure + patch + sysprep  ->  Compute Gallery  ->  your VMs
 (Windows Server 2025)       (temporary)           (scripts/)                      (versioned image)
```

## What's in this repo

| Path | What it does |
|---|---|
| `packer/winsrv2025.pkr.hcl` | The Packer template: what to build, where, and in what order |
| `packer/example.auto.pkrvars.hcl.sample` | Your settings (subscription, region, version) |
| `scripts/01-baseline.ps1` | UK time zone and locale, RDP NLA, disables SMBv1 and TLS 1.0/1.1, Defender, common tools |
| `scripts/02-cleanup.ps1` | Shrinks the image (component store, temp files, logs) |
| `scripts/03-sysprep.ps1` | Generalises the VM so each copy gets its own identity |
| `infra/setup-gallery.sh` / `.ps1` | One-off setup of the resource group, gallery and image definition |

---

## Step-by-step guide

### Step 1: Install the tools

You need the **Azure CLI** and **Packer** on your machine (or use Azure Cloud Shell, which already has the CLI).

**Windows (PowerShell as admin):**
```powershell
winget install Microsoft.AzureCLI
winget install Hashicorp.Packer
```

**macOS:**
```bash
brew install azure-cli
brew tap hashicorp/tap && brew install hashicorp/tap/packer
```

Check both work:
```bash
az version
packer version
```

### Step 2: Sign in to Azure

```bash
az login
az account list --output table
az account set --subscription "<your subscription name or ID>"
az account show --query id -o tsv   # copy this, it's your subscription ID
```

The Packer template uses `use_azure_cli_auth = true`, so it reuses this login. No service principal or client secret to manage.

> Your account needs **Contributor** on the subscription (Packer creates a temporary resource group for the build VM, then deletes it).

### Step 3: Clone this repo

```bash
git clone https://github.com/flewis5/azure-winsrv2022-golden-image.git
cd azure-winsrv2022-golden-image
```

### Step 4: Create the gallery (one-off)

The Compute Gallery is where your images live, with version numbers. You only do this once.

**Bash / Cloud Shell:**
```bash
chmod +x infra/setup-gallery.sh
./infra/setup-gallery.sh
```

**PowerShell:**
```powershell
./infra/setup-gallery.ps1
```

This creates:
- Resource group `rg-golden-images` in `uksouth`
- Gallery `gal_golden_images`
- Image definition `winsrv2025-azure-edition` (Gen 2, Trusted Launch supported)

Want different names? Set them first, for example `RG=rg-images LOCATION=ukwest ./infra/setup-gallery.sh`, and use the same names in Step 5.

### Step 5: Fill in your settings

```bash
cp packer/example.auto.pkrvars.hcl.sample packer/winsrv2025.auto.pkrvars.hcl
```

Open `packer/winsrv2025.auto.pkrvars.hcl` and set at least `subscription_id`. This file is git-ignored so your IDs never end up on GitHub.

### Step 6: Initialise and check the template

```bash
cd packer
packer init .        # downloads the Azure and windows-update plugins
packer fmt .         # tidies formatting
packer validate .    # catches mistakes before you spend money
```

You want to see `The configuration is valid.`

### Step 7: Build the image

```bash
packer build .
```

What happens (roughly 45 to 90 minutes, mostly Windows Update):

1. Packer creates a temporary resource group and a Windows Server 2025 VM
2. Connects over WinRM (HTTPS) with a random password
3. Runs `01-baseline.ps1`
4. Installs all Windows updates, rebooting as needed
5. Runs `02-cleanup.ps1`
6. Runs `03-sysprep.ps1` (waits for the Azure agents, then generalises)
7. Captures the disk into your gallery as version `1.0.0`
8. Deletes the temporary VM and resource group

If it fails part-way, add `-on-error=ask` so you can RDP in and look before it tidies up:
```bash
packer build -on-error=ask .
```

### Step 8: Check the image exists

```bash
az sig image-version list \
  --resource-group rg-golden-images \
  --gallery-name gal_golden_images \
  --gallery-image-definition winsrv2025-azure-edition \
  --output table
```

### Step 9: Deploy a VM from the image

```bash
IMAGE_ID=$(az sig image-version show \
  --resource-group rg-golden-images \
  --gallery-name gal_golden_images \
  --gallery-image-definition winsrv2025-azure-edition \
  --gallery-image-version 1.0.0 \
  --query id -o tsv)

az group create --name rg-test-vms --location uksouth

az vm create \
  --resource-group rg-test-vms \
  --name vm-gold-01 \
  --image "$IMAGE_ID" \
  --size Standard_D2s_v5 \
  --security-type TrustedLaunch \
  --admin-username azureadmin \
  --admin-password '<a strong password>' \
  --public-ip-sku Standard
```

> For anything beyond a test, don't open RDP to the internet. Use **Azure Bastion** or a VPN.

### Step 10: Check the VM is right

RDP in and run:
```powershell
Get-TimeZone                                    # GMT Standard Time
Get-Culture                                     # en-GB
(Get-SmbServerConfiguration).EnableSMB1Protocol # False
Get-HotFix | Sort-Object InstalledOn -Desc | Select -First 5
```

### Step 11: Monthly refresh

Patch Tuesday is the second Tuesday of each month. To roll a new image:

1. Bump `image_version` (for example `1.0.0` to `1.1.0`)
2. Run `packer build .`
3. Deploy new VMs from the new version, test, then retire the old one

```bash
packer build -var "image_version=1.1.0" .
```

### Step 12: Clean up test resources

```bash
az group delete --name rg-test-vms --yes --no-wait
```

Keep `rg-golden-images`: that's where your images live. Each image version costs a small amount in storage per region.

---

## Troubleshooting

| Problem | Likely cause / fix |
|---|---|
| `Timeout waiting for WinRM` | Corporate firewall blocking 5986 outbound, or a policy blocking public IPs. Try from Cloud Shell, or add `virtual_network_name` to use a private network |
| `AuthorizationFailed` | Your account needs Contributor on the subscription |
| Image version already exists | Bump `image_version`; versions can't be overwritten |
| `HyperVGeneration mismatch` | The image definition must be V2 for the Azure Edition SKU. Re-run Step 4 with a new definition name |
| VM from image stuck "provisioning" | Sysprep didn't finish. Make sure `03-sysprep.ps1` is the last provisioner and nothing runs after it |
| Build is slow | Normal: Windows Update is most of it. A bigger `vm_size` helps a bit |

## Customising

- Add your own steps as new scripts (for example `scripts/01b-install-apps.ps1`) and add a `provisioner "powershell"` block **before** sysprep.
- Change region with `location` and `replication_regions` (for example add `ukwest` for DR).
- Change locale defaults in `01-baseline.ps1`.

## Licence

MIT
