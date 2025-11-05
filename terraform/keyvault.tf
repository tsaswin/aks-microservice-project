# Current Azure client configuration
data "azurerm_client_config" "current" {}

# Azure Key Vault for secrets management
resource "azurerm_key_vault" "main" {
  name                       = "${var.project_name}-${var.environment}-kv-${random_string.unique.result}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  # Network ACLs
  network_acls {
    bypass         = "AzureServices"
    default_action = "Allow"
  }

  # Enable RBAC authorization
  enable_rbac_authorization = true

  tags = local.common_tags
}

# Role assignment for AKS to access Key Vault secrets
resource "azurerm_role_assignment" "aks_keyvault" {
  principal_id                     = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
  role_definition_name             = "Key Vault Secrets User"
  scope                            = azurerm_key_vault.main.id
  skip_service_principal_aad_check = true
}

# Role assignment for current user to manage Key Vault
resource "azurerm_role_assignment" "current_user_keyvault" {
  principal_id         = data.azurerm_client_config.current.object_id
  role_definition_name = "Key Vault Administrator"
  scope                = azurerm_key_vault.main.id
}
