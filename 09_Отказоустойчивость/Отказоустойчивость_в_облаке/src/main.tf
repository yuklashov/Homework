data "yandex_vpc_network" "default" {
  name = var.network_name
}

data "yandex_vpc_subnet" "subnets" {
  count = length(var.subnet_names)
  name  = var.subnet_names[count.index]
}

data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2404-lts-oslogin"
}

resource "yandex_vpc_security_group" "web_sg" {
  name        = "sflt-web-sg"
  description = "Security group for SFLT web instances behind NLB"
  network_id  = data.yandex_vpc_network.default.id

  ingress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = [var.operator_cidr]
    description    = "SSH only from operator IP"
  }

  ingress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
    description    = "HTTP traffic to Nginx"
  }

  ingress {
    protocol          = "TCP"
    port              = 80
    predefined_target = "loadbalancer_healthchecks"
    description       = "Yandex Cloud NLB HTTP health checks"
  }

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
    description    = "Allow outbound traffic for apt and updates"
  }
}

resource "yandex_compute_instance" "web" {
  count       = var.vm_count
  name        = "sflt-web-${count.index + 1}"
  hostname    = "sflt-web-${count.index + 1}"
  platform_id = "standard-v3"
  zone        = var.zones[count.index % length(var.zones)]

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }

  boot_disk {
    auto_delete = true
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-hdd"
      size     = 10
    }
  }

  network_interface {
    subnet_id          = data.yandex_vpc_subnet.subnets[count.index % length(var.subnet_names)].id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.web_sg.id]
  }

  metadata = {
    serial-port-enable = "1"
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key = var.ssh_public_key
      vm_name        = "sflt-web-${count.index + 1}"
    })
  }
}

resource "yandex_lb_target_group" "web_tg" {
  name      = "sflt-web-target-group"
  region_id = "ru-central1"

  dynamic "target" {
    for_each = yandex_compute_instance.web
    content {
      subnet_id = target.value.network_interface[0].subnet_id
      address   = target.value.network_interface[0].ip_address
    }
  }
}

resource "yandex_lb_network_load_balancer" "web_nlb" {
  name      = "sflt-web-nlb"
  region_id = "ru-central1"
  type      = "external"

  listener {
    name        = "http-listener"
    port        = 80
    target_port = 80
    protocol    = "tcp"

    external_address_spec {
      ip_version = "ipv4"
    }
  }

  attached_target_group {
    target_group_id = yandex_lb_target_group.web_tg.id

    healthcheck {
      name                = "http-80-check"
      interval            = 5
      timeout             = 2
      unhealthy_threshold = 2
      healthy_threshold   = 2

      http_options {
        port = 80
        path = "/"
      }
    }
  }
}
