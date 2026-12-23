
variable "name" {
  type        = string
  description = "shortname og the hostpool. eg. aksmgt, sqlmgt"
  validation {
    condition     = length(var.name) <= 10
    error_message = "The name can be a maximum of 10 characters"
  }
}

variable "vm_name_prefix" {
  type        = string
  description = "If you don't want a dynamically generated name prefix, specify it here. AVD names session hosts '<prefix>-<n>' with an unpadded sequential number starting at 0 (e.g. prefix-0, prefix-1)."
  default     = ""
  validation {
    condition     = length(var.vm_name_prefix) < 10
    error_message = "The VM name prefix must be fewer than 10 characters."
  }
}

variable "subscription_name" {
  type        = string
  description = "Name of the subscription"
}

variable "location" {
  type        = string
  description = "location for storage account"
  default     = "norwayeast"
}

variable "hostpool_location" {
  type        = string
  description = "location for workspace and hostpool"
  default     = "westeurope"
}

variable "hostconfig_disk_type" {
  type        = string
  default     = "StandardSSD_LRS"
  description = "The type of disk to use for the virtual machines in the host pool."
}

variable "hostconfig_security_type" {
  type        = string
  default     = "TrustedLaunch"
  description = "The security type for the virtual machines. TrustedLaunch enables Secure Boot and vTPM by default."

  validation {
    condition     = contains(["ConfidentialVM", "Standard", "TrustedLaunch"], var.hostconfig_security_type)
    error_message = "hostconfig_security_type must be ConfidentialVM, Standard, or TrustedLaunch."
  }
}

variable "hostconfig_secure_boot_enabled" {
  type        = bool
  default     = true
  description = "Whether Secure Boot is enabled for the virtual machines."
}

variable "hostconfig_vtpm_enabled" {
  type        = bool
  default     = true
  description = "Whether virtual TPM is enabled for the virtual machines."
}

variable "hostconfig_vm_size" {
  type        = string
  default     = "Standard_D4as_v6"
  description = "The size of the virtual machines in the host pool."
}

variable "hostconfig_image_type" {
  type        = string
  default     = "Marketplace"
  nullable    = false
  description = "The type of image to use for session hosts: Marketplace or Custom."

  validation {
    condition     = contains(["Marketplace", "Custom"], var.hostconfig_image_type)
    error_message = "hostconfig_image_type must be Marketplace or Custom."
  }
}

variable "hostconfig_custom_image_id" {
  type        = string
  default     = null
  description = "Resource ID of an Azure Compute Gallery image version (recommended), gallery image definition, or managed image when hostconfig_image_type is Custom. Must be null when hostconfig_image_type is Marketplace."

  validation {
    condition = var.hostconfig_custom_image_id == null ? true : can(regex(
      "(?i)^/subscriptions/[^/[:space:]]+/resourceGroups/[^/[:space:]]+/providers/Microsoft\\.Compute/(galleries/[^/[:space:]]+/images/[^/[:space:]]+(/versions/[^/[:space:]]+)?|images/[^/[:space:]]+)$",
      var.hostconfig_custom_image_id
    ))
    error_message = "hostconfig_custom_image_id must be null or an Azure Compute Gallery image version/definition ID or managed image resource ID."
  }
}

variable "hostconfig_image_publisher" {
  type        = string
  default     = "MicrosoftWindowsDesktop"
  description = "The publisher of the image to use for the virtual machines in the host pool."
}

variable "hostconfig_image_publisher_location" {
  type        = string
  default     = "NorwayEast"
  description = "The location of the image publisher to use for the virtual machines in the host pool. NOTE: Must be in CamelCase"
}

variable "hostconfig_image_offer" {
  type        = string
  default     = "windows-11"
  description = "The offer of the image to use for the virtual machines in the host pool."
}

variable "hostconfig_image_sku" {
  type        = string
  default     = "avd-latest"
  description = "The SKU of the image to use for the virtual machines in the host pool."
}

variable "hostconfig_image_version" {
  type        = string
  default     = "latest"
  description = "The version of the image to use for the virtual machines in the host pool."
}

variable "hostconfig_instance_count" {
  type        = number
  default     = 1
  description = "The number of instances to create for the virtual machines in the host pool."

  validation {
    condition     = var.hostconfig_instance_count >= 1 && floor(var.hostconfig_instance_count) == var.hostconfig_instance_count
    error_message = "hostconfig_instance_count must be a positive integer."
  }
}

