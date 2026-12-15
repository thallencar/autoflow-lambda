terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    key          = "autoflow-lambda/terraform.tfstate"
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  default = "us-east-1"
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "jwt_secret" {
  type      = string
  sensitive = true

  validation {
    condition     = length(trimspace(var.jwt_secret)) >= 32
    error_message = "jwt_secret deve ter pelo menos 32 caracteres."
  }
}

variable "jwt_ttl_seconds" {
  type    = number
  default = 3600

  validation {
    condition     = var.jwt_ttl_seconds > 0
    error_message = "jwt_ttl_seconds deve ser maior que zero."
  }
}

variable "enable_app_proxy" {
  type    = bool
  default = false
}

variable "app_alb_listener_arn" {
  type    = string
  default = ""
}

variable "app_vpc_link_subnet_ids" {
  type    = list(string)
  default = []
}

variable "app_vpc_link_security_group_ids" {
  type    = list(string)
  default = []
}

data "aws_iam_role" "lab_role" {
  name = "LabRole"
}

resource "aws_security_group" "rds_sg" {
  name        = "autoflow-rds-sg"
  description = "Libera acesso PostgreSQL para testes e Lambda"

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"] # Facilita rodar schema.sql pelo GitHub Actions no lab
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_instance" "autoflow_db" {
  identifier             = "autoflow-db"
  engine                 = "postgres"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = "autoflow"
  username               = "autoflow_admin"
  password               = var.db_password
  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  publicly_accessible    = true
  skip_final_snapshot    = true
}

resource "aws_lambda_function" "auth_lambda" {
  function_name = "autoflow-auth-lambda"
  role          = data.aws_iam_role.lab_role.arn
  handler       = "autoflowlambda.adapters.inbound.lambda.AuthCpfLambdaHandler::handleRequest" # ajuste para sua classe Handler
  runtime       = "java21"
  timeout       = 30
  memory_size   = 512

  filename         = "../target/lambda.jar"
  source_code_hash = filebase64sha256("../target/lambda.jar")

  environment {
    variables = {
      DB_JDBC_URL     = "jdbc:postgresql://${aws_db_instance.autoflow_db.endpoint}/autoflow"
      DB_USER         = "autoflow_admin"
      DB_PASSWORD     = var.db_password
      JWT_SECRET      = var.jwt_secret
      JWT_TTL_SECONDS = tostring(var.jwt_ttl_seconds)
    }
  }
}

resource "aws_apigatewayv2_api" "auth_api" {
  name          = "autoflow-auth-api"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"]
    allow_methods = ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"]
    allow_headers = ["authorization", "content-type"]
    max_age       = 300
  }
}

resource "aws_apigatewayv2_integration" "auth_lambda" {
  api_id                 = aws_apigatewayv2_api.auth_api.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.auth_lambda.invoke_arn
  integration_method     = "POST"
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "auth_cpf" {
  api_id    = aws_apigatewayv2_api.auth_api.id
  route_key = "POST /auth/cpf"
  target    = "integrations/${aws_apigatewayv2_integration.auth_lambda.id}"
}

resource "aws_apigatewayv2_vpc_link" "app" {
  count = var.enable_app_proxy ? 1 : 0

  name               = "autoflow-app-vpc-link"
  subnet_ids         = var.app_vpc_link_subnet_ids
  security_group_ids = var.app_vpc_link_security_group_ids

  lifecycle {
    precondition {
      condition = (
        var.app_alb_listener_arn != "" &&
        length(var.app_vpc_link_subnet_ids) > 0 &&
        length(var.app_vpc_link_security_group_ids) > 0
      )
      error_message = "Para habilitar o proxy da aplicação, informe listener ALB, subnets e security groups do VPC Link."
    }
  }
}

resource "aws_apigatewayv2_integration" "app" {
  count = var.enable_app_proxy ? 1 : 0

  api_id                 = aws_apigatewayv2_api.auth_api.id
  integration_type       = "HTTP_PROXY"
  integration_uri        = var.app_alb_listener_arn
  integration_method     = "ANY"
  connection_type        = "VPC_LINK"
  connection_id          = aws_apigatewayv2_vpc_link.app[0].id
  payload_format_version = "1.0"
  request_parameters = {
    "overwrite:path" = "$request.path"
  }
}

resource "aws_apigatewayv2_route" "app_proxy" {
  count = var.enable_app_proxy ? 2 : 0

  api_id    = aws_apigatewayv2_api.auth_api.id
  route_key = count.index == 0 ? "ANY /{proxy+}" : "ANY /"
  target    = "integrations/${aws_apigatewayv2_integration.app[0].id}"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.auth_api.id
  name        = "$default"
  auto_deploy = true
}

resource "aws_lambda_permission" "allow_api_gateway" {
  statement_id  = "AllowExecutionFromAuthApiGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auth_lambda.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.auth_api.execution_arn}/*/*"
}

output "auth_api_url" {
  description = "URL pública da rota de autenticação por CPF."
  value       = "${aws_apigatewayv2_api.auth_api.api_endpoint}/auth/cpf"
}

output "rds_endpoint" {
  value = aws_db_instance.autoflow_db.address
}