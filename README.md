# AWS Event-Driven EC2 Automation Using Lambda & Ansible

An event-driven DevOps project that reacts to an EC2 Auto Scaling launch event, invokes an AWS Lambda function, uses AWS Systems Manager Run Command to start an Ansible job on a dedicated controller EC2 instance, and configures the newly launched EC2 target as an Nginx web server.

## Architecture

`EC2 Auto Scaling launch event -> Amazon EventBridge -> AWS Lambda -> AWS Systems Manager -> Ansible controller EC2 -> Ansible over SSH -> target EC2`

GitHub Actions deploys Lambda code using GitHub OIDC. AWS credentials and private keys are not stored in this repository.

## Repository layout

```text
lambda/                         Lambda event handler
ansible/                        Ansible playbook
controller/                     Controller setup and runner scripts
tests/event.json                 Sample EventBridge event
.github/workflows/deploy-lambda.yml  GitHub Actions deployment
```

## Prerequisites

- AWS account and AWS CLI configured locally
- Region: `us-east-1` (or consistently substitute your chosen region)
- Git, Git Bash, Python 3, and VS Code
- A VPC with a public subnet for initial setup, or private networking with the required endpoints/NAT
- Two security groups: controller and target
- One EC2 key pair used by the controller to SSH to target instances

## AWS design and security

1. **Controller EC2**: Amazon Linux 2023, SSM managed, with an instance profile containing `AmazonSSMManagedInstanceCore` and a narrowly scoped policy allowing `ec2:DescribeInstances`. It runs Ansible and has the target SSH private key at `/opt/ansible/keys/target.pem` with owner `ansible:ansible` and mode `0400`.
2. **Target EC2 instances**: Amazon Linux 2023 instances launched by an Auto Scaling Group. The target security group permits TCP/22 only from the controller security group. The target uses the matching EC2 key pair.
3. **Controller security group**: Permit SSH from your current public IP only if you use SSH/SCP for initial setup. Permit outbound TCP/22 to the target security group. SSM management uses outbound HTTPS/443; use NAT or the required VPC endpoints for private subnets.
4. **Lambda execution role**: CloudWatch Logs permissions plus `ssm:SendCommand` restricted to the controller instance ARN and `AWS-RunShellScript` document. Do not grant broad administrator access.
5. **EventBridge**: Match `aws.autoscaling` / `EC2 Instance Launch Successful` and the exact Auto Scaling Group name.

## Build and deploy overview

1. Create the controller EC2 and its instance profile.
2. Install Ansible on the controller using `controller/bootstrap-controller.sh` and place the target key at `/opt/ansible/keys/target.pem`.
3. Create a launch template and Auto Scaling Group for Amazon Linux 2023 target instances, using the matching key pair and target security group.
4. Create the Lambda function from `lambda/lambda_function.py` with Python 3.12 or a currently supported Python runtime, and set `CONTROLLER_INSTANCE_ID` and `EXPECTED_ASG_NAME` environment variables.
5. Attach the Lambda execution role and configure the EventBridge rule to invoke the function.
6. Create a GitHub OIDC provider and deployment role. Configure repository secret `AWS_GITHUB_ACTIONS_ROLE_ARN` and repository variables `AWS_REGION` and `LAMBDA_FUNCTION_NAME`.
7. Push changes to `main`; GitHub Actions packages and updates the Lambda function.
8. Launch an instance through the Auto Scaling Group and inspect Lambda logs, Systems Manager command status/output, Ansible output, and the target web page.

## Test event

Update `tests/event.json` with your actual Auto Scaling Group name and a real instance ID before using it as a Lambda test event. The sample instance ID is only a placeholder. A real event must contain `detail.EC2InstanceId` and `detail.AutoScalingGroupName`.

## Important operational notes

- `SendCommand` submission is asynchronous. A successful Lambda invocation means the SSM command was accepted, not that Ansible completed successfully. Verify the command invocation status in Systems Manager Run Command.
- The target must be in `running` state, managed/reachable through the configured network, and allow SSH from the controller.
- The controller needs the target private key, but the key must never be committed to GitHub.
- This example configures Nginx on Amazon Linux 2023. Adapt package manager and SSH username for other distributions.
- The sample is a learning/portfolio implementation. Add retries, idempotency/deduplication, alarms, stricter event validation, and a controlled rollout before production use.

## Cleanup

Delete the EventBridge rule/target, Lambda function, Auto Scaling Group, launch template, controller and target EC2 resources, IAM roles/policies created for this project, and any temporary key material when finished. Terminate instances to avoid ongoing charges.
