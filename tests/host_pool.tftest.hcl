mock_provider "azurerm" {
  mock_data "azurerm_subscription" {
    defaults = {
      subscription_id = "00000000-0000-0000-0000-000000000000"
    }
  }

  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000000"
    }
  }

  # Generated mock IDs are random strings; resources that parse IDs need real-looking ones.
  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk"
    }
  }

  mock_resource "azurerm_key_vault" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk/providers/Microsoft.KeyVault/vaults/t-test-dsk-kv"
    }
  }

  mock_resource "azurerm_key_vault_secret" {
    defaults = {
      id = "https://t-test-dsk-kv.vault.azure.net/secrets/secret/00000000000000000000000000000000"
    }
  }

  mock_resource "azurerm_storage_share" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk-data/providers/Microsoft.Storage/storageAccounts/ttestdskprofiles/fileServices/default/shares/profiles"
    }
  }

  mock_resource "azurerm_virtual_desktop_workspace" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk/providers/Microsoft.DesktopVirtualization/workspaces/t-test-dsk"
    }
  }

  mock_resource "azurerm_virtual_desktop_application_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk/providers/Microsoft.DesktopVirtualization/applicationGroups/t-test-dsk-desktop"
    }
  }
}

mock_provider "azapi" {}
mock_provider "azuread" {}
mock_provider "random" {}

variables {
  name              = "dsk"
  subscription_name = "t-test"
  subnet_id         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-hosts"
  # The default data collection rule needs a workspace.
  log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-logs/providers/Microsoft.OperationalInsights/workspaces/log-test"
}

# Marketplace image lookups are data sources; return fixed SKU and version lists.
override_data {
  target = data.azapi_resource_list.image_offer_skus[0]
  values = {
    output = {
      names = ["win11-23h2-avd", "win11-24h2-avd", "win11-24h2-ent"]
    }
  }
}

override_data {
  target = data.azapi_resource_list.image_offer_sku_versions[0]
  values = {
    output = {
      names = ["26200.10251.261209", "26100.99999.261209", "26200.10251.261208", "26200.9974.261109"]
    }
  }
}

override_data {
  target = data.azapi_resource_list.desktops[0]
  values = {
    output = {
      value = [{ name = "SessionDesktop", object_id = "00000000-0000-0000-0000-000000000099" }]
    }
  }
}

override_resource {
  target = azapi_resource.avd_host_pool
  values = {
    id       = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk/providers/Microsoft.DesktopVirtualization/hostPools/t-test-dsk"
    identity = { principal_id = "00000000-0000-0000-0000-000000000010" }
  }
}

