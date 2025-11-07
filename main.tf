terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "local" {}
}

provider "aws" {
  region = "ap-south-1"
}

locals {
  common_tags = {
    Project     = "webapp"
    Environment = "dev"
    ManagedBy   = "Terraform"
  }
}

resource "aws_vpc" "webapp-vpc-main-dev" {
  cidr_block = "10.0.0.0/16"
  tags = merge(local.common_tags, {
    Name = "webapp-vpc-main-dev"
  })
}

resource "aws_subnet" "webapp-subnet-public-a-dev" {
  vpc_id                  = aws_vpc.webapp-vpc-main-dev.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "ap-south-1a"
  map_public_ip_on_launch = true
  tags = merge(local.common_tags, {
    Name = "webapp-subnet-public-a-dev"
  })

}

resource "aws_subnet" "webapp-subnet-public-b-dev" {
  vpc_id                  = aws_vpc.webapp-vpc-main-dev.id
  cidr_block              = "10.0.3.0/24"
  availability_zone       = "ap-south-1b"
  map_public_ip_on_launch = true
  tags                    = merge(local.common_tags, { Name = "webapp-subnet-public-b-dev" })
}

resource "aws_subnet" "webapp-subnet-private-a-dev" {
  vpc_id                  = aws_vpc.webapp-vpc-main-dev.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "ap-south-1a"
  map_public_ip_on_launch = false
  tags                    = merge(local.common_tags, { Name = "webapp-subnet-private-a-dev" })
}

resource "aws_subnet" "webapp-subnet-private-b-dev" {
  vpc_id                  = aws_vpc.webapp-vpc-main-dev.id
  cidr_block              = "10.0.4.0/24"
  availability_zone       = "ap-south-1b"
  map_public_ip_on_launch = false
  tags = merge(local.common_tags, {
    Name = "webapp-subnet-private-b-dev"
  })
}


resource "aws_internet_gateway" "webapp-igw-main-dev" {
  vpc_id = aws_vpc.webapp-vpc-main-dev.id
  tags = merge(local.common_tags, {
    Name = "webapp-igw-main-dev"
  })
}

resource "aws_route_table" "webapp-rt-public-dev" {
  vpc_id = aws_vpc.webapp-vpc-main-dev.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.webapp-igw-main-dev.id
  }
  tags = merge(local.common_tags, {
    Name = "webapp-rt-public-dev"
  })
}

resource "aws_route_table_association" "webapp-rta-public-a-dev" {
  subnet_id      = aws_subnet.webapp-subnet-public-a-dev.id
  route_table_id = aws_route_table.webapp-rt-public-dev.id
}

resource "aws_route_table_association" "webapp-rta-public-b-dev" {
  subnet_id      = aws_subnet.webapp-subnet-public-b-dev.id
  route_table_id = aws_route_table.webapp-rt-public-dev.id
}

resource "aws_eip" "webapp-eip-nat-a-dev" {
  domain = "vpc"
  tags = merge(local.common_tags, {
    Name = "webapp-eip-nat-a-dev"
  })

}

resource "aws_nat_gateway" "webapp-nat-a-dev" {
  allocation_id = aws_eip.webapp-eip-nat-a-dev.id
  subnet_id     = aws_subnet.webapp-subnet-public-a-dev.id
  tags          = merge(local.common_tags, { Name = "webapp-nat-a-dev" })
  depends_on    = [aws_internet_gateway.webapp-igw-main-dev]
}

resource "aws_eip" "webapp-eip-nat-b-dev" {
  domain = "vpc"
  tags   = merge(local.common_tags, { Name = "webapp-eip-nat-b-dev" })
}

resource "aws_nat_gateway" "webapp-nat-b-dev" {
  allocation_id = aws_eip.webapp-eip-nat-b-dev.id
  subnet_id     = aws_subnet.webapp-subnet-public-b-dev.id
  tags          = merge(local.common_tags, { Name = "webapp-nat-b-dev" })
  depends_on    = [aws_internet_gateway.webapp-igw-main-dev]
}

resource "aws_route_table" "webapp-rt-private-dev" {
  vpc_id = aws_vpc.webapp-vpc-main-dev.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.webapp-nat-a-dev.id
  }
  tags = merge(local.common_tags, { Name = "webapp-rt-private-dev" })
}

resource "aws_route_table_association" "webapp-rta-private-a-dev" {
  subnet_id      = aws_subnet.webapp-subnet-private-a-dev.id
  route_table_id = aws_route_table.webapp-rt-private-dev.id
}

resource "aws_route_table_association" "webapp-rta-private-b-dev" {
  subnet_id      = aws_subnet.webapp-subnet-private-b-dev.id
  route_table_id = aws_route_table.webapp-rt-private-dev.id
}
resource "aws_ecs_cluster" "webapp-ecs-cluster-main-dev" {
  name = "webapp-ecs-cluster-main-dev"
  tags = merge(local.common_tags, { Name = "webapp-ecs-cluster-main-dev" })
}

resource "aws_iam_role" "webapp-iam-role-ecs-execution-dev" {
  name = "webapp-iam-role-ecs-execution-dev"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
  tags = merge(local.common_tags, { Name = "webapp-iam-role-ecs-execution-dev" })
}

