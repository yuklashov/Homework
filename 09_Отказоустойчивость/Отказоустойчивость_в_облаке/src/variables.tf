variable "yc_cloud_id" {
  description = "Yandex Cloud ID"
  type        = string
}

variable "yc_folder_id" {
  description = "Yandex Cloud Folder ID"
  type        = string
}

variable "zones" {
  description = "Список зон доступности для размещения ВМ"
  type        = list(string)
  default     = ["ru-central1-a", "ru-central1-d"]
}

variable "subnet_names" {
  description = "Имена существующих подсетей (по одной на зону из var.zones)"
  type        = list(string)
  default     = ["default-ru-central1-a", "default-ru-central1-d"]
}

variable "network_name" {
  description = "Имя существующей VPC-сети"
  type        = string
  default     = "default"
}

variable "vm_count" {
  description = "Количество идентичных ВМ за балансировщиком"
  type        = number
  default     = 2
}

variable "operator_cidr" {
  description = "Внешний IPv4 оператора (/32) для доступа по SSH"
  type        = string
}

variable "ssh_public_key" {
  description = "Публичный SSH-ключ пользователя ubuntu"
  type        = string
}
