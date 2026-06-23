terraform {
    required_providers {
      aws = {
        source = "hashicorp/aws"
        version = "~> 5.92"
      }
    }
    required_version = ">= 1.2"
}

provider "aws" {
    region = "eu-west-3"
}

data "aws_ami" "ubuntu" {
    most_recent = true
    owners = ["099720109477"]
    filter {
        name = "name"
        values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
    }
}

data "aws_vpc" "default" {
    default = true
}

#Création de la clé SSH
resource "tls_private_key" "pk" {
    algorithm = "RSA"
    rsa_bits = 4096
    }

resource "aws_key_pair" "generated_key" {
    key_name = "registry-key-terraform"
    public_key = tls_private_key.pk.public_key_openssh
    }

resource "local_file" "ssh_key" {
    filename = "${path.module}/registry-key-terraform.pem"
    content = tls_private_key.pk.private_key_pem
    file_permission = "0400"
    }


resource "aws_security_group" "app_server_sg" {
    name = "app-server-sg"
    description = "Allow inbound traffic on port 5000 and 5432, allow all outbound"
    vpc_id = data.aws_vpc.default.id

    ingress {
        description = "Allow SSH"
        from_port = 22
        to_port = 22
        protocol = "tcp"
        cidr_blocks = ["0.0.0.0/0"]
    }

    ingress {
        description = "Allow api python port"
        from_port = 5000
        to_port = 5000
        protocol = "tcp"
        cidr_blocks = ["0.0.0.0/0"]
    }

    ingress {
        description = "Allow postgres port"
        from_port = 5432
        to_port = 5432
        protocol = "tcp"
        cidr_blocks = ["0.0.0.0/0"]
    }

    egress {
       description = "Allow all outbound traffic"
        from_port = 0
        to_port = 0
        protocol = "-1"
        cidr_blocks = ["0.0.0.0/0"]
    }

    tags = {
        Name = "app-server-sg"
    }
}

resource "aws_instance" "registry_server" {
    ami = data.aws_ami.ubuntu.id
    instance_type = "t3.micro"
    key_name = aws_key_pair.generated_key.key_name
    vpc_security_group_ids = [aws_security_group.app_server_sg.id]

    root_block_device {
        volume_size = 20
        volume_type = "gp3"
        }

    tags = {
        Name = "Terraform-Registry-Server"
        }
    }

output "instance_ip" {
    value = aws_instance.registry_server.public_ip
    }