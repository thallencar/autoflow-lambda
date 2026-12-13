terraform {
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

  filename         = "../target/autoflow-lambda-1.0-SNAPSHOT.jar"
  source_code_hash = filebase64sha256("../target/autoflow-lambda-1.0-SNAPSHOT.jar")

  environment {
    variables = {
      DB_URL      = "jdbc:postgresql://${aws_db_instance.autoflow_db.endpoint}/autoflow"
      DB_USER     = "autoflow_admin"
      DB_PASSWORD = var.db_password
    }
  }
}

output "rds_endpoint" {
  value = aws_db_instance.autoflow_db.address
}