resource "aws_iam_role_policy_attachment" "webapp-iam-policy-attach-ecs-execution-dev" {
  role       = aws_iam_role.webapp-iam-role-ecs-execution-dev.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_ecs_task_definition" "webapp-ecs-task-web-dev" {
  family                   = "webapp-ecs-task-web-dev"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.webapp-iam-role-ecs-execution-dev.arn

  container_definitions = jsonencode([ 
    {
      name      = "nginx"
      image     = "nginx:latest"
      essential = true  
      portMappings = [
        {
          containerPort = 80
          hostPort      = 80
        }
      ]
      logConfiguration = { 
        logDriver = "awslogs"
        options = {
          awslogs-group         = "/ecs/webapp-nginx-dev"
          awslogs-region        = "ap-south-1"
          awslogs-stream-prefix = "ecs"
        }
      }
    }
  ])

  tags = merge(local.common_tags, { Name = "webapp-ecs-task-web-dev" })
}

resource "aws_cloudwatch_log_group" "webapp-ecs-log-group-dev" {
  name              = "/ecs/webapp-nginx-dev"
  retention_in_days = 7
  tags              = merge(local.common_tags, { Name = "webapp-ecs-log-group-dev" })
}

resource "aws_security_group" "webapp-sg-alb-dev" {
  name_prefix = "webapp-sg-alb-dev"
  vpc_id      = aws_vpc.webapp-vpc-main-dev.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "webapp-sg-alb-dev" })

}

resource "aws_security_group" "webapp-sg-ecs-web-dev" {
  name_prefix = "webapp-sg-ecs-web-dev"
  vpc_id      = aws_vpc.webapp-vpc-main-dev.id
  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.webapp-sg-alb-dev.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "webapp-sg-ecs-web-dev" })
}

resource "aws_lb" "webapp-alb-main-dev" {
  name               = "webapp-alb-main-dev"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.webapp-sg-alb-dev.id]
  subnets            = [aws_subnet.webapp-subnet-public-a-dev.id, aws_subnet.webapp-subnet-public-b-dev.id]

  tags = merge(local.common_tags, { Name = "webapp-alb-main-dev" })
}
resource "aws_lb_target_group" "webapp-tg-ecs-web-dev" {
  name     = "webapp-tg-ecs-web-dev"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.webapp-vpc-main-dev.id
  target_type = "ip" 

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = merge(local.common_tags, { Name = "webapp-tg-ecs-web-dev" })
}

resource "aws_lb_listener" "webapp-alb-listener-http-dev" {
  load_balancer_arn = aws_lb.webapp-alb-main-dev.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.webapp-tg-ecs-web-dev.arn
  }
}

resource "aws_ecs_service" "webapp-ecs-service-web-dev" {
  name            = "webapp-ecs-service-web-dev"
  cluster         = aws_ecs_cluster.webapp-ecs-cluster-main-dev.id
  task_definition = aws_ecs_task_definition.webapp-ecs-task-web-dev.arn
  desired_count   = 2 
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = [aws_subnet.webapp-subnet-private-a-dev.id, aws_subnet.webapp-subnet-private-b-dev.id]
    security_groups  = [aws_security_group.webapp-sg-ecs-web-dev.id]
    assign_public_ip = false 
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.webapp-tg-ecs-web-dev.arn
    container_name   = "nginx"
    container_port   = 80
  }

  lifecycle {
    ignore_changes = [task_definition, desired_count] 
  }

  tags = merge(local.common_tags, { Name = "webapp-ecs-service-web-dev" })
}

resource "aws_appautoscaling_target" "webapp-ecs-service-scaling-dev" {
  max_capacity       = 10
  min_capacity       = 2
  resource_id        = "service/${aws_ecs_cluster.webapp-ecs-cluster-main-dev.name}/${aws_ecs_service.webapp-ecs-service-web-dev.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "webapp-ecs-service-scaling-policy-dev" {
  name               = "webapp-ecs-cpu-scaling-dev"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.webapp-ecs-service-scaling-dev.resource_id
  scalable_dimension = aws_appautoscaling_target.webapp-ecs-service-scaling-dev.scalable_dimension
  service_namespace  = aws_appautoscaling_target.webapp-ecs-service-scaling-dev.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value = 70  # Scale at 70% CPU
  }
}

output "vpc_id" {
  value = aws_vpc.webapp-vpc-main-dev.id
}

output "public_subnet_ids" {
  value       = [aws_subnet.webapp-subnet-public-a-dev.id, aws_subnet.webapp-subnet-public-b-dev.id]
  description = "Public subnet IDs"
}

output "private_subnet_ids" {
  value       = [aws_subnet.webapp-subnet-private-a-dev.id, aws_subnet.webapp-subnet-private-b-dev.id]
  description = "Private subnet IDs"
}

output "alb_dns_name" {
  value       = aws_lb.webapp-alb-main-dev.dns_name
  description = "ALB DNS—visit http://this for Nginx!"
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.webapp-ecs-cluster-main-dev.name
}

output "ecs_service_name" {
  value = aws_ecs_service.webapp-ecs-service-web-dev.name
}