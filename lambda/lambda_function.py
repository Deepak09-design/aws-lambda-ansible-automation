import json
import logging
import os
import re
import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

ssm = boto3.client("ssm")

CONTROLLER_INSTANCE_ID = os.environ["CONTROLLER_INSTANCE_ID"]
EXPECTED_ASG_NAME = os.environ["EXPECTED_ASG_NAME"]

INSTANCE_ID_PATTERN = re.compile(r"^i-[0-9a-f]{8,17}$")


def lambda_handler(event, context):
    """Send an Auto Scaling launch event's instance ID to the Ansible controller."""
    detail = event.get("detail", {})
    event_asg = detail.get("AutoScalingGroupName")
    target_instance_id = detail.get("EC2InstanceId")

    if event.get("source") != "aws.autoscaling":
        raise ValueError("Unexpected event source")
    if event.get("detail-type") != "EC2 Instance Launch Successful":
        raise ValueError("Unexpected event type")
    if event_asg != EXPECTED_ASG_NAME:
        raise ValueError(f"Unexpected Auto Scaling group: {event_asg}")
    if not isinstance(target_instance_id, str) or not INSTANCE_ID_PATTERN.fullmatch(target_instance_id):
        raise ValueError("Event does not contain a valid EC2 instance ID")

    command = (
        "sudo -u ansible /opt/ansible/run-ansible.sh "
        f"{target_instance_id}"
    )
    response = ssm.send_command(
        InstanceIds=[CONTROLLER_INSTANCE_ID],
        DocumentName="AWS-RunShellScript",
        Comment=f"Run Ansible configuration for {target_instance_id}",
        Parameters={"commands": [command]},
        TimeoutSeconds=600,
    )

    command_id = response["Command"]["CommandId"]
    logger.info(
        "Submitted Ansible job. target_instance_id=%s controller=%s command_id=%s",
        target_instance_id,
        CONTROLLER_INSTANCE_ID,
        command_id,
    )
    return {
        "status": "submitted",
        "target_instance_id": target_instance_id,
        "controller_instance_id": CONTROLLER_INSTANCE_ID,
        "ssm_command_id": command_id,
    }
