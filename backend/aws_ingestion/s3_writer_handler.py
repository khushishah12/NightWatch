import json
import os
from datetime import datetime, timezone
import boto3

s3 = boto3.client("s3")
DATA_BUCKET = os.environ["DATA_BUCKET"]


def lambda_handler(event: dict, context) -> dict:
    """
    Consumes NightWatch ingestion batches from SQS and writes partitioned JSON
    files to S3. Reports failed item IDs so SQS retries and routes poison
    records to the configured Dead-Letter Queue (DLQ).
    """
    batch_item_failures = []

    for record in event.get("Records", []):
        message_id = record["messageId"]
        try:
            body = json.loads(record["body"])
            user_id = body["user_id"]
            now = datetime.now(timezone.utc)
            events = body.get("events", [])

            for item in events:
                event_id = item["event_id"]
                s3_key = (
                    f"telemetry/year={now.year}/month={now.month:02d}/day={now.day:02d}/"
                    f"user={user_id}/event={event_id}.json"
                )
                s3.put_object(
                    Bucket=DATA_BUCKET,
                    Key=s3_key,
                    Body=json.dumps(item),
                    ContentType="application/json",
                )
        except Exception:
            batch_item_failures.append({"itemIdentifier": message_id})

    return {"batchItemFailures": batch_item_failures}
