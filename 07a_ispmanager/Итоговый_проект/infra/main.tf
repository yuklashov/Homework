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

variable "server_fqdn" {
  description = "Server host name, SMTP HELO and MX target in the project domain: mail.learn.selectads.ru. Empty keeps the default hostname."
  type        = string
  default     = ""
}

variable "ssh_port" {
  description = "Non-default SSH port required by stage 1; login on 2222 was verified before retiring 22."
  type        = number
  default     = 2222
}

variable "core_fraction" {
  description = "100 while building, 50 while the expert reviews the running server."
  type        = number
  default     = 100
}

variable "enable_mail_ptr" {
  description = "Optional public host zone for the mail PTR. Enable only after separate budget approval."
  type        = bool
  default     = false
}

resource "yandex_dns_zone" "mail_ptr" {
  count       = var.enable_mail_ptr ? 1 : 0
  name        = "netology-mail-ptr"
  description = "Mail host A/PTR; public forward DNS stays at Beget"
  zone        = "mail.learn.selectads.ru."
  public      = true
}

data "yandex_vpc_subnet" "shared" {
  subnet_id = var.subnet_id
}

data "yandex_compute_image" "ubuntu" {
  family    = "ubuntu-2204-lts"
  folder_id = "standard-images"
}

# The ispmanager trial and domain A records use this IP.
# Keep it stable across stop/start for work and any later corrections.
resource "yandex_vpc_address" "portal" {
  name = "netology-portal-ip"
  dynamic "dns_record" {
    for_each = var.enable_mail_ptr ? [1] : []
    content {
      fqdn        = "mail.learn.selectads.ru."
      dns_zone_id = yandex_dns_zone.mail_ptr[0].id
      ttl         = 600
      ptr         = true
    }
  }
  external_ipv4_address {
    zone_id = "ru-central1-d"
  }
}

resource "yandex_vpc_security_group" "portal" {
  name       = "netology-portal"
  network_id = data.yandex_vpc_subnet.shared.network_id
  # Public ports required by the task: SMTP, HTTP (Let's Encrypt and redirect), HTTPS (site and Roundcube).
  dynamic "ingress" {
    for_each = { 25 = "SMTP", 80 = "HTTP", 443 = "HTTPS" }
    content {
      protocol       = "TCP"
      port           = ingress.key
      v4_cidr_blocks = ["0.0.0.0/0"]
      description    = ingress.value
    }
  }
  ingress {
    protocol       = "TCP"
    port           = var.ssh_port
    v4_cidr_blocks = var.operator_cidrs
    description    = "Operator SSH on the changed port"
  }
  ingress {
    protocol       = "TCP"
    port           = 1500
    v4_cidr_blocks = var.operator_cidrs
    description    = "ispmanager panel"
  }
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

resource "yandex_compute_instance" "portal" {
  name                      = "netology-portal"
  hostname                  = "netology-portal"
  platform_id               = "standard-v3"
  zone                      = "ru-central1-d"
  allow_stopping_for_update = true
  labels = {
    purpose    = "netology-ispmanager-final"
    disposable = "true"
  }
  resources {
    cores         = 2
    core_fraction = var.core_fraction
    memory        = 4
  }
  boot_disk {
    auto_delete = true
    initialize_params {
      name     = "netology-portal-boot"
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-hdd"
      # Small educational portal; fits the actual 20 GiB HDD quota in zone D.
      size = 20
    }
  }
  network_interface {
    subnet_id          = data.yandex_vpc_subnet.shared.id
    nat                = true
    nat_ip_address     = yandex_vpc_address.portal.external_ipv4_address[0].address
    security_group_ids = [yandex_vpc_security_group.portal.id]
  }
  metadata = {
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key   = trimspace(var.ssh_public_key)
      bootstrap_script = templatefile("${path.module}/bootstrap-portal.sh", { server_fqdn = var.server_fqdn })
    })
  }
}

output "public_ip" {
  value = yandex_vpc_address.portal.external_ipv4_address[0].address
}

output "internal_ip" {
  value = yandex_compute_instance.portal.network_interface[0].ip_address
}

output "instance_id" {
  value = yandex_compute_instance.portal.id
}
