output "vm_id" {
  description = "ID виртуальной машины стенда ELK"
  value       = yandex_compute_instance.elk.id
}

output "vm_external_ip" {
  description = "Внешний IPv4 виртуальной машины"
  value       = yandex_compute_instance.elk.network_interface[0].nat_ip_address
}

output "vm_internal_ip" {
  description = "Внутренний IPv4 виртуальной машины"
  value       = yandex_compute_instance.elk.network_interface[0].ip_address
}

output "kibana_url" {
  description = "Адрес Kibana Dev Tools Console"
  value       = "http://${yandex_compute_instance.elk.network_interface[0].nat_ip_address}:5601/app/dev_tools#/console"
}
