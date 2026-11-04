terraform {
  required_version = ">= 1.5, < 2.0"
  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = ">= 0.130, < 1.0"
    }
  }
}

# Authentication comes from YC_TOKEN; do not write tokens into tfvars.
provider "yandex" {
  folder_id = var.folder_id
  zone      = "ru-central1-d"
}

variable "folder_id" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

variable "operator_cidrs" {
  description = "Current operator public IPv4 with /32; SSH and the panel are exposed only to them."
  type        = list(string)
  validation {
    condition     = length(var.operator_cidrs) > 0 && alltrue([for c in var.operator_cidrs : can(cidrhost(c, 0)) && endswith(c, "/32")])
    error_message = "Provide the operator IPv4 /32."
  }
}

variable "subnet_id" {
  description = "Existing subnet to reuse without modifying its configuration."
  type        = string
}

variable "mail_fqdn" {
  description = "Mail host name inside the local mail domain, e.g. mail.example.ru; empty keeps the default hostname."
  type        = string
  default     = ""
}

data "yandex_vpc_subnet" "shared" {
  subnet_id = var.subnet_id
}

# ispmanager 6 supports Ubuntu 22.04; exim4 paths in the course instruction match Debian/Ubuntu.
data "yandex_compute_image" "ubuntu" {
  family    = "ubuntu-2204-lts"
  folder_id = "standard-images"
}

resource "yandex_vpc_security_group" "mail" {
  name       = "netology-mail-lab"
  network_id = data.yandex_vpc_subnet.shared.network_id
  ingress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = var.operator_cidrs
    description    = "Operator SSH and tunnels"
  }
  ingress {
    protocol       = "TCP"
    port           = 1500
    v4_cidr_blocks = var.operator_cidrs
    description    = "ispmanager panel"
  }
  ingress {
    protocol       = "TCP"
    port           = 443
    v4_cidr_blocks = var.operator_cidrs
    description    = "Roundcube over HTTPS"
  }
  # Mail is exchanged locally per the course instruction, so SMTP stays closed to the internet.
  ingress {
    protocol       = "ICMP"
    v4_cidr_blocks = var.operator_cidrs
    description    = "Operator reachability diagnostics"
  }
  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_compute_instance" "mail" {
  name        = "netology-mail-lab"
  hostname    = "netology-mail-lab"
  platform_id = "standard-v3"
  zone        = "ru-central1-d"
  labels = {
    purpose    = "netology-ispmanager-mail"
    disposable = "true"
  }
  resources {
    cores         = 2
    core_fraction = 100
    memory        = 4
  }
  boot_disk {
    auto_delete = true
    initialize_params {
      name     = "netology-mail-lab-boot"
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-hdd"
      size     = 20
    }
  }
  network_interface {
    subnet_id          = data.yandex_vpc_subnet.shared.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.mail.id]
  }
  metadata = {
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key   = trimspace(var.ssh_public_key)
      bootstrap_script = templatefile("${path.module}/bootstrap-mail.sh", { mail_fqdn = var.mail_fqdn })
    })
  }
}

output "public_ip" {
  value = yandex_compute_instance.mail.network_interface[0].nat_ip_address
}

output "internal_ip" {
  value = yandex_compute_instance.mail.network_interface[0].ip_address
}

output "instance_id" {
  value = yandex_compute_instance.mail.id
}
