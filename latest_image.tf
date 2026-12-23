data "azurerm_subscription" "current" {}

data "azapi_resource_list" "image_offer_skus" {
  count                  = var.hostconfig_image_type == "Marketplace" ? 1 : 0
  type                   = "Microsoft.Compute/locations/publishers/artifacttypes/offers/skus@2025-04-01"
  parent_id              = "/Subscriptions/${local.subscription}/Providers/Microsoft.Compute/Locations/${var.hostconfig_image_publisher_location}/Publishers/${var.hostconfig_image_publisher}/ArtifactTypes/VMImage/Offers/${var.hostconfig_image_offer}"
  response_export_values = { "names" : "[].name" }
  depends_on             = [data.azurerm_subscription.current]
}

data "azapi_resource_list" "image_offer_sku_versions" {
  count                  = var.hostconfig_image_type == "Marketplace" ? 1 : 0
  type                   = "Microsoft.Compute/locations/publishers/artifacttypes/offers/skus/versions@2025-04-01"
  parent_id              = "/Subscriptions/${local.subscription}/Providers/Microsoft.Compute/Locations/${var.hostconfig_image_publisher_location}/Publishers/${var.hostconfig_image_publisher}/ArtifactTypes/VMImage/Offers/${var.hostconfig_image_offer}/Skus/${local.use_avd_sku}"
  response_export_values = { "names" : "[].name" }

  depends_on = [data.azapi_resource_list.image_offer_skus]
}

locals {
  subscription = data.azurerm_subscription.current.subscription_id

  sku_names     = var.hostconfig_image_type == "Marketplace" ? data.azapi_resource_list.image_offer_skus[0].output.names : []
  avd_sku_names = [for name in local.sku_names : name if endswith(name, "-avd")]
  # select last in avd_sku_names
  latest_avd_sku = length(local.avd_sku_names) > 0 ? local.avd_sku_names[length(local.avd_sku_names) - 1] : null
  use_avd_sku    = var.hostconfig_image_type != "Marketplace" ? null : (var.hostconfig_image_sku != "avd-latest" ? var.hostconfig_image_sku : local.latest_avd_sku)

  avd_sku_version_names = var.hostconfig_image_type == "Marketplace" ? data.azapi_resource_list.image_offer_sku_versions[0].output.names : []
  # Pad each numeric component to the same width so string sorting respects numeric version order.
  avd_version_component_width = max(concat([1], flatten([
    for version in local.avd_sku_version_names : [for component in split(".", version) : length(component)]
  ]))...)
  avd_sku_versions_sorted = sort([
    for version in local.avd_sku_version_names :
    "${join(".", [for component in split(".", version) : format("%0${local.avd_version_component_width}d", tonumber(component))])}|${version}"
  ])
  latest_avd_sku_version = length(local.avd_sku_versions_sorted) > 0 ? split("|", local.avd_sku_versions_sorted[length(local.avd_sku_versions_sorted) - 1])[1] : null
  use_avd_sku_version    = var.hostconfig_image_type != "Marketplace" ? null : (var.hostconfig_image_version != "latest" ? var.hostconfig_image_version : local.latest_avd_sku_version)

  # Scope gallery Reader assignments to the gallery itself so galleries/read, images/read,
  # and versions/read are all inherited without recreating the assignment on version updates.
  custom_image_gallery_id = var.hostconfig_custom_image_id == null ? null : try(
    regex("(?i)^(/subscriptions/[^/[:space:]]+/resourceGroups/[^/[:space:]]+/providers/Microsoft\\.Compute/galleries/[^/[:space:]]+)/images/", var.hostconfig_custom_image_id)[0],
    null
  )
  custom_image_rbac_scope = var.hostconfig_custom_image_id == null ? null : coalesce(local.custom_image_gallery_id, var.hostconfig_custom_image_id)

  marketplace_image_inputs_overridden = (
    var.hostconfig_image_publisher != "MicrosoftWindowsDesktop" ||
    var.hostconfig_image_publisher_location != "NorwayEast" ||
    var.hostconfig_image_offer != "windows-11" ||
    var.hostconfig_image_sku != "avd-latest" ||
    var.hostconfig_image_version != "latest"
  )
}