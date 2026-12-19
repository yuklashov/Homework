variable "yc_cloud_id" {
  description = "Yandex Cloud ID"
  type        = string
}

variable "yc_folder_id" {
  description = "Yandex Cloud Folder ID"
  type        = string
}

variable "zones" {
  description = "Зоны доступности для нод RabbitMQ (по одной на ноду)"
  type        = list(string)
  default     = ["ru-central1-a", "ru-central1-d"]
}

variable "subnet_names" {
  description = "Имена существующих подсетей в VPC default"
  type        = list(string)
  default     = ["default-ru-central1-a", "default-ru-central1-d"]
}

variable "network_name" {
  description = "Имя существующей VPC-сети"
  type        = string
  default     = "default"
}

variable "operator_cidrs" {
  description = "Разрешенные CIDR оператора (/32) для SSH, AMQP и Management UI"
  type        = list(string)
}

variable "ssh_public_key" {
  description = "Публичный SSH-ключ пользователя ubuntu"
  type        = string
}
