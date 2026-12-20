# AWS Event-Driven EC2 Automation Using Lambda & Ansible

<p align="center">

  <img src="https://img.shields.io/badge/AWS-Cloud%20Automation-orange?logo=amazonaws&logoColor=white" />
  <img src="https://img.shields.io/badge/Terraform-Infrastructure%20as%20Code-7B42BC?logo=terraform&logoColor=white" />
  <img src="https://img.shields.io/badge/Ansible-Configuration%20Management-EE0000?logo=ansible&logoColor=white" />
  <img src="https://img.shields.io/badge/GitHub%20Actions-CI%2FCD-2088FF?logo=githubactions&logoColor=white" />
  <img src="https://img.shields.io/badge/AWS%20OIDC-Keyless%20Authentication-green" />

</p>

## Project Overview

An event-driven AWS automation solution that automatically configures newly launched EC2 instances using **AWS Lambda, Amazon EventBridge, AWS Systems Manager and Ansible**.

When an EC2 instance is launched through an Auto Scaling Group, Amazon EventBridge detects the launch event and invokes an AWS Lambda function. Lambda sends an AWS Systems Manager Run Command to a dedicated Ansible Controller EC2 instance.

The controller executes an Ansible playbook over SSH to configure the newly launched target EC2 instance as an Nginx web server.

The infrastructure is provisioned using Terraform, and GitHub Actions automates Lambda code deployment through AWS OIDC authentication.

**The goal:** Automate EC2 server configuration without manually connecting to each newly launched instance.

---

## Architecture

```mermaid
flowchart TB

    subgraph INFRA["Infrastructure Provisioning"]
        TF["Terraform"]
        VPC["Amazon VPC<br/>Public Subnets & Security Groups"]
        TF --> VPC
    end

    subgraph EVENT["Event-Driven Automation"]
        ASG["EC2 Auto Scaling Group"]
        EB["Amazon EventBridge"]
        LAMBDA["AWS Lambda<br/>Event Handler"]

        ASG -->|"EC2 Instance Launch Successful"| EB
        EB -->|"Invoke Function"| LAMBDA
    end

    subgraph EXEC["Configuration Management"]
        SSM["AWS Systems Manager<br/>Run Command"]
        CTRL["Ansible Controller EC2<br/>Amazon Linux 2023"]
        ANSIBLE["Ansible Playbook<br/>SSH Configuration"]
        TARGET["Target EC2 Instance<br/>Amazon Linux 2023"]
        NGINX["Nginx Web Server"]

        LAMBDA -->|"ssm:SendCommand"| SSM
        SSM -->|"Execute command"| CTRL
        CTRL -->|"SSH"| ANSIBLE
        ANSIBLE -->|"Configure target"| TARGET
        TARGET --> NGINX
    end

    subgraph CICD["Continuous Integration & Deployment"]
        GH["GitHub Repository"]
        GHA["GitHub Actions"]
        OIDC["AWS IAM Deployment Role<br/>GitHub OIDC"]

        GH --> GHA
        GHA -->|"OIDC Authentication"| OIDC
        OIDC -->|"Deploy Lambda Code"| LAMBDA
    end

    CW["Amazon CloudWatch<br/>Lambda Execution Logs"]

    LAMBDA -.-> CW

    TF -.-> VPC
    VPC -.-> ASG
    VPC -.-> CTRL
    VPC -.-> TARGET

    classDef aws fill:#fff3e0,stroke:#e68a00,color:#222,stroke-width:1.5px;
    classDef automation fill:#e9f2ff,stroke:#2878c8,color:#222,stroke-width:1.5px;
    classDef security fill:#f2eaff,stroke:#8252b5,color:#222,stroke-width:1.5px;

    class ASG,EB,LAMBDA,SSM,CTRL,TARGET,NGINX,CW aws;
    class TF,VPC,ANSIBLE automation;
    class GH,GHA,OIDC security;
```

### End-to-End Workflow

1. **Terraform provisions infrastructure:** Creates the VPC, public subnets, security groups, IAM resources, controller EC2, launch template and Auto Scaling Group.
2. **Auto Scaling launches an instance:** A new target EC2 instance is launched.
3. **EventBridge detects the event:** Matches the EC2 Instance Launch Successful event for the configured Auto Scaling Group.
4. **Lambda processes the event:** Validates the event and identifies the target instance.
5. **Systems Manager executes a command:** Lambda submits an SSM Run Command to the Ansible Controller EC2.
6. **Ansible performs configuration:** The controller connects to the target EC2 over SSH.
7. **Nginx is configured:** Ansible installs and configures the Nginx web server.
8. **Deployment is verified:** The target serves the configured web page over HTTP.

### CI/CD Workflow

