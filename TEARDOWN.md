# Singleton teardown and migration limitations

## Confirmed API limitation

The module manages two singleton children of its host pool:

| Terraform resource | ARM child (API `2025-03-01-preview`) | Supported resource operations |
| --- | --- | --- |
| `azapi_resource.avd_host_config[0]` | `sessionHostConfigurations/default` | GET, PUT, PATCH |
| `azapi_resource.avd_host_management[0]` | `sessionHostManagements/default` | GET, PUT, PATCH |

Neither child has a DELETE operation in the [versioned Azure REST specification](https://github.com/Azure/azure-rest-api-specs/blob/436fd672014049415ceb6aac6ef64a36a683bb6c/specification/desktopvirtualization/resource-manager/Microsoft.DesktopVirtualization/DesktopVirtualization/preview/2025-03-01-preview/desktopvirtualization.json).
This is not inferred from their singleton names. The separate provisioning and update control operations are POST actions, not deletion APIs.

The [wl-gis production apply on 9 December 2026](https://github.com/miljodir/wl-gis/actions/runs/48345448864/job/148452613788) attempted to delete management children of two retired pools. Both returned `405 Method Not Allowed`. The configuration child's lack of DELETE is confirmed by the specification, **not** by an observed failure in that run.

## Why there is no transparent module-only fix yet

The checked-in AzAPI lock selects 2.9.0; the module permits compatible 2.x releases. The following mechanisms were also checked against AzAPI 2.14.0:

| Mechanism | Behavior and limitation |
| --- | --- |
| Keep `azapi_resource` | Preserves creation with PUT, updates, refresh/drift detection, dependencies, outputs, and existing state addresses. Its Delete implementation calls DELETE and suppresses only not-found errors, not HTTP 405. There is no documented skip-delete argument. |
| `azapi_update_resource` | Delete is a no-op, but creation first reads an **existing** target and fails if absent. A fresh host pool is not sufficient evidence that these children already exist. This is not a safe substitute for their CreateOrUpdate operations. It also does not implement cross-type state moves from `azapi_resource`. |
| `azapi_resource_action` with PUT and `when = "apply"` | Can send a creation/update request without a destroy action, but Read only retains Terraform state: it does not refresh child properties or detect remote drift. It has no transparent cross-type state migration from `azapi_resource`. |
| `lifecycle.ignore_changes` / `prevent_destroy` | Ignoring property changes does not suppress DELETE. Preventing destruction blocks retirement rather than completing it, and does not protect resources whose configuration has been removed. |
| `removed` with `lifecycle { destroy = false }` | Forgets selected state without deleting Azure objects. This is an explicit migration/retirement decision, not a skip-delete setting on a managed resource. It must not abandon a live host pool or its other resources. |

Sources: AzAPI [resource documentation](https://github.com/Azure/terraform-provider-azapi/blob/v2.14.0/docs/resources/resource.md), [resource Delete implementation](https://github.com/Azure/terraform-provider-azapi/blob/v2.14.0/internal/services/azapi_resource.go), [update resource implementation](https://github.com/Azure/terraform-provider-azapi/blob/v2.14.0/internal/services/azapi_update_resource.go), [action resource implementation](https://github.com/Azure/terraform-provider-azapi/blob/v2.14.0/internal/services/azapi_resource_action_resource.go), and Terraform [removed blocks](https://developer.hashicorp.com/terraform/language/block/removed) / [resource lifecycle](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle).

Consequently, this change intentionally leaves HCL, provider constraints, outputs, and both existing address migrations unchanged. No teardown fix is claimed. Replacing the resource types would trade a visible retirement failure for provisioning, drift, or state-migration regressions.

## Existing pools and already-orphaned state

1. Keep `hostconfig_provisioning_enabled = true` for provisioned pools. Setting it to false requests child deletion; it does not stop provisioning safely. Updating supported properties while retaining the pool remains unchanged.
2. Before retirement, review the consuming repository's PR-generated plan for both child addresses, the host pool, session hosts, related permissions/secrets, and persistent data. Host-pool deletion must not be assumed to clean up every associated VM, disk, NIC, or profile resource.
3. If a reviewed downstream migration uses `removed` blocks with `destroy = false`, scope them only to the unsupported children of the retiring pools. Validate address syntax and scope using that repository's Terraform version and PR workflow. Do not forget the whole module or unrelated/live pool instances. The parent must remain managed and scheduled for deletion, with dependent-resource ordering and cleanup reviewed; forgetting children alone leaves their configuration active while the parent survives.
4. Treat parent deletion as the intended ownership boundary for these singleton configurations, not proof of successful service cleanup. Confirm the retired parent and children are gone after the separately authorized deployment, and verify associated compute/data cleanup. Until then, teardown is incomplete.

When an entire module call or a `for_each` instance has already been removed, its resource configuration is absent. Terraform deletes those orphaned objects using the resource type and attributes in state. **Updating this module cannot inject a new lifecycle option into that absent configuration.** A future provider enhancement must explicitly define whether it works for old orphan state; a module setting alone would still require a reviewed upgrade while the module remains configured.

Any downstream state-only retirement remediation is separate from this documentation change. It requires its own PR plan and authorization; this change neither modifies consuming state nor deploys or applies anything.

## Release and validation caveats

This is documentation-only: publishing a module version containing it does not unblock existing HTTP 405 failures. A transparent implementation needs a supported AzAPI/provider deletion policy (or a service-supported DELETE), plus regression coverage for fresh provisioning, property updates, refresh/drift, existing-state migration, replacement, and removal of the whole module. That behavior is not available in the versions reviewed above.

Native mocked-provider tests can validate rendered configuration and plan contracts, but cannot prove Azure accepts PUT/PATCH/DELETE or that the provider issues no DELETE during retirement. Even a successful real plan does not execute the deletion endpoint. Live lifecycle verification would require a separately authorized disposable workload and its deployment workflow, not a production retry.
