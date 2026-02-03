import json
import boto3
import logging
from datetime import datetime
from typing import Dict, Any

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

# Initialize AWS clients
ec2_client = boto3.client('ec2')
sns_client = boto3.client('sns')

def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """
    AWS Lambda function to restart EC2 instance when triggered by Sumo Logic alert.

    Expected event structure from Sumo Logic webhook:
    {
        "instance_id": "i-1234567890abcdef0",
        "alert_name": "High Response Time Alert",
        "alert_details": {...}
    }

    Or from CloudWatch Events/SNS:
    {
        "Records": [{
            "Sns": {
                "Message": "{\"instance_id\": \"i-1234567890abcdef0\", ...}"
            }
        }]
    }
    """

    try:
        # Extract instance ID and alert information
        instance_id = None
        alert_name = "Unknown Alert"
        alert_details = {}

        # Handle different event sources
        if 'instance_id' in event:
            # Direct invocation or custom webhook
            instance_id = event['instance_id']
            alert_name = event.get('alert_name', 'Unknown Alert')
            alert_details = event.get('alert_details', {})
        elif 'Records' in event:
            # SNS trigger
            for record in event['Records']:
                if 'Sns' in record:
                    message = json.loads(record['Sns']['Message'])
                    instance_id = message.get('instance_id')
                    alert_name = message.get('alert_name', 'Unknown Alert')
                    alert_details = message.get('alert_details', {})
                    break

        if not instance_id:
            raise ValueError("Instance ID not found in event")

        logger.info(f"Processing alert: {alert_name} for instance: {instance_id}")

        # Get instance information before restart
        instance_info = get_instance_info(instance_id)

        # Restart the EC2 instance
        restart_result = restart_ec2_instance(instance_id)

        # Log the action
        log_action(instance_id, alert_name, instance_info, restart_result)

        # Send notification to SNS
        sns_topic_arn = get_sns_topic_arn()
        notification_result = send_sns_notification(
            sns_topic_arn,
            instance_id,
            alert_name,
            instance_info,
            restart_result
        )

        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'EC2 instance restart initiated successfully',
                'instance_id': instance_id,
                'alert_name': alert_name,
                'restart_result': restart_result,
                'notification_sent': notification_result
            })
        }

    except Exception as e:
        logger.error(f"Error processing Lambda function: {str(e)}", exc_info=True)

        # Try to send error notification
        try:
            sns_topic_arn = get_sns_topic_arn()
            send_error_notification(sns_topic_arn, str(e), event)
        except:
            logger.error("Failed to send error notification")

        return {
            'statusCode': 500,
            'body': json.dumps({
                'error': str(e),
                'message': 'Failed to process alert and restart instance'
            })
        }


def get_instance_info(instance_id: str) -> Dict[str, Any]:
    """Get current state and information about the EC2 instance."""
    try:
        response = ec2_client.describe_instances(InstanceIds=[instance_id])

        if not response['Reservations']:
            raise ValueError(f"Instance {instance_id} not found")

        instance = response['Reservations'][0]['Instances'][0]

        return {
            'instance_id': instance_id,
            'state': instance['State']['Name'],
            'instance_type': instance.get('InstanceType', 'N/A'),
            'private_ip': instance.get('PrivateIpAddress', 'N/A'),
            'public_ip': instance.get('PublicIpAddress', 'N/A'),
            'tags': {tag['Key']: tag['Value'] for tag in instance.get('Tags', [])}
        }
    except Exception as e:
        logger.error(f"Error getting instance info: {str(e)}")
        raise


