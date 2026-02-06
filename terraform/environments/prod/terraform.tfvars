project_name      = "my-app"
environment       = "prod"
aws_region        = "us-east-1"
vpc_cidr          = "10.0.0.0/16"
app_port          = 3000

db_instance_class = "db.t3.micro"
db_multi_az       = false

task_cpu          = 256
task_memory       = 512
desired_count     = 2
