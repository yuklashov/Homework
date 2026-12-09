output "nlb_id" {
  description = "ID сетевого балансировщика нагрузки"
  value       = yandex_lb_network_load_balancer.web_nlb.id
}

output "nlb_external_ip" {
  description = "Внешний IPv4-адрес сетевого балансировщика нагрузки"
  value       = [for l in yandex_lb_network_load_balancer.web_nlb.listener : [for s in l.external_address_spec : s.address][0]][0]
}

output "target_group_id" {
  description = "ID целевой группы"
  value       = yandex_lb_target_group.web_tg.id
}

output "vm_instances" {
  description = "Созданные виртуальные машины (имя, зона, внутренний и внешний IP)"
  value = [
    for vm in yandex_compute_instance.web : {
      name        = vm.name
      zone        = vm.zone
      internal_ip = vm.network_interface[0].ip_address
      external_ip = vm.network_interface[0].nat_ip_address
    }
  ]
}
