terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.80"
    }
  }

  # Remote state: created once by hand (az CLI), not by this Terraform.
  backend "azurerm" {
    resource_group_name  = "rg-urlmagic-tfstate"
    storage_account_name = "sturlmagictfstate"
    container_name       = "tfstate"
    key                  = "prod.tfstate"
  }
}

provider "azurerm" {
  features {}
}
