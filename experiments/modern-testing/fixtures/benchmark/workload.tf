resource "terraform_data" "workload" {
  input = "provider-free"

  provisioner "local-exec" {
    command = "sleep 0.35"
  }
}

output "value" {
  value = terraform_data.workload.output
}