run "defaults" {
  command = apply

  assert {
    condition     = azurerm_resource_group.main.name == "t-test-dsk"
    error_message = "Resource group should be named '<subscription>-<name>'."
  }

  assert {
    condition     = azapi_resource.avd_host_pool.name == "t-test-dsk"
    error_message = "Host pool should be named '<subscription>-<name>'."
  }

  assert {
    condition     = azapi_resource.avd_host_pool.body.properties.managementType == "Automated"
    error_message = "Host pool should use automated session host management."
  }

  assert {
    condition     = startswith(azapi_resource.avd_host_pool.body.properties.customRdpProperty, "enablerdsaadauth:i:1;")
    error_message = "Entra ID RDP authentication should always be enabled."
  }

  assert {
    condition     = local.use_avd_sku == "win11-24h2-avd"
    error_message = "The latest '-avd' image SKU should be selected."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.imageInfo.marketplaceInfo.exactVersion == "26200.10251.261209"
    error_message = "The numerically greatest Marketplace image version should be selected regardless of API order."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.imageInfo.type == "Marketplace" && !contains(keys(azapi_resource.avd_host_config[0].body.properties.imageInfo), "customInfo")
    error_message = "Marketplace imageInfo should be emitted by default without customInfo."
  }

  assert {
    condition     = length(azurerm_role_assignment.pool_custom_image_reader) == 0
    error_message = "No custom image Reader assignment should be created for Marketplace images."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.vmNamePrefix == "ttestdsk"
    error_message = "VM name prefix should default to subscription and name without dashes."
  }

  assert {
    condition     = !contains(keys(azapi_resource.avd_host_config[0].body.properties), "customConfigurationScriptUrl")
    error_message = "customConfigurationScriptUrl should be omitted by default."
  }

  assert {
    condition     = length(azurerm_key_vault.main) == 1 && length(random_password.main) == 1
    error_message = "A key vault with generated admin credentials should be created by default."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.vmAdminCredentials.passwordKeyVaultSecretUri == azurerm_key_vault_secret.host_pool_admin_password[0].id
    error_message = "Host configuration should use the generated password secret."
  }

  assert {
    condition     = azuread_group.avd_host_group.dynamic_membership[0].rule == "(device.displayName -startsWith \"ttestdsk\") and (device.deviceOSType -eq \"Windows\")"
    error_message = "Host device group should match VMs by name prefix."
  }

  assert {
    condition     = azurerm_role_assignment.avd_network_contributor[0].scope == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test"
    error_message = "VNet permissions should be scoped to the VNet extracted from subnet_id."
  }

  assert {
    condition     = length(azurerm_virtual_desktop_application_group.desktop) == 1 && length(azurerm_virtual_desktop_application_group.app) == 0
    error_message = "Only a desktop application group should be created by default."
  }

  assert {
    condition     = azurerm_virtual_desktop_application_group.desktop[0].name == "t-test-dsk-desktop"
    error_message = "Desktop application group should be named '<host pool>-desktop'."
  }

  assert {
    condition     = output.desktop_connection_uri["SessionDesktop"] == "ms-avd:connect?resourceid=00000000-0000-0000-0000-000000000099&username=${local.avd_username}"
    error_message = "Desktop connection URIs should be built from the desktop object IDs."
  }

  assert {
    condition     = toset([for s in azurerm_virtual_desktop_scaling_plan.main.schedule : s.name]) == toset(["Weekdays", "Sunday-patch"])
    error_message = "Default scaling schedules should be created."
  }

  assert {
    condition     = alltrue([for s in azurerm_virtual_desktop_scaling_plan.main.schedule : s.peak_load_balancing_algorithm == "DepthFirst"])
    error_message = "Scaling schedules should inherit the host pool load balancer type."
  }

  assert {
    condition     = azurerm_virtual_desktop_scaling_plan.main.exclusion_tag == null
    error_message = "The scaling plan should have no exclusion tag by default."
  }

  assert {
    condition     = output.fslogix == null && output.fslogix_bootstrap == null && length(module.fslogix) == 0
    error_message = "FSLogix should be disabled by default."
  }
}

run "scaling_exclusion_tag" {
  command = plan

  variables {
    scaling_exclusion_tag = "no-schedule"
  }

  assert {
    condition     = azurerm_virtual_desktop_scaling_plan.main.exclusion_tag == "no-schedule"
    error_message = "The scaling plan should use the configured VM exclusion tag name."
  }
}

run "rejects_blank_scaling_exclusion_tag" {
  command = plan

  variables {
    scaling_exclusion_tag = " "
  }

  expect_failures = [var.scaling_exclusion_tag]
}

run "remote_apps_and_existing_key_vault" {
  command = apply

  variables {
    group_type            = "Both"
    vm_name_prefix        = "avdtest"
    key_vault_id          = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-kv/providers/Microsoft.KeyVault/vaults/kv-test"
    kv_username_secret_id = "https://kv-test.vault.azure.net/secrets/username"
    kv_password_secret_id = "https://kv-test.vault.azure.net/secrets/password"
    applications = {
      notepad = {
        path = "C:\\Windows\\System32\\notepad.exe"
      }
    }
  }

  assert {
    condition     = length(azurerm_key_vault.main) == 0 && length(random_password.main) == 0
    error_message = "No key vault should be created when key_vault_id is set."
  }

  assert {
    condition     = azurerm_role_assignment.pool_vault_secrets_user[0].scope == var.key_vault_id
    error_message = "The host pool should be granted access to the existing key vault."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.vmAdminCredentials.usernameKeyVaultSecretUri == "https://kv-test.vault.azure.net/secrets/username"
    error_message = "Existing username secret should be used."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.vmNamePrefix == "avdtest"
    error_message = "vm_name_prefix should override the generated prefix."
  }

  assert {
    condition     = length(azurerm_virtual_desktop_application_group.desktop) == 1 && length(azurerm_virtual_desktop_application_group.app) == 1
    error_message = "Both desktop and RemoteApp groups should be created."
  }

  assert {
    condition     = azurerm_virtual_desktop_application.apps["notepad"].command_line_argument_policy == "DoNotAllow"
    error_message = "Applications should not allow command line arguments by default."
  }
}