GitHub Actions authenticates with AWS through OpenID Connect (OIDC), assumes a dedicated IAM deployment role and updates the Lambda function code.

No long-lived AWS access keys are stored in GitHub repository secrets.

---

## Technology Stack

| Category | Technologies |
|---|---|
| Cloud Platform | Amazon Web Services |
| Infrastructure as Code | Terraform |
| Compute | Amazon EC2, Auto Scaling |
| Event-Driven Services | AWS Lambda, Amazon EventBridge |
| Remote Command Execution | AWS Systems Manager |
| Configuration Management | Ansible |
| Web Server | Nginx |
| Networking | Amazon VPC, Public Subnets, Security Groups |
| Identity & Access | AWS IAM, GitHub OIDC |
| CI/CD | GitHub Actions |
| Monitoring | Amazon CloudWatch |
| Development Tools | Git, Git Bash, Python, VS Code |

---

## AWS Infrastructure

### 1. Networking

- Dedicated VPC with CIDR `10.0.0.0/16`.
- Two public subnets across available Availability Zones.
- Internet Gateway and public route table.
- Separate security groups for the controller and target EC2 instances.
- Target SSH access restricted to the controller security group.
- HTTP access enabled for Nginx verification.

### 2. Ansible Controller EC2

A dedicated Amazon Linux 2023 EC2 instance acts as the central automation controller.

- Managed through AWS Systems Manager.
- Uses an IAM instance profile.
- Attached `AmazonSSMManagedInstanceCore` permissions.
- Uses narrowly scoped `ec2:DescribeInstances` permissions.
- Runs Ansible playbooks.
- Stores the target SSH private key outside the Git repository.
- Connects to target EC2 instances over SSH.

### 3. Target EC2 and Auto Scaling

- Amazon Linux 2023 launch template.
- Auto Scaling Group with minimum, maximum and desired capacity set to one.
- Encrypted GP3 root volumes.
- Configured EC2 key pair.
- Separate target security group.
- Automatically configured through the Lambda and Ansible workflow.

### 4. AWS Lambda and EventBridge

**Lambda function:** `AnsibleAutomationLambda`

The Lambda function processes Auto Scaling launch events and submits an SSM command to the controller.

Configured environment variables:

| Variable | Purpose |
|---|---|
| `CONTROLLER_INSTANCE_ID` | Ansible Controller EC2 instance ID |
| `EXPECTED_ASG_NAME` | Expected Auto Scaling Group name |

**EventBridge rule:** `AnsibleAutoScalingLaunchRule`

Event matching:

- Source: `aws.autoscaling`
- Detail type: `EC2 Instance Launch Successful`
- Auto Scaling Group: `ansible-automation-target-asg`

### 5. IAM and Security

- Dedicated Lambda execution role.
- CloudWatch Logs permissions.
- Restricted SSM `SendCommand` permissions.
- Dedicated EC2 controller instance profile.
- Target SSH access restricted to the controller security group.
- GitHub Actions IAM role for OIDC-based deployment.
- GitHub OIDC trust restricted to the intended repository and branch.
- Private SSH key and Terraform state excluded from Git.

---

## CI/CD with GitHub Actions and AWS OIDC

The repository includes an automated deployment workflow:

`.github/workflows/deploy-lambda.yml`

### Pipeline stages

1. GitHub Actions starts after a push to `main` or a manual workflow trigger.
2. Checks out the repository.
3. Authenticates with AWS using GitHub OIDC.
4. Packages the Lambda Python function.
5. Updates the existing Lambda function.
6. Waits for the Lambda update to complete.
7. Checks the Lambda function configuration.

### GitHub Repository Configuration

**Repository Secret**

| Secret | Purpose |
|---|---|
| `AWS_GITHUB_ACTIONS_ROLE_ARN` | AWS IAM role ARN assumed by GitHub Actions |

**Repository Variables**

| Variable | Value |
|---|---|
| `AWS_REGION` | `us-east-1` |
| `LAMBDA_FUNCTION_NAME` | `AnsibleAutomationLambda` |

The workflow deploys Lambda code. Terraform infrastructure provisioning and the remaining AWS service configuration are handled separately.

---

## Repository Structure

```text
aws-lambda-ansible-automation/
│
├── .github/
│   └── workflows/
│       └── deploy-lambda.yml
│
├── ansible/
│   └── configure-webserver.yml
│
├── aws/
│   ├── controller-describe-instances-policy.json
│   ├── eventbridge-pattern.json
│   ├── github-oidc-trust-policy-template.json
│   ├── lambda-execution-policy-template.json
│   └── lambda-trust-policy.json
│
├── controller/
│   ├── bootstrap-controller.sh
│   └── run-ansible.sh
│
├── lambda/
│   └── lambda_function.py
│
├── terraform/
│   ├── provider.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── vpc.tf
│   ├── security-groups.tf
│   ├── ec2.tf
│   ├── iam.tf
│   └── .terraform.lock.hcl
│
├── tests/
│   └── event.json
│
├── .gitignore
├── LICENSE
└── README.md
```