variable "hostconfig_provisioning_enabled" {
  type        = bool
  default     = true
  nullable    = false
  description = "Create session host configuration and management resources. Set false only for initial preparation before enabling provisioning; disabling later removes these resources."
}

variable "hostconfig_custom_configuration_script_url" {
  type        = string
  default     = null
  description = "Publicly reachable HTTPS URL of a custom configuration PowerShell script. Use immutable, secret-free content. Null omits the property."

  validation {
    condition     = var.hostconfig_custom_configuration_script_url == null ? true : can(regex("^https://[^/?#[:space:]]+/", var.hostconfig_custom_configuration_script_url))
    error_message = "hostconfig_custom_configuration_script_url must be null or an HTTPS URL with a host and path."
  }
}

variable "hostconfig_set_drain_mode" {
  type        = bool
  default     = false
  nullable    = false
  description = "Place newly provisioned session hosts in drain mode until an operator verifies readiness and allows new sessions."
}

variable "hostconfig_delete_original_vm" {
  type        = bool
  default     = true
  nullable    = false
  description = "Delete original VMs during session host updates. Set false to retain deallocated originals; this does not protect resources from Terraform destroy."
}

variable "hostconfig_max_vms_removed" {
  type        = number
  default     = 2
  nullable    = false
  description = "Maximum number of session hosts unavailable concurrently during an update."

  validation {
    condition     = var.hostconfig_max_vms_removed >= 1 && floor(var.hostconfig_max_vms_removed) == var.hostconfig_max_vms_removed
    error_message = "hostconfig_max_vms_removed must be a positive integer."
  }
}

variable "hostconfig_failed_session_host_cleanup_policy" {
  type        = string
  default     = "KeepOne"
  nullable    = false
  description = "Cleanup policy for failed session host provisioning: KeepAll, KeepNone, or KeepOne."

  validation {
    condition     = contains(["KeepAll", "KeepNone", "KeepOne"], var.hostconfig_failed_session_host_cleanup_policy)
    error_message = "hostconfig_failed_session_host_cleanup_policy must be KeepAll, KeepNone, or KeepOne."
  }
}

variable "hostconfig_canary_policy" {
  type        = string
  default     = "Never"
  nullable    = false
  description = "Whether to provision a canary VM: Always, Auto, or Never."

  validation {
    condition     = contains(["Always", "Auto", "Never"], var.hostconfig_canary_policy)
    error_message = "hostconfig_canary_policy must be Always, Auto, or Never."
  }
}

variable "hostconfig_logoff_delay_minutes" {
  type        = number
  default     = 10
  nullable    = false
  description = "Grace period before signing users out during a session host update, from 0 to 60 minutes."

  validation {
    condition     = var.hostconfig_logoff_delay_minutes >= 0 && var.hostconfig_logoff_delay_minutes <= 60 && floor(var.hostconfig_logoff_delay_minutes) == var.hostconfig_logoff_delay_minutes
    error_message = "hostconfig_logoff_delay_minutes must be an integer between 0 and 60."
  }
}

variable "hostconfig_logoff_message" {
  type        = string
  default     = "AVD oppdateres, du blir logget av om 10 minutter"
  nullable    = false
  description = "Sign-out notification for session host updates, at most 260 characters."

  validation {
    condition     = length(var.hostconfig_logoff_message) <= 260
    error_message = "hostconfig_logoff_message must be at most 260 characters."
  }
}

variable "hostconfig_mdm_guid" {
  type        = string
  default     = "0000000a-0000-0000-c000-000000000000"
  description = "The MDM GUID to use for the virtual machines in the host pool to join Intune"
}

variable "workspace_friendly_name" {
  type        = string
  description = "A recognisable name for the workspace"
  default     = null
}

variable "workspace_description" {
  type        = string
  description = "A description of the workspace"
  default     = null
}

variable "hostpool_friendly_name" {
  type        = string
  description = "A recognisable name for the workspace"
  default     = null
}

variable "hostpool_description" {
  type        = string
  description = "A description of the hostpool"
  default     = null
}

variable "subnet_id" {
  type        = string
  description = "The ID of the subnet that the host pool should use"
}