run "preparation_without_provisioning" {
  command = apply

  variables {
    hostconfig_provisioning_enabled = false
    create_app_group                = false
    create_data_collection_rule     = false
    assign_vnet_permission          = false
    assign_avd_vnet_permission      = false
  }

  assert {
    condition     = length(azapi_resource.avd_host_config) == 0 && length(azapi_resource.avd_host_management) == 0
    error_message = "No session host configuration should be created when provisioning is disabled."
  }

  assert {
    condition     = output.hostconfig == null
    error_message = "hostconfig output should be null when provisioning is disabled."
  }

  assert {
    condition     = length(azurerm_virtual_desktop_application_group.desktop) == 0 && output.desktop_group == null
    error_message = "No application groups should be created when create_app_group = false."
  }

  assert {
    condition     = length(azurerm_monitor_data_collection_rule.avd_insights) == 0
    error_message = "The data collection rule should be optional."
  }

  assert {
    condition     = length(azurerm_role_assignment.pool_network_contributor) == 0 && length(azurerm_role_assignment.avd_network_contributor) == 0
    error_message = "VNet permissions should be optional."
  }
}

run "explicit_image_and_script" {
  command = plan

  variables {
    hostconfig_image_sku                       = "win11-23h2-avd"
    hostconfig_image_version                   = "22631.1000.230101"
    hostconfig_custom_configuration_script_url = "https://example.com/scripts/configure.ps1"
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.imageInfo.marketplaceInfo.sku == "win11-23h2-avd"
    error_message = "An explicit image SKU should be used as-is."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.imageInfo.marketplaceInfo.exactVersion == "22631.1000.230101"
    error_message = "An explicit image version should be used as-is."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.customConfigurationScriptUrl == "https://example.com/scripts/configure.ps1"
    error_message = "customConfigurationScriptUrl should be passed through."
  }
}

# FSLogix resources use prevent_destroy, so these runs stay in plan mode.
run "fslogix_defaults" {
  command = plan

  variables {
    fslogix = {
      storage_account_name       = "ttestdskprofiles"
      private_endpoint_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-pe"
      user_group_ids             = { users = "00000000-0000-0000-0000-000000000001" }
      administrator_group_ids    = { admins = "00000000-0000-0000-0000-000000000002" }
    }
  }

  override_module {
    target = module.fslogix
    outputs = {
      storage_account = {
        id                  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk-data/providers/Microsoft.Storage/storageAccounts/ttestdskprofiles"
        name                = "ttestdskprofiles"
        resource_group_name = "t-test-dsk-data"
      }
      private_endpoints = {
        file = {
          id                         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk-data/providers/Microsoft.Network/privateEndpoints/pe-file"
          private_service_connection = [{ private_ip_address = "10.0.0.5" }]
        }
      }
    }
  }

  assert {
    condition     = azurerm_resource_group.fslogix["profiles"].name == "t-test-dsk-data"
    error_message = "FSLogix data should get its own '<host pool>-data' resource group by default."
  }

  assert {
    condition     = azurerm_storage_share.fslogix["profiles"].name == "profiles" && azurerm_storage_share.fslogix["profiles"].quota == 100
    error_message = "The profile share should default to 'profiles' with a 100 GiB quota."
  }

  assert {
    condition     = local.fslogix_profile_path == "\\\\ttestdskprofiles.file.core.windows.net\\profiles"
    error_message = "Profile path should be the SMB UNC path of the share."
  }

  assert {
    condition     = length(regexall("__PROFILE_PATH__|__HOST_PREFIX_BASE64__|__CONTENT_VERSION__", local.fslogix_bootstrap_content)) == 0
    error_message = "All placeholders in the bootstrap script should be rendered."
  }

  assert {
    condition     = length(local.fslogix_admin_assignments) == 3
    error_message = "Each administrator group should get SMB elevated, privileged and reader roles."
  }

  assert {
    condition     = azurerm_role_assignment.fslogix_users["users"].role_definition_name == "Storage File Data SMB Share Contributor"
    error_message = "Profile users should get SMB share contributor on the share."
  }

  assert {
    condition     = length(azapi_update_resource.fslogix_share_provisioning) == 0
    error_message = "Provisioned v1 defaults should not patch share IOPS or throughput."
  }
}