---

## Deployment Guide

### Step 1: Provision Infrastructure

Run these commands from Git Bash:

```bash
cd /d/aws-lambda-ansible-automation/terraform

terraform init
terraform validate
terraform plan
terraform apply
```

Provide the required Terraform inputs, including the EC2 key pair name and your public IPv4 address in `/32` CIDR notation.

### Step 2: Configure the Ansible Controller

Connect to the controller using:

**AWS Console → EC2 → Controller Instance → Connect → Session Manager**

Clone the repository and bootstrap the controller:

```bash
cd /home/ssm-user

git clone https://github.com/Deepak09-design/aws-lambda-ansible-automation.git

cd aws-lambda-ansible-automation/controller

sudo bash bootstrap-controller.sh
```

Configure the target SSH private key securely on the controller. Do not upload the private key to GitHub.

### Step 3: Configure Lambda and EventBridge

- Create the Lambda function using `lambda/lambda_function.py`.
- Configure the handler as `lambda_function.lambda_handler`.
- Attach the Lambda execution role.
- Set the required environment variables.
- Configure the EventBridge rule to invoke the Lambda function.

### Step 4: Configure GitHub OIDC

- Create the GitHub OIDC identity provider in AWS IAM.
- Create the GitHub Actions deployment IAM role.
- Configure the repository trust policy.
- Add the role ARN as a GitHub repository secret.
- Add the AWS region and Lambda function name as repository variables.

### Step 5: Deploy Through GitHub Actions

Push Lambda code changes to the `main` branch or manually trigger the **Deploy Lambda** workflow.

Verify that:

- AWS OIDC authentication succeeds.
- Lambda packaging succeeds.
- Lambda code deployment succeeds.
- The workflow finishes successfully.

---

## Verification and Testing

### 1. Verify the GitHub Actions Deployment

Open the repository Actions tab and check the Deploy Lambda workflow.

**Expected:** Successful OIDC authentication and Lambda code deployment.

### 2. Verify Lambda Invocation

Open AWS Lambda and Amazon CloudWatch Logs.

Check the Lambda execution logs for the target instance ID and submitted SSM command ID.

### 3. Verify Systems Manager

Open:

**AWS Systems Manager → Run Command → Command history**

Find the corresponding SSM command ID and inspect its execution status and output.

A successful Lambda invocation means the SSM command was submitted; it does not by itself confirm Ansible completed successfully.

### 4. Verify Ansible

Check the controller output for a successful Ansible play recap.

Expected success indicators:

```text
PLAY RECAP
ok=5
changed=3
unreachable=0
failed=0
```

### 5. Verify Nginx

Run this command from the Ansible Controller EC2 using the target's current private IP:

```bash
curl -i http://<TARGET_PRIVATE_IP>
```

Expected HTTP response:

```text
HTTP/1.1 200 OK
Server: nginx
```

Expected web page content:

```text
Deployment successful!

This EC2 instance was configured automatically using AWS Lambda and Ansible.
```

---

## Security Considerations

- IAM roles are used instead of embedding AWS credentials in application code.
- GitHub Actions uses OIDC authentication instead of long-lived AWS access keys.
- Target SSH access is restricted to the Ansible Controller security group.
- SSH private keys are stored on the controller and excluded from Git.
- Terraform state and `.tfvars` files are excluded from Git.
- Lambda SSM permissions are scoped to the controller and required SSM document.
- The controller is managed through AWS Systems Manager.

---

## Future Improvements

- Add retries and failure-handling mechanisms.
- Implement event deduplication and idempotent execution.
- Add CloudWatch alarms and notification integration.
- Introduce deployment health checks and controlled rollouts.
- Explore private-subnet deployment with suitable VPC endpoints.
- Add automated integration tests for the complete workflow.

---

## Cleanup

To avoid unnecessary AWS charges, remove the resources when the project is no longer needed.

If infrastructure is managed by Terraform:

```bash
cd /d/aws-lambda-ansible-automation/terraform

terraform plan -destroy
terraform destroy
```

Review the destroy plan before confirming.

Also remove manually created resources not managed by Terraform, including the Lambda function, EventBridge rule and target, associated IAM resources, and any temporary key material.

---

## Project Repository

**GitHub Repository:**

https://github.com/Deepak09-design/aws-lambda-ansible-automation

**Project Focus:**

AWS Cloud Automation | Infrastructure as Code | Event-Driven Architecture | Configuration Management | Secure CI/CD

<p align="center">

  **Build. Automate. Deploy.**

</p>