output "secret_arn" {
  value = aws_db_instance.db_instance.master_user_secret[0].secret_arn
}

output "name" {
  value = aws_db_instance.db_instance.db_name
}

output "address" {
  value = aws_db_instance.db_instance.address
}

output "port" {
  value = aws_db_instance.db_instance.port
}

output "security_group_id" {
  value = aws_security_group.db_sg.id
}
