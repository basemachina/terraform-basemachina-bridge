mock_provider "google" {}

variables {
  project_id = "test-gcp-project"
  tenant_id  = "tenant-test"
}

run "default_bm_only_keeps_exact_existing_env_vars" {
  command = plan

  assert {
    condition     = length(google_cloud_run_v2_service.bridge.template[0].containers[0].env) == 3
    error_message = "Default BM-only configuration must emit exactly the 3 existing environment variables"
  }
}

run "techsupport_enabled_appends_oidc_env_vars" {
  command = plan

  variables {
    techsupport_oidc_jwks_url = "https://tech-support.example.com/.well-known/jwks.json"
    techsupport_oidc_issuer   = "https://tech-support.example.com"
    techsupport_org_id        = "ws_org_123"
  }

  assert {
    condition     = length(google_cloud_run_v2_service.bridge.template[0].containers[0].env) == 7
    error_message = "Tech-Support configuration must emit 7 environment variables (3 BM + 4 Tech-Support)"
  }

  assert {
    condition = toset([
      for e in google_cloud_run_v2_service.bridge.template[0].containers[0].env : e.name
      ]) == toset([
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "TENANT_ID",
      "TECHSUPPORT_OIDC_JWKS_URL",
      "TECHSUPPORT_OIDC_ISSUER",
      "TECHSUPPORT_OIDC_AUDIENCE",
      "TECHSUPPORT_ORG_ID",
    ])
    error_message = "Unexpected container environment variable names"
  }
}

run "partial_techsupport_config_rejected_at_plan" {
  command = plan

  variables {
    techsupport_org_id = "ws_org_123"
  }

  expect_failures = [
    google_cloud_run_v2_service.bridge,
  ]
}

run "non_https_jwks_url_rejected" {
  command = plan

  variables {
    techsupport_oidc_jwks_url = "http://tech-support.example.com/.well-known/jwks.json"
    techsupport_oidc_issuer   = "https://tech-support.example.com"
    techsupport_org_id        = "ws_org_123"
  }

  expect_failures = [
    var.techsupport_oidc_jwks_url,
  ]
}

run "colliding_issuer_rejected" {
  command = plan

  variables {
    techsupport_oidc_jwks_url = "https://tech-support.example.com/.well-known/jwks.json"
    techsupport_oidc_issuer   = "basemachina.com"
    techsupport_org_id        = "ws_org_123"
  }

  expect_failures = [
    var.techsupport_oidc_issuer,
  ]
}
