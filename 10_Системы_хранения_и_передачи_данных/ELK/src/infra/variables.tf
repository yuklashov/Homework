variable "yc_cloud_id" {
  description = "Yandex Cloud ID"
  type        = string
}

variable "yc_folder_id" {
  description = "Yandex Cloud Folder ID"
  type        = string
}

variable "zone" {
  description = "Зона доступности Yandex Cloud"
  type        = string
  default     = "ru-central1-d"
}

variable "network_name" {
  description = "Имя существующей VPC-сети"
  type        = string
  default     = "default"
}

variable "subnet_name" {
  description = "Имя существующей подсети"
  type        = string
  default     = "default-ru-central1-d"
}

variable "operator_cidrs" {
  description = "Разрешенные CIDR оператора (/32) для доступа по SSH и Kibana"
  type        = list(string)
}

variable "ssh_public_key" {
  description = "Публичный SSH-ключ пользователя ubuntu"
  type        = string
}