variable "key_vault_id" {
  type        = string
  description = "Optional. The ID of an existing Key Vault that will be used for the host pool."
  default     = null
}

variable "kv_username_secret_id" {
  type        = string
  description = "Optional. The ID of the username secret in the Key Vault."
  default     = null
}

variable "kv_password_secret_id" {
  type        = string
  description = "Optional. The ID of the password secret in the Key Vault."
  default     = null
}

variable "assign_vnet_permission" {
  type        = bool
  description = "If true, the module will assign the 'Network Contributor' role to the host pool managed identity for the vnet."
  default     = true
}

variable "assign_avd_vnet_permission" {
  type        = bool
  description = "If true, the module will assign the 'Network Contributor' role to the AVD service principal for the vnet."
  default     = true
}

variable "assign_compute_permission" {
  type        = bool
  description = "If true, the module will assign the 'Desktop Virtualization Virtual Machine Contributor' role to the Host Pool managed identity for the specified resource group."
  default     = true
}

variable "assign_vault_permission" {
  type        = bool
  description = "If true, the module will assign the 'Key Vault Secrets User' role to the Host Pool managed identity for the specified Key Vault."
  default     = true
}

variable "assign_custom_image_permission" {
  type        = bool
  default     = true
  nullable    = false
  description = "If true and hostconfig_image_type is Custom, assigns the 'Reader' role to the host pool managed identity on the Azure Compute Gallery (for gallery images) or managed image resource."
}

variable "validate_environment" {
  type        = bool
  description = "Should the hostpool be a validation environment. Should not be enabled in production"
  default     = false
}

variable "start_vm_on_connect" {
  type        = bool
  default     = true
  description = "Should the VMs be started when a user connects to the hostpool"
}

variable "custom_rdp_properties" {
  type        = string
  default     = ""
  description = "Custom RDP properties for the hostpool. See https://docs.microsoft.com/en-us/azure/virtual-desktop/customize-rdp-properties"
}

variable "maximum_sessions_allowed" {
  type        = number
  description = "The maximum number of sessions allowed on a host in a host pool. This property is only applicable for session-based desktops."
  default     = 6
}

variable "load_balancer_type" {
  type        = string
  default     = "DepthFirst"
  description = "The type of load balancing to use for a host pool. Possible values are: BreadthFirst, DepthFirst, Persistent"
}

variable "preferred_app_group_type" {
  type        = string
  default     = "RailApplications"
  description = "The type of preferred application group type. Possible values are: Desktop, RailApplications"
}

variable "entra_id_host_group_prefix" {
  type        = string
  default     = "MDM Windows 11 AVD Devices"
  description = "Prefix for the host group name in Entra ID"
}

variable "create_data_collection_rule" {
  type        = bool
  default     = true
  description = "Whether to create a data collection rule for the host pool to send diagnostics to a Log Analytics workspace"
}

variable "log_analytics_workspace_id" {
  type        = string
  description = "The ID of the Log Analytics workspace to send diagnostics to"
  default     = null
}

######### Hostpool Scaling Variables #########

variable "enable_scaling" {
  type        = bool
  default     = true
  description = "Enable a default scaling of the hostpool"
}

variable "scaling_friendly_name" {
  type        = string
  default     = null
  description = "An optional friendly name for the scaling configuration"
}

variable "scaling_description" {
  type        = string
  default     = null
  description = "An optional description for the scaling configuration"
}

variable "scaling_timezone" {
  type        = string
  default     = "W. Europe Standard Time"
  description = "The time zone to use for the scaling configuration"
}

variable "scaling_exclusion_tag" {
  type        = string
  default     = null
  description = "Optional VM tag name that excludes tagged session hosts from Azure Virtual Desktop autoscale."

  validation {
    condition     = var.scaling_exclusion_tag == null ? true : trimspace(var.scaling_exclusion_tag) != ""
    error_message = "scaling_exclusion_tag must be a non-blank tag name or null."
  }
}