def restart_ec2_instance(instance_id: str) -> Dict[str, Any]:
    """
    Restart an EC2 instance by rebooting it.
    Note: This performs a soft reboot. For a hard restart, use stop/start.
    """
    try:
        # Check current state
        instance_info = get_instance_info(instance_id)
        current_state = instance_info['state']

        if current_state == 'stopped':
            # If stopped, start it
            logger.info(f"Instance {instance_id} is stopped. Starting instance...")
            response = ec2_client.start_instances(InstanceIds=[instance_id])
            action = 'start'
        elif current_state == 'running':
            # If running, reboot it
            logger.info(f"Instance {instance_id} is running. Rebooting instance...")
            response = ec2_client.reboot_instances(InstanceIds=[instance_id])
            action = 'reboot'
        else:
            # If in transition state, wait or handle accordingly
            logger.warning(f"Instance {instance_id} is in state: {current_state}. Cannot restart.")
            return {
                'action': 'none',
                'state': current_state,
                'message': f'Instance is in {current_state} state, cannot restart'
            }

        return {
            'action': action,
            'previous_state': current_state,
            'response': response,
            'timestamp': datetime.utcnow().isoformat()
        }

    except Exception as e:
        logger.error(f"Error restarting instance: {str(e)}")
        raise


def log_action(instance_id: str, alert_name: str, instance_info: Dict, restart_result: Dict) -> None:
    """Log the restart action with details."""
    log_entry = {
        'timestamp': datetime.utcnow().isoformat(),
        'action': 'ec2_instance_restart',
        'instance_id': instance_id,
        'alert_name': alert_name,
        'instance_info': instance_info,
        'restart_result': restart_result
    }

    logger.info(f"EC2 Restart Action: {json.dumps(log_entry)}")


def get_sns_topic_arn() -> str:
    """
    Get SNS topic ARN from environment variable or use default.
    In production, this should be passed as an environment variable.
    """
    import os
    topic_arn = os.environ.get('SNS_TOPIC_ARN')

    if not topic_arn:
        # Fallback: try to find topic by name (requires additional permissions)
        topic_name = os.environ.get('SNS_TOPIC_NAME', 'ec2-restart-alerts')
        try:
            response = sns_client.list_topics()
            for topic in response.get('Topics', []):
                if topic_name in topic['TopicArn']:
                    return topic['TopicArn']
        except Exception as e:
            logger.warning(f"Could not find SNS topic by name: {str(e)}")

    if not topic_arn:
        raise ValueError("SNS_TOPIC_ARN environment variable not set")

    return topic_arn


def send_sns_notification(
    topic_arn: str,
    instance_id: str,
    alert_name: str,
    instance_info: Dict,
    restart_result: Dict
) -> Dict[str, Any]:
    """Send notification to SNS topic about the EC2 restart action."""
    try:
        subject = f"EC2 Instance Restart: {instance_id}"

        message_body = {
            'alert_name': alert_name,
            'instance_id': instance_id,
            'instance_info': instance_info,
            'restart_action': restart_result,
            'timestamp': datetime.utcnow().isoformat(),
            'action': 'EC2 instance restart initiated'
        }

        message = json.dumps(message_body, indent=2)

        response = sns_client.publish(
            TopicArn=topic_arn,
            Subject=subject,
            Message=message
        )

        logger.info(f"Notification sent to SNS topic: {topic_arn}, MessageId: {response['MessageId']}")

        return {
            'success': True,
            'message_id': response['MessageId'],
            'topic_arn': topic_arn
        }

    except Exception as e:
        logger.error(f"Error sending SNS notification: {str(e)}")
        raise


def send_error_notification(topic_arn: str, error_message: str, event: Dict) -> None:
    """Send error notification to SNS topic."""
    try:
        subject = "Lambda Function Error: EC2 Restart Failed"

        message_body = {
            'error': error_message,
            'event': event,
            'timestamp': datetime.utcnow().isoformat()
        }

        message = json.dumps(message_body, indent=2)

        sns_client.publish(
            TopicArn=topic_arn,
            Subject=subject,
            Message=message
        )

        logger.info(f"Error notification sent to SNS topic: {topic_arn}")

    except Exception as e:
        logger.error(f"Failed to send error notification: {str(e)}")
