resource "cloudstack_instance" "web" {
  name             = "web-test-${var.name_prefix}"
  display_name     = "web-test-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = var.shared_network_id
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  root_disk_size   = 20
  expunge          = true

  user_data = templatefile("${path.module}/templates/cloud-init.tftpl", {
    role                      = "web"
    packages                  = ["apache2", "curl"]
    vm_password               = var.vm_password
    extra_ssh_authorized_keys = var.extra_ssh_authorized_keys
  })
}
