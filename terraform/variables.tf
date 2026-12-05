variable "proxmox_endpoint" {
  type    = string
  default = "https://192.168.1.5:8006/"
}

variable "proxmox_api_token" {
  description = "Format: terraform-prov@pve!terraform=<token-uuid>"
  type        = string
  sensitive   = true
}

variable "ci_password" {
  description = "Cloud-init password for the k8s and swarm users"
  type        = string
  sensitive   = true
}

variable "ci_ssh_keys" {
  type = list(string)
  default = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOc8N8s1tFp5zz/UWglEpbZNPFEmSohVZ7RnVMAzCmsi swarm@192.168.1.140",
  ]
}

variable "template" {
  description = "Cloud-init template the Linux VMs are cloned from"
  type = object({
    vm_id     = number
    node_name = string
  })
  default = {
    vm_id     = 8000 # ubuntu-noble-cloud
    node_name = "pve4"
  }
}
