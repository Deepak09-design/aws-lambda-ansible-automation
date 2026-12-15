resource "aws_iam_role" "controller" {
  name = "AnsibleControllerEC2Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "ec2.amazonaws.com"
      }

      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.controller.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "describe_instances" {
  name = "AnsibleControllerDescribeInstances"
  role = aws_iam_role.controller.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Action = [
        "ec2:DescribeInstances"
      ]

      Resource = "*"
    }]
  })
}

resource "aws_iam_instance_profile" "controller" {
  name = "AnsibleControllerInstanceProfile"
  role = aws_iam_role.controller.name
}