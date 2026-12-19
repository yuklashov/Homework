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

resource "yandex_vpc_security_group" "rmq_sg" {
  name        = "sysdb-rmq-sg"
  description = "Security group for temporary SYSDB RabbitMQ HA cluster"
  network_id  = data.yandex_vpc_network.default.id

  ingress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = var.operator_cidrs
    description    = "SSH only from operator IP"
  }

  ingress {
    protocol       = "TCP"
    port           = 5672
    v4_cidr_blocks = var.operator_cidrs
    description    = "AMQP from operator IP"
  }

  ingress {
    protocol       = "TCP"
    port           = 15672
    v4_cidr_blocks = var.operator_cidrs
    description    = "RabbitMQ Management UI from operator IP"
  }

  ingress {
    protocol          = "ANY"
    predefined_target = "self_security_group"
    description       = "Intra-cluster traffic (epmd 4369, Erlang dist 25672, AMQP, ICMP)"
  }

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
    description    = "Outbound traffic for apt packages"
  }
}

resource "yandex_compute_instance" "rmq" {
  count       = 2
  name        = "rmq0${count.index + 1}"
  hostname    = "rmq0${count.index + 1}"
  platform_id = "standard-v3"
  zone        = var.zones[count.index]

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
    subnet_id          = data.yandex_vpc_subnet.subnets[count.index].id
    nat                = true
    security_group_ids = [yandex_vpc_security_group.rmq_sg.id]
  }

  metadata = {
    serial-port-enable = "1"
    user-data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      ssh_public_key = var.ssh_public_key
      vm_name        = "rmq0${count.index + 1}"
    })
  }
}
