packer {
  required_plugins {
    azure = {
      source  = "github.com/hashicorp/azure"
      version = ">= 2.1.0"
    }
    windows-update = {
      source  = "github.com/rgl/windows-update"
      version = ">= 0.16.0"
    }
  }
}

# ---------- Variables ----------

variable "subscription_id" {
  type        = string
  description = "Azure subscription ID to build in."
}

variable "location" {
  type    = string
  default = "uksouth"
}

variable "resource_group" {
  type        = string
  default     = "rg-golden-images"
  description = "Resource group that holds the Compute Gallery."
}

variable "gallery_name" {
  type    = string
  default = "gal_golden_images"
}

variable "image_definition" {
  type    = string
  default = "winsrv2022-azure-edition"
}

variable "image_version" {
  type        = string
  default     = "1.0.0"
  description = "Must be Major.Minor.Patch and unique in the definition."
}

variable "vm_size" {
  type    = string
  default = "Standard_D2s_v5"
}

variable "replication_regions" {
  type    = list(string)
  default = ["uksouth"]
}

variable "timezone" {
  type    = string
  default = "GMT Standard Time"
}

# ---------- Source ----------

source "azure-arm" "winsrv2022" {
  # Uses your current `az login` session, so no client secret is needed.
  use_azure_cli_auth = true
  subscription_id    = var.subscription_id

  location = var.location
  vm_size  = var.vm_size

  os_type         = "Windows"
  image_publisher = "MicrosoftWindowsServer"
  image_offer     = "WindowsServer"
  image_sku       = "2022-datacenter-azure-edition"
  image_version   = "latest"

  # Packer creates and deletes its own temporary resource group for the build VM.
  communicator   = "winrm"
  winrm_use_ssl  = true
  winrm_insecure = true
  winrm_timeout  = "15m"
  winrm_username = "packer"

  shared_image_gallery_destination {
    subscription         = var.subscription_id
    resource_group       = var.resource_group
    gallery_name         = var.gallery_name
    image_name           = var.image_definition
    image_version        = var.image_version
    replication_regions  = var.replication_regions
    storage_account_type = "Standard_LRS"
  }

  azure_tags = {
    purpose    = "golden-image-build"
    os         = "windows-server-2022"
    built_with = "packer"
  }
}

# ---------- Build ----------

build {
  name    = "winsrv2022-golden"
  sources = ["source.azure-arm.winsrv2022"]

  # 1. Baseline config (timezone, features, hardening, tools)
  provisioner "powershell" {
    script           = "${path.root}/../scripts/01-baseline.ps1"
    environment_vars = ["TIMEZONE=${var.timezone}"]
  }

  # 2. Patch fully, rebooting as often as needed
  provisioner "windows-update" {
    search_criteria = "IsInstalled=0"
    filters = [
      "exclude:$_.Title -like '*Preview*'",
      "include:$true",
    ]
    update_limit = 25
  }

  provisioner "windows-restart" {
    restart_timeout = "30m"
  }

  # 3. Clean up temp files and component store
  provisioner "powershell" {
    script = "${path.root}/../scripts/02-cleanup.ps1"
  }

  # 4. Generalise (sysprep) so every VM from the image gets a new identity
  provisioner "powershell" {
    script = "${path.root}/../scripts/03-sysprep.ps1"
  }
}
