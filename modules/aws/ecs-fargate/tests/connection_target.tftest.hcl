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

run "default_emits_no_connection_target_env_vars" {
  command = plan

  assert {
    condition = [
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.name
      ] == [
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "PORT",
      "TENANT_ID",
    ]
    error_message = "Default configuration must emit exactly the 4 existing environment variables in the existing order"
  }
}

run "explicit_defaults_emit_no_connection_target_env_vars" {
  command = plan

  variables {
    allowed_target_hosts = []
    block_link_local     = true
    block_loopback       = false
  }

  assert {
    condition = [
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.name
      ] == [
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "PORT",
      "TENANT_ID",
    ]
    error_message = "Explicit default values must emit exactly the 4 existing environment variables in the existing order"
  }
}

run "allowed_target_hosts_sets_comma_joined_env_var" {
  command = plan

  variables {
    allowed_target_hosts = ["db.internal:5432", "*.example.com", "10.0.0.0/8"]
  }

  assert {
    condition = [
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.name
      ] == [
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "PORT",
      "TENANT_ID",
      "ALLOWED_TARGET_HOSTS",
    ]
    error_message = "allowed_target_hosts must append only ALLOWED_TARGET_HOSTS"
  }

  assert {
    condition = one([
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.value
      if e.name == "ALLOWED_TARGET_HOSTS"
    ]) == "db.internal:5432,*.example.com,10.0.0.0/8"
    error_message = "ALLOWED_TARGET_HOSTS must be the entries joined with commas"
  }
}

run "block_link_local_false_sets_env_var" {
  command = plan

  variables {
    block_link_local = false
  }

  assert {
    condition = [
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.name
      ] == [
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "PORT",
      "TENANT_ID",
      "BLOCK_LINK_LOCAL",
    ]
    error_message = "block_link_local = false must append only BLOCK_LINK_LOCAL"
  }

  assert {
    condition = one([
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.value
      if e.name == "BLOCK_LINK_LOCAL"
    ]) == "false"
    error_message = "BLOCK_LINK_LOCAL must be \"false\""
  }
}

run "block_loopback_true_sets_env_var" {
  command = plan

  variables {
    block_loopback = true
  }

  assert {
    condition = [
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.name
      ] == [
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "PORT",
      "TENANT_ID",
      "BLOCK_LOOPBACK",
    ]
    error_message = "block_loopback = true must append only BLOCK_LOOPBACK"
  }

  assert {
    condition = one([
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.value
      if e.name == "BLOCK_LOOPBACK"
    ]) == "true"
    error_message = "BLOCK_LOOPBACK must be \"true\""
  }
}

run "all_connection_target_settings_append_after_techsupport_env_vars" {
  command = plan

  variables {
    techsupport_oidc_jwks_url = "https://tech-support.example.com/.well-known/jwks.json"
    techsupport_oidc_issuer   = "https://tech-support.example.com"
    techsupport_org_id        = "ws_org_123"
    allowed_target_hosts      = ["db.internal"]
    block_link_local          = false
    block_loopback            = true
  }

  assert {
    condition = [
      for e in jsondecode(aws_ecs_task_definition.bridge.container_definitions)[0].environment : e.name
      ] == [
      "FETCH_INTERVAL",
      "FETCH_TIMEOUT",
      "PORT",
      "TENANT_ID",
      "TECHSUPPORT_OIDC_JWKS_URL",
      "TECHSUPPORT_OIDC_ISSUER",
      "TECHSUPPORT_OIDC_AUDIENCE",
      "TECHSUPPORT_ORG_ID",
      "ALLOWED_TARGET_HOSTS",
      "BLOCK_LINK_LOCAL",
      "BLOCK_LOOPBACK",
    ]
    error_message = "Unexpected container environment variable names or order"
  }
}

run "empty_allowed_target_host_rejected" {
  command = plan

  variables {
    allowed_target_hosts = ["db.internal", ""]
  }

  expect_failures = [
    var.allowed_target_hosts,
  ]
}

run "allowed_target_host_with_scheme_rejected" {
  command = plan

  variables {
    allowed_target_hosts = ["https://api.example.com"]
  }

  expect_failures = [
    var.allowed_target_hosts,
  ]
}

run "allowed_target_host_with_comma_rejected" {
  command = plan

  variables {
    allowed_target_hosts = ["db.internal,api.example.com"]
  }

  expect_failures = [
    var.allowed_target_hosts,
  ]
}

run "allowed_target_host_with_whitespace_rejected" {
  command = plan

  variables {
    allowed_target_hosts = ["db.internal :5432"]
  }

  expect_failures = [
    var.allowed_target_hosts,
  ]
}
