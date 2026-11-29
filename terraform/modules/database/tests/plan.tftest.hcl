# Tests - Database module (mocked AWS, "terraform test" in modules/database)

mock_provider "aws" {}

variables {
  name                       = "devops-pet-project-test"
  vpc_id                     = "vpc-123"
  subnet_ids                 = ["subnet-1", "subnet-2"]
  allowed_security_group_ids = ["sg-123"]
  db_configuration = {
    name     = "devopsdb"
    username = "jondaw"
  }
}

# Test - Defaults: version, managed password, encryption
run "defaults" {
  command = plan

  assert {
    condition     = aws_db_parameter_group.postgresql.family == "postgres17"
    error_message = "Parameter group family must follow engine version."
  }

  assert {
    condition     = aws_db_instance.postgresql.manage_master_user_password == true
    error_message = "Master password must be managed by AWS Secrets Manager."
  }

  assert {
    condition     = aws_db_instance.postgresql.storage_encrypted == true && aws_db_instance.postgresql.publicly_accessible == false
    error_message = "Database must be encrypted & private."
  }
}
