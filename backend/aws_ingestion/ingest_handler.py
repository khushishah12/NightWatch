import json
import os
import time
import boto3
from botocore.exceptions import ClientError

dynamodb = boto3.client("dynamodb")
sqs = boto3.client("sqs")

IDEMPOTENCY_TABLE = os.environ["IDEMPOTENCY_TABLE"]
INGESTION_QUEUE_URL = os.environ["INGESTION_QUEUE_URL"]
TTL_SECONDS = 30 * 24 * 60 * 60


def _response(status_code: int, body: dict) -> dict:
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def lambda_handler(event: dict, context) -> dict:
    """
    Validates NightWatch MonitoringPayloadModel batches, enforces unique event_id
    idempotency, and returns HTTP 200 ONLY after durable SQS acceptance.
    """
    try:
        payload = json.loads(event.get("body") or "{}")
    except json.JSONDecodeError:
        return _response(400, {"accepted": False, "durably_stored": False, "error": "Invalid JSON"})

    user_id = payload.get("user_id")
    message_id = payload.get("message_id")
    safety_events = payload.get("safety_events", [])

    if not user_id or not message_id:
        return _response(
            400,
            {"accepted": False, "durably_stored": False, "error": "Missing user_id or message_id"},
        )

    # Deduplicate using unique event_id before enqueueing to SQS
    unique_events = []
    duplicate_ids = []
    ttl_epoch = int(time.time()) + TTL_SECONDS

    records = safety_events if safety_events else [{"event_id": message_id, **payload}]
    for record in records:
        event_id = record.get("event_id")
        if not event_id:
            return _response(
                400,
                {"accepted": False, "durably_stored": False, "error": "Every event must have a unique event_id"},
            )
        try:
            dynamodb.put_item(
                TableName=IDEMPOTENCY_TABLE,
                Item={
                    "event_id": {"S": event_id},
                    "user_id": {"S": user_id},
                    "ttl_epoch": {"N": str(ttl_epoch)},
                },
                ConditionExpression="attribute_not_exists(event_id)",
            )
            unique_events.append(record)
        except ClientError as exc:
            if exc.response["Error"]["Code"] == "ConditionalCheckFailedException":
                duplicate_ids.append(event_id)
            else:
                return _response(
                    503,
                    {"accepted": False, "durably_stored": False, "error": "Idempotency store unavailable"},
                )

    if not unique_events:
        return _response(
            200,
            {
                "accepted": True,
                "durably_stored": True,
                "duplicate_ignored": True,
                "duplicate_event_ids": duplicate_ids,
            },
        )

    try:
        # Return HTTP 200 ONLY after SQS durably accepts the message
        sqs_result = sqs.send_message(
            QueueUrl=INGESTION_QUEUE_URL,
            MessageBody=json.dumps({
                "message_id": message_id,
                "user_id": user_id,
                "schema_version": payload.get("schema_version", "1.0"),
                "generated_at": payload.get("generated_at"),
                "events": unique_events,
                "payload": payload,
            }),
            MessageAttributes={
                "user_id": {"DataType": "String", "StringValue": user_id},
            },
        )
    except ClientError as exc:
        return _response(
            503,
            {"accepted": False, "durably_stored": False, "error": f"Durable SQS write failed: {exc}"},
        )

    return _response(
        200,
        {
            "accepted": True,
            "durably_stored": True,
            "duplicate_ignored": False,
            "accepted_event_ids": [r["event_id"] for r in unique_events],
            "duplicate_event_ids": duplicate_ids,
            "sqs_message_id": sqs_result["MessageId"],
        },
    )
