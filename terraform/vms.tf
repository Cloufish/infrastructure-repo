# Specs copied from the live cluster (pvesh get /nodes/<node>/qemu/<id>/config).
# Disk sizes are rounded up to whole GB.
locals {
  linux_vms = {
    "haproxy-k8s-1" = {
      vm_id     = 105, node = "pve2", cores = 2, cpu_type = "x86-64-v2-AES", memory = 2048
      datastore = "local", disk_size = 36
      ipv4      = "192.168.1.158/24", ipv6_dhcp = true, mac = "BC:24:11:A5:4C:E3", up_delay = 10
    }
    "haproxy-k8s-2" = {
      vm_id     = 110, node = "pve5", cores = 2, cpu_type = "x86-64-v2-AES", memory = 2048
      datastore = "local-lvm", disk_size = 36
      ipv4      = "192.168.1.159/24", ipv6_dhcp = true, mac = null, up_delay = 10
    }
    "k8s-control-plane-1" = {
      vm_id     = 100, node = "pve4", cores = 2, cpu_type = "x86-64-v2-AES", memory = 4096
      datastore = "local-lvm", disk_size = 34
      ipv4      = "192.168.1.161/24", ipv6_dhcp = false, mac = "BC:24:11:B8:00:16", up_delay = 60
    }
    "k8s-control-plane-2" = {
      vm_id     = 101, node = "pve2", cores = 2, cpu_type = "host", memory = 4096
      datastore = "local", disk_size = 164
      ipv4      = "192.168.1.162/24", ipv6_dhcp = true, mac = "BC:24:11:62:35:0C", up_delay = 60
    }
    "k8s-control-plane-3" = {
      vm_id     = 102, node = "pve3", cores = 2, cpu_type = "host", memory = 4096
      datastore = "local", disk_size = 100
      ipv4      = "192.168.1.163/24", ipv6_dhcp = true, mac = "BC:24:11:DB:45:B3", up_delay = 60
    }
    "k8s-worker-node-1" = {
      vm_id     = 103, node = "pve", cores = 4, cpu_type = "host", memory = 6144
      datastore = "local", disk_size = 164
      ipv4      = "192.168.1.164/24", ipv6_dhcp = true, mac = "BC:24:11:D4:72:4C", up_delay = null
    }
    "k8s-worker-node-2" = {
      vm_id     = 104, node = "pve2", cores = 4, cpu_type = "host", memory = 10240
      datastore = "local", disk_size = 164
      ipv4      = "192.168.1.165/24", ipv6_dhcp = true, mac = "BC:24:11:58:74:69", up_delay = null
    }
    "k8s-worker-node-3" = {
      vm_id     = 106, node = "pve3", cores = 4, cpu_type = "host", memory = 6144
      datastore = "local", disk_size = 164
      ipv4      = "192.168.1.166/24", ipv6_dhcp = true, mac = "BC:24:11:AA:4D:4A", up_delay = null
    }
    "k8s-worker-node-4" = {
      vm_id     = 109, node = "pve4", cores = 8, cpu_type = "host", memory = 9216
      datastore = "local-lvm", disk_size = 138
      ipv4      = "192.168.1.167/24", ipv6_dhcp = false, mac = "BC:24:11:20:F6:97", up_delay = null
    }
  }

  windows_vms = {
    "win-server-2025-datacenr"       = { vm_id = 107, node = "pve2", mac = "BC:24:11:B2:1E:CE" }
    "win-server-2025-datacenter-gui" = { vm_id = 108, node = "pve3", mac = "BC:24:11:86:90:82" }
  }
}

