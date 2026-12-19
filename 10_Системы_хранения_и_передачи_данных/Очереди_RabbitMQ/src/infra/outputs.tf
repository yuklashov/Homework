output "nodes" {
  description = "Параметры созданных нод RabbitMQ"
  value = {
    for inst in yandex_compute_instance.rmq :
    inst.name => {
      id          = inst.id
      zone        = inst.zone
      external_ip = inst.network_interface[0].nat_ip_address
      internal_ip = inst.network_interface[0].ip_address
      ui_url      = "http://${inst.network_interface[0].nat_ip_address}:15672/"
    }
  }
}
