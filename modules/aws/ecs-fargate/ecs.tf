# ========================================
# Data Sources
# ========================================
# 現在のAWSリージョンを取得（CloudWatch Logsで使用）

data "aws_region" "current" {}

locals {
  techsupport_any_set = (
    var.techsupport_oidc_jwks_url != null ||
    var.techsupport_oidc_issuer != null ||
    nonsensitive(var.techsupport_org_id != null)
  )

  techsupport_all_set = (
    var.techsupport_oidc_jwks_url != null &&
    var.techsupport_oidc_issuer != null &&
    nonsensitive(var.techsupport_org_id != null)
  )

  techsupport_environment = local.techsupport_all_set ? [
    {
      name  = "TECHSUPPORT_OIDC_JWKS_URL"
      value = var.techsupport_oidc_jwks_url
    },
    {
      name  = "TECHSUPPORT_OIDC_ISSUER"
      value = var.techsupport_oidc_issuer
    },
    {
      name  = "TECHSUPPORT_OIDC_AUDIENCE"
      value = var.techsupport_oidc_audience
    },
    {
      name  = "TECHSUPPORT_ORG_ID"
      value = var.techsupport_org_id
    }
  ] : []

  connection_target_environment = concat(
    length(var.allowed_target_hosts) > 0 ? [
      {
        name  = "ALLOWED_TARGET_HOSTS"
        value = join(",", var.allowed_target_hosts)
      }
    ] : [],
    var.block_link_local ? [] : [
      {
        name  = "BLOCK_LINK_LOCAL"
        value = "false"
      }
    ],
    var.block_loopback ? [
      {
        name  = "BLOCK_LOOPBACK"
        value = "true"
      }
    ] : []
  )
}

# ========================================
# ECS Cluster
# ========================================
# Fargate タスクを実行するための論理的なクラスター
# - Container Insights有効化でメトリクス収集
# - サーバーレス環境（インスタンス管理不要）

resource "aws_ecs_cluster" "main" {
  name = "${var.name_prefix}basemachina-bridge"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.name_prefix}basemachina-bridge"
    }
  )
}

# ========================================
# ECS Task Definition
# ========================================
# Bridgeコンテナの実行仕様を定義
# - Fargateタイプでサーバーレス実行
# - awsvpcネットワークモードでENI割り当て
# - CloudWatch Logsへのログ転送設定

resource "aws_ecs_task_definition" "bridge" {
  family                   = "${var.name_prefix}basemachina-bridge"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.task_execution.arn

  container_definitions = jsonencode([
    {
      name  = "bridge"
      image = local.bridge_image_uri

      portMappings = [
        {
          containerPort = var.port
          protocol      = "tcp"
        }
      ]

      environment = concat(
        [
          {
            name  = "FETCH_INTERVAL"
            value = var.fetch_interval
          },
          {
            name  = "FETCH_TIMEOUT"
            value = var.fetch_timeout
          },
          {
            name  = "PORT"
            value = tostring(var.port)
          },
          {
            name  = "TENANT_ID"
            value = var.tenant_id
          }
        ],
        local.techsupport_environment,
        local.connection_target_environment
      )

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.bridge.name
          "awslogs-region"        = data.aws_region.current.region
          "awslogs-stream-prefix" = "bridge"
        }
      }
    }
  ])

  lifecycle {
    precondition {
      condition     = !local.techsupport_any_set || local.techsupport_all_set
      error_message = "techsupport_oidc_jwks_url, techsupport_oidc_issuer, and techsupport_org_id must either all be set or all be null."
    }
  }

  tags = var.tags
}

# ========================================
# ECS Service
# ========================================
# Fargateタスクのライフサイクル管理
# - desired_countに基づいてタスク数を維持
# - ALBターゲットグループへの自動登録
# - プライベートサブネット配置でセキュリティ確保

resource "aws_ecs_service" "bridge" {
  name            = "${var.name_prefix}basemachina-bridge"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.bridge.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.bridge.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.bridge.arn
    container_name   = "bridge"
    container_port   = var.port
  }

  depends_on = [
    aws_lb_listener.https
  ]

  tags = var.tags
}