run "fslogix_provisioned_v2" {
  command = plan

  variables {
    name           = "avdhost"
    vm_name_prefix = "pgisavd01"
    fslogix = {
      storage_account_name              = "ttestavdprofiles"
      private_endpoint_subnet_id        = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-pe"
      user_group_ids                    = { users = "00000000-0000-0000-0000-000000000001" }
      administrator_group_ids           = { admins = "00000000-0000-0000-0000-000000000002" }
      provisioned_billing_model_version = "V2"
      quota_gib                         = 64
      provisioned_iops                  = 3500
      provisioned_bandwidth_mibps       = 125
    }
  }

  override_module {
    target = module.fslogix
    outputs = {
      storage_account = {
        id                  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-avdhost-data/providers/Microsoft.Storage/storageAccounts/ttestavdprofiles"
        name                = "ttestavdprofiles"
        resource_group_name = "t-test-avdhost-data"
      }
      private_endpoints = {
        file = {
          id                         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-avdhost-data/providers/Microsoft.Network/privateEndpoints/pe-file"
          private_service_connection = [{ private_ip_address = "10.0.0.5" }]
        }
      }
    }
  }

  assert {
    condition     = azurerm_storage_share.fslogix["profiles"].quota == 64
    error_message = "Provisioned v2 shares should accept storage below the v1 100 GiB minimum."
  }

  assert {
    condition     = azapi_update_resource.fslogix_share_provisioning["profiles"].body.properties.provisionedIops == 3500 && azapi_update_resource.fslogix_share_provisioning["profiles"].body.properties.provisionedBandwidthMibps == 125
    error_message = "Provisioned v2 IOPS and throughput should be patched onto the share."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.vmNamePrefix == "pgisavd01"
    error_message = "A nine-character VM name prefix should be accepted."
  }

  assert {
    condition     = azuread_group.avd_host_group.dynamic_membership[0].rule == "(device.displayName -startsWith \"pgisavd01\") and (device.deviceOSType -eq \"Windows\")"
    error_message = "Host device group should match the configured VM name prefix."
  }
}

run "fslogix_v1_rejects_provisioned_iops" {
  command = plan

  variables {
    fslogix = {
      storage_account_name       = "ttestdskprofiles"
      private_endpoint_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-pe"
      user_group_ids             = { users = "00000000-0000-0000-0000-000000000001" }
      administrator_group_ids    = { admins = "00000000-0000-0000-0000-000000000002" }
      provisioned_iops           = 3500
    }
  }

  expect_failures = [var.fslogix]
}

run "invalid_vm_name_prefix_length" {
  command = plan

  variables {
    vm_name_prefix = "pgisavd00001"
  }

  expect_failures = [var.vm_name_prefix]
}

run "long_pool_name_with_explicit_vm_name_prefix" {
  command = plan

  variables {
    name           = "avdhosts01"
    vm_name_prefix = "avdhosts001"
  }

  assert {
    condition     = azapi_resource.avd_host_pool.name == "t-test-avdhosts01" && azurerm_resource_group.main.name == "t-test-avdhosts01"
    error_message = "A 10-character pool name should be accepted and used for the pool and resource group."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.vmNamePrefix == "avdhosts001"
    error_message = "An explicitly supplied 11-character VM name prefix should be accepted unchanged."
  }
}

run "generated_ten_character_vm_name_prefix" {
  command = plan

  variables {
    subscription_name = "p-avd"
    name              = "sqlmgt"
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.vmNamePrefix == "pavdsqlmgt"
    error_message = "A generated 10-character VM name prefix should be accepted unchanged."
  }
}

run "generated_vm_name_prefix_too_long" {
  command = plan

  variables {
    name = "avd0001"
  }

  expect_failures = [azapi_resource.avd_host_config]
}

run "fslogix_must_not_use_host_resource_group" {
  command = plan

  variables {
    fslogix = {
      storage_account_name       = "ttestdskprofiles"
      private_endpoint_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-pe"
      user_group_ids             = { users = "00000000-0000-0000-0000-000000000001" }
      administrator_group_ids    = { admins = "00000000-0000-0000-0000-000000000002" }
      create_resource_group      = false
      resource_group_name        = "t-test-dsk"
    }
  }

  override_module {
    target = module.fslogix
    outputs = {
      storage_account = {
        id                  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk/providers/Microsoft.Storage/storageAccounts/ttestdskprofiles"
        name                = "ttestdskprofiles"
        resource_group_name = "t-test-dsk"
      }
      private_endpoints = {
        file = {
          id                         = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/t-test-dsk-data/providers/Microsoft.Network/privateEndpoints/pe-file"
          private_service_connection = [{ private_ip_address = "10.0.0.5" }]
        }
      }
    }
  }

  expect_failures = [azurerm_storage_share.fslogix["profiles"]]
}

run "fslogix_rejects_group_names" {
  command = plan

  variables {
    fslogix = {
      storage_account_name       = "ttestdskprofiles"
      private_endpoint_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/snet-pe"
      user_group_ids             = { users = "Example Users" }
      administrator_group_ids    = { admins = "00000000-0000-0000-0000-000000000002" }
    }
  }

  expect_failures = [var.fslogix]
}

run "invalid_name_length" {
  command = plan

  variables {
    name = "avdhosts001"
  }

  expect_failures = [var.name]
}