variable "scaling_schedules" {
  type = map(object({
    days_of_week                         = list(string)
    ramp_up_start_time                   = string
    ramp_up_load_balancing_algorithm     = optional(string)
    ramp_up_minimum_hosts_percent        = optional(number)
    ramp_up_capacity_threshold_percent   = number
    peak_start_time                      = string
    peak_load_balancing_algorithm        = optional(string)
    ramp_down_start_time                 = string
    ramp_down_load_balancing_algorithm   = optional(string)
    ramp_down_minimum_hosts_percent      = number
    ramp_down_force_logoff_users         = bool
    ramp_down_wait_time_minutes          = number
    ramp_down_notification_message       = optional(string, "This host will soon shutdown. Save your work and sign out.")
    ramp_down_capacity_threshold_percent = optional(number)
    ramp_down_stop_hosts_when            = string
    off_peak_start_time                  = string
    off_peak_load_balancing_algorithm    = optional(string)
  }))
  description = "Optionally create your own scaling schedules. See https://learn.microsoft.com/en-us/azure/virtual-desktop/autoscale-scaling-plan#configure-a-schedule"
  default = {
    "Weekdays" = {
      days_of_week                         = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]
      ramp_up_start_time                   = "07:00"
      ramp_up_minimum_hosts_percent        = 0 # ensure scale to zero
      ramp_up_capacity_threshold_percent   = 50
      peak_start_time                      = "08:00"
      ramp_down_start_time                 = "16:45"
      ramp_down_minimum_hosts_percent      = 0
      ramp_down_force_logoff_users         = true
      ramp_down_wait_time_minutes          = 30
      ramp_down_capacity_threshold_percent = 100
      ramp_down_stop_hosts_when            = "ZeroActiveSessions"
      off_peak_start_time                  = "17:30"
    }
    "Sunday-patch" = {
      scaling_timezone                     = "UTC" # Match time zone in Github Actions Update cron as it always uses UTC
      days_of_week                         = ["Sunday"]
      ramp_up_start_time                   = "10:00"
      ramp_up_minimum_hosts_percent        = 100
      ramp_up_capacity_threshold_percent   = 100
      peak_start_time                      = "10:01"
      ramp_down_start_time                 = "12:30"
      ramp_down_minimum_hosts_percent      = 0
      ramp_down_force_logoff_users         = true
      ramp_down_wait_time_minutes          = 10
      ramp_down_capacity_threshold_percent = 100
      ramp_down_stop_hosts_when            = "ZeroActiveSessions"
      off_peak_start_time                  = "12:45"
    }
  }
}


######### Application Groups Variables #########

variable "create_app_group" {
  type        = bool
  default     = true
  description = "Whether to create an application group for the host pool"
}

variable "group_type" {
  type        = string
  default     = "Desktop"
  description = "What types of application groups to create. Can create dektop, remote app or both"
  validation {
    condition     = var.group_type == "Desktop" || var.group_type == "RemoteApp" || var.group_type == "Both"
    error_message = "variable \"type\" allowed values are \"Desktop\", \"RemoteApp\" or \"Both\""
  }
}

variable "desktop_application_group_name" {
  type        = string
  default     = "desktop"
  description = "Name of the desktop application group"
}

variable "desktop_group_friendly_name" {
  type        = string
  default     = null
  description = "Optional friendly name for the desktop application group"
}

variable "desktop_group_description" {
  type        = string
  default     = null
  description = "Optional description for the desktop application group"
}

variable "app_application_group_name" {
  type        = string
  default     = "apps"
  description = "Name of the remote application group"
}

variable "app_group_friendly_name" {
  type        = string
  default     = null
  description = "Optional friendly name for the remote application group"
}

variable "app_group_description" {
  type        = string
  default     = null
  description = "Optional description for the remote application group"
}

variable "desktop_users" {
  type        = list(string)
  default     = []
  description = "List of AAD users to assign to the desktop application group"
}

variable "desktop_groups" {
  type        = list(string)
  default     = []
  description = "List of AAD groups to assign to the desktop application group"
}

variable "app_users" {
  type        = list(string)
  default     = []
  description = "List of AAD users to assign to the remote application group"
}

variable "app_groups" {
  type        = list(string)
  default     = []
  description = "List of AAD groups to assign to the remote application group"
}

variable "applications" {
  type        = map(map(string))
  default     = {}
  description = "Map of applications to assign to the remote application group. Key is the application name, value is a map of properties. See https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_desktop_application for more information"
}

variable "default_desktop_display_name" {
  type        = string
  default     = null
  description = "Optional display name for the default desktop"
}
