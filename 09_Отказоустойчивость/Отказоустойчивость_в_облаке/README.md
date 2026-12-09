# Домашнее задание к занятию «Отказоустойчивость в облаке» — Юклашов Александр

---

## Задание 1

### Архитектура и состав решения

За основу взято решение из занятия «Подъём инфраструктуры в Яндекс Облаке» (`7-03`). Конфигурация Terraform вынесена в каталог [`src/`](src/):

- [`src/providers.tf`](src/providers.tf) — настройка провайдера `yandex-cloud/yandex` (авторизация через переменную окружения `YC_TOKEN`).
- [`src/variables.tf`](src/variables.tf) — входные переменные (`yc_cloud_id`, `yc_folder_id`, `zones`, `subnet_names`, `vm_count = 2`, `operator_cidr`, `ssh_public_key`).
- [`src/main.tf`](src/main.tf) — описание ресурсов:
  - `yandex_vpc_security_group.web_sg` — разрешает входящий TCP 80 для HTTP и `loadbalancer_healthchecks`, входящий TCP 22 только с IP оператора (`/32`), исходящий трафик для установки пакетов.
  - `yandex_compute_instance.web` — **2 идентичные ВМ** через мета-аргумент `count = var.vm_count` (`sflt-web-1` в зоне `ru-central1-a` и `sflt-web-2` в зоне `ru-central1-d`, Ubuntu 24.04 LTS, 2 vCPU / 20%, 2 ГБ RAM, 10 ГБ HDD, `auto_delete = true`).
  - `yandex_lb_target_group.web_tg` — целевая группа с динамическим блоком `target` по всем созданным ВМ (`yandex_compute_instance.web`).
  - `yandex_lb_network_load_balancer.web_nlb` — внешний сетевой балансировщик нагрузки (`type = "external"`), слушающий внешний TCP-порт 80, направляющий трафик на порт 80 целевых ВМ и выполняющий HTTP healthcheck (`port = 80`, `path = "/"`).
- [`src/cloud-init.yaml.tftpl`](src/cloud-init.yaml.tftpl) — автоматическая установка и запуск веб-сервера `nginx` на порту 80 при первом старте каждой ВМ.
- [`src/outputs.tf`](src/outputs.tf) — вывод внешнего IP балансировщика, ID балансировщика, ID целевой группы и списка ВМ.
- [`src/terraform.tfvars.example`](src/terraform.tfvars.example) — пример файла переменных без секретов.

---

### 1. Terraform Playbook

Ключевые ресурсы из [`src/main.tf`](src/main.tf):

```hcl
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
```

Установка и запуск Nginx автоматизированы через [`src/cloud-init.yaml.tftpl`](src/cloud-init.yaml.tftpl) (`packages: [nginx]`, `systemctl enable --now nginx`).

---

### 2. Статус балансировщика и целевой группы в Yandex Cloud

Созданный сетевой балансировщик `sflt-web-nlb` находится в статусе **`Active`**, принимает трафик в обеих зонах (`ru-central1-a`, `ru-central1-d`) на внешнем IP `89.169.145.86:80`:

![Статус сетевого балансировщика sflt-web-nlb Active](evidence/yc-lb-status.png)

Обе виртуальные машины в привязанной целевой группе `sflt-web-target-group` (`sflt-web-1` `10.128.0.29` и `sflt-web-2` `10.130.0.7`) прошли HTTP healthcheck на порт 80 и находятся в состоянии **`Healthy`**:

![Целевая группа sflt-web-target-group — обе ВМ Healthy](evidence/yc-tg-healthy.png)

Список запущенных виртуальных машин в Yandex Compute Cloud:

![Виртуальные машины sflt-web-1 и sflt-web-2 в статусе Running](evidence/yc-vms.png)

---

### 3. Ответ Nginx при запросе внешнего IP балансировщика

При обращении по HTTP на порт 80 внешнего IP-адреса балансировщика (`http://89.169.145.86/`) возвращается `HTTP/1.1 200 OK` (`Server: nginx/1.24.0 (Ubuntu)`) и дефолтная страница Nginx:

![Дефолтная страница Welcome to nginx по IP балансировщика](evidence/nginx-lb-page.png)

Полный вывод проверок через `yc` CLI и `curl -sI` сохранён в [`evidence/cli-checks.txt`](evidence/cli-checks.txt).

> После завершения проверок и снятия скриншотов учебный стенд полностью удалён через `terraform destroy`.
