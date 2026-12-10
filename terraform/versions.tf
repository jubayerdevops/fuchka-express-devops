terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Remote state in S3 + state locking in DynamoDB.
  # The endpoints point at the AWS emulator on the shop VM (no real AWS account).
  # For real AWS: delete the endpoints block and the skip_* lines.
  backend "s3" {
    bucket         = "fuchka-express-tfstate"
    key            = "eid-rush/terraform.tfstate"
    region         = "ap-south-1"
    dynamodb_table = "fuchka-express-tf-locks"
    encrypt        = true

    endpoints = {
      s3       = "http://192.168.56.10:4566"
      dynamodb = "http://192.168.56.10:4566"
    }
    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}