run "invalid_group_type" {
  command = plan

  variables {
    group_type = "Desktops"
  }

  expect_failures = [var.group_type]
}

run "invalid_script_url" {
  command = plan

  variables {
    hostconfig_custom_configuration_script_url = "http://example.com/configure.ps1"
  }

  expect_failures = [var.hostconfig_custom_configuration_script_url]
}

run "custom_gallery_image_version" {
  command = apply

  variables {
    hostconfig_image_type      = "Custom"
    hostconfig_custom_image_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/galleries/galtest/images/win11-avd/versions/1.0.0"
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.imageInfo.type == "Custom"
    error_message = "imageInfo.type should be Custom."
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.imageInfo.customInfo.resourceId == var.hostconfig_custom_image_id
    error_message = "imageInfo.customInfo.resourceId should match hostconfig_custom_image_id."
  }

  assert {
    condition     = !contains(keys(azapi_resource.avd_host_config[0].body.properties.imageInfo), "marketplaceInfo")
    error_message = "marketplaceInfo must be omitted when using a Custom image."
  }

  assert {
    condition     = length(data.azapi_resource_list.image_offer_skus) == 0 && length(data.azapi_resource_list.image_offer_sku_versions) == 0
    error_message = "Marketplace image data sources should not be queried for Custom images."
  }

  assert {
    condition     = length(azurerm_role_assignment.pool_custom_image_reader) == 1
    error_message = "A Reader role assignment should be created for the host pool identity by default."
  }

  assert {
    condition     = azurerm_role_assignment.pool_custom_image_reader[0].role_definition_name == "Reader" && azurerm_role_assignment.pool_custom_image_reader[0].scope == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/galleries/galtest"
    error_message = "Gallery image Reader assignment should be scoped to the parent Azure Compute Gallery."
  }
}

run "custom_gallery_image_definition_and_opt_out_rbac" {
  command = plan

  variables {
    hostconfig_image_type          = "Custom"
    hostconfig_custom_image_id     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/galleries/galtest/images/win11-avd"
    assign_custom_image_permission = false
  }

  assert {
    condition     = azapi_resource.avd_host_config[0].body.properties.imageInfo.customInfo.resourceId == var.hostconfig_custom_image_id
    error_message = "Gallery image definition IDs should be accepted."
  }

  assert {
    condition     = length(azurerm_role_assignment.pool_custom_image_reader) == 0
    error_message = "assign_custom_image_permission = false should skip the Reader role assignment."
  }
}

run "custom_managed_image" {
  command = plan

  variables {
    hostconfig_image_type      = "Custom"
    hostconfig_custom_image_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/images/win11-custom"
  }

  assert {
    condition     = azurerm_role_assignment.pool_custom_image_reader[0].scope == var.hostconfig_custom_image_id
    error_message = "Managed image Reader assignment should be scoped to the managed image resource."
  }
}

run "custom_image_staged_preparation" {
  command = plan

  variables {
    hostconfig_provisioning_enabled = false
    hostconfig_image_type           = "Custom"
    hostconfig_custom_image_id      = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/galleries/galtest/images/win11-avd/versions/1.0.0"
  }

  assert {
    condition     = length(azapi_resource.avd_host_config) == 0 && length(azurerm_role_assignment.pool_custom_image_reader) == 1
    error_message = "Custom image Reader assignment should still be created during staged preparation."
  }
}

run "invalid_image_type" {
  command = plan

  variables {
    hostconfig_image_type = "CustomImage"
  }

  expect_failures = [var.hostconfig_image_type]
}

run "invalid_custom_image_id" {
  command = plan

  variables {
    hostconfig_image_type      = "Custom"
    hostconfig_custom_image_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/galleries/galtest"
  }

  expect_failures = [var.hostconfig_custom_image_id]
}

run "custom_image_requires_id" {
  command = plan

  variables {
    hostconfig_image_type = "Custom"
  }

  expect_failures = [azapi_resource.avd_host_pool]
}

run "marketplace_rejects_custom_image_id" {
  command = plan

  variables {
    hostconfig_custom_image_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/galleries/galtest/images/win11-avd/versions/1.0.0"
  }

  expect_failures = [azapi_resource.avd_host_pool]
}

run "custom_image_rejects_marketplace_override" {
  command = plan

  variables {
    hostconfig_image_type      = "Custom"
    hostconfig_custom_image_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-images/providers/Microsoft.Compute/galleries/galtest/images/win11-avd/versions/1.0.0"
    hostconfig_image_sku       = "win11-24h2-avd"
  }

  expect_failures = [azapi_resource.avd_host_pool]
}
