data "yandex_vpc_network" "default" {
  name = var.network_name
}

data "yandex_vpc_subnet" "subnet" {
  name = var.subnet_name
}

data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2404-lts-oslogin"
}

resource "yandex_vpc_security_group" "elk_sg" {
  name        = "sysdb-elk-sg"
  description = "Security group for temporary SYSDB ELK lab VM"
  network_id  = data.yandex_vpc_network.default.id

  ingress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = var.operator_cidrs
    description    = "SSH only from operator IP"
  }

  ingress {
    protocol       = "TCP"
    port           = 5601
    v4_cidr_blocks = var.operator_cidrs
    description    = "Kibana Web UI only from operator IP"
  }

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
    description    = "Allow outbound traffic for apt and Docker Hub"
  }
}

resource "yandex_compute_instance" "elk" {
  name        = "sysdb-elk-1"
  hostname    = "sysdb-elk-1"
  platform_id = "standard-v3"
  zone        = var.zone

  resources {
    cores         = 2
    memory        = 8
    core_fraction = 100
  }

  boot_disk {
    auto_delete = true
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-hdd"
      size     = 20
    }
  }

  network_interface {
    subnet_id          = data.yandex_vpc_subnet.subnet.id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.elk_sg.id]
  }

  metadata = {
    serial-port-enable = "1"
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key = var.ssh_public_key
      vm_name        = "sysdb-elk-1"
    })
  }
}
