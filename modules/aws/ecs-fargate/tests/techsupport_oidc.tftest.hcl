mock_provider "aws" {}

variables {
  vpc_id             = "vpc-0123456789abcdef0"
  private_subnet_ids = ["subnet-0123456789abcdef0"]
  public_subnet_ids  = ["subnet-0123456789abcdef1"]
  certificate_arn    = "arn:aws:acm:ap-northeast-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  tenant_id          = "tenant-test"
  domain_name        = "bridge.example.com"
  route53_zone_id    = "Z00000000000000000000"
}

run "default_bm_only_keeps_exact_existing_env_vars" {
  command = plan

  assert {
    condition     = length(jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment) == 4
    error_message = "Default BM-only configuration must emit exactly the 4 existing environment variables"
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
    condition     = length(jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment) == 8
    error_message = "Tech-Support configuration must emit 8 environment variables (4 BM + 4 Tech-Support)"
  }

  assert {
    condition = toset([
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.name
      ]) == toset([
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "PORT",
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
    aws_ecs_task_definition.bridge,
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