resource "proxmox_virtual_environment_vm" "linux" {
  for_each = local.linux_vms

  name      = each.key
  node_name = each.value.node
  vm_id     = each.value.vm_id
  on_boot   = true

  clone {
    vm_id     = var.template.vm_id
    node_name = var.template.node_name
    full      = true
  }

  dynamic "startup" {
    for_each = each.value.up_delay == null ? [] : [each.value.up_delay]
    content {
      up_delay = startup.value
    }
  }

  agent {
    enabled = false
  }

  cpu {
    cores   = each.value.cores
    sockets = 1
    type    = each.value.cpu_type
  }

  memory {
    dedicated = each.value.memory
    floating  = 0 # balloon=0
  }

  scsi_hardware = "virtio-scsi-pci"

  disk {
    interface    = "scsi0"
    datastore_id = each.value.datastore
    size         = each.value.disk_size
    file_format  = "raw"
  }

  network_device {
    bridge      = "vmbr0"
    model       = "virtio"
    mac_address = each.value.mac
  }

  serial_device {
    device = "socket"
  }

  vga {
    type = "serial0"
  }

  initialization {
    datastore_id = "local"
    interface    = "ide2"

    ip_config {
      ipv4 {
        address = each.value.ipv4
        gateway = "192.168.1.1"
      }
      dynamic "ipv6" {
        for_each = each.value.ipv6_dhcp ? [1] : []
        content {
          address = "dhcp"
        }
      }
    }

    user_account {
      username = "k8s"
      password = var.ci_password
      keys     = var.ci_ssh_keys
    }
  }
}

# Docker Swarm node with the GTX 650 passed through.
# Raw PCI IDs need root@pam, so the GPU goes through the "gtx650" PCI resource mapping.
resource "proxmox_virtual_environment_vm" "swarm_lite" {
  name      = "swarm-lite"
  node_name = "pve5"
  vm_id     = 605
  on_boot   = true

  clone {
    vm_id     = var.template.vm_id
    node_name = var.template.node_name
    full      = true
  }

  agent {
    enabled = false
  }

  cpu {
    cores   = 4
    sockets = 1
    type    = "host"
  }

  memory {
    dedicated = 17000
    floating  = 0 # balloon=0, required for PCI passthrough
  }

  scsi_hardware = "virtio-scsi-pci"

  disk {
    interface    = "scsi0"
    datastore_id = "local-lvm"
    size         = 92
    file_format  = "raw"
    discard      = "on"
  }

  hostpci {
    device  = "hostpci0"
    mapping = "gtx650"
  }

  network_device {
    bridge      = "vmbr0"
    model       = "virtio"
    mac_address = "42:2F:17:C5:89:68"
  }

  serial_device {
    device = "socket"
  }

  initialization {
    datastore_id = "local-lvm"
    interface    = "ide2"

    ip_config {
      ipv4 {
        address = "192.168.1.140/24"
        gateway = "192.168.1.1"
      }
    }

    user_account {
      username = "swarm"
      password = var.ci_password
      keys     = var.ci_ssh_keys
    }
  }
}

# Installed by hand from ISO; Terraform only recreates the empty VM shell.
resource "proxmox_virtual_environment_vm" "windows" {
  for_each = local.windows_vms

  name      = each.key
  node_name = each.value.node
  vm_id     = each.value.vm_id
  on_boot   = true

  operating_system {
    type = "win11" # live VMs say l26, which is wrong for Windows
  }

  cpu {
    cores   = 2
    sockets = 1
    type    = "x86-64-v2-AES"
  }

  memory {
    dedicated = 4096
  }

  scsi_hardware = "virtio-scsi-single"

  disk {
    interface    = "scsi0"
    datastore_id = "local"
    size         = 150
    file_format  = "qcow2"
    iothread     = true
  }

  # The provider allows one cdrom; attach local:iso/virtio-win.iso as ide0 by hand for drivers.
  cdrom {
    interface = "ide2"
    file_id   = "local:iso/en-us_windows_server_2025_x64_dvd_b7ec10f3.iso"
  }

  boot_order = ["scsi0", "ide2", "net0"]

  tpm_state {
    datastore_id = "local"
    version      = "v2.0"
  }

  network_device {
    bridge      = "vmbr0"
    model       = "virtio"
    mac_address = each.value.mac
    firewall    = true
  }
}
