"""
CMEK hello-world DAG for Composer 3.

Exercises data that Composer encrypts with the *environment* CMEK
(not the separate custom-bucket CMEK):

- Task / DAG-run metadata and XCom in the Airflow DB
- Task logs in Cloud Logging
- An Airflow Variable written at runtime (secrets path)

Bucket object storage for this .py file itself uses the bucket CMEK.
"""

from __future__ import annotations

import json
from datetime import datetime, timedelta

from airflow import DAG
from airflow.decorators import task
from airflow.models import Variable
from airflow.operators.empty import EmptyOperator

DAG_ID = "cmek_hello_world"
VARIABLE_KEY = "cmek_hello_world_last_run"

default_args = {
    "owner": "composer-cmek",
    "depends_on_past": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=1),
}

with DAG(
    dag_id=DAG_ID,
    default_args=default_args,
    description="Hello world that writes XCom + Variable (env CMEK)",
    schedule=None,
    start_date=datetime(2024, 1, 1),
    catchup=False,
    tags=["cmek", "hello-world"],
) as dag:
    start = EmptyOperator(task_id="start")
    end = EmptyOperator(task_id="end")

    @task(task_id="build_payload")
    def build_payload() -> dict:
        """Create a payload stored as XCom in the Airflow DB (env CMEK)."""
        payload = {
            "message": "hello from composer-cmek",
            "generated_at": datetime.utcnow().isoformat() + "Z",
            "note": (
                "This XCom row lives in the Airflow metastore, which Composer "
                "encrypts with the environment CMEK key."
            ),
            "numbers": [1, 2, 3, 5, 8, 13],
        }
        print(json.dumps(payload, indent=2))
        return payload

    @task(task_id="persist_and_summarize")
    def persist_and_summarize(payload: dict) -> str:
        """
        Read XCom input, write an Airflow Variable, log a summary.

        Variable value + this task's logs are protected by env CMEK.
        """
        total = sum(payload["numbers"])
        summary = {
            "message": payload["message"],
            "generated_at": payload["generated_at"],
            "sum_of_numbers": total,
            "persisted_at": datetime.utcnow().isoformat() + "Z",
        }

        Variable.set(VARIABLE_KEY, json.dumps(summary))
        print(f"Wrote Airflow Variable {VARIABLE_KEY!r}:")
        print(json.dumps(summary, indent=2))
        print(
            "Env CMEK covers: Airflow DB (XCom + Variable), task logs. "
            "Custom-bucket CMEK covers DAG files in GCS only."
        )
        return f"ok sum={total}"

    payload = build_payload()
    result = persist_and_summarize(payload)

    start >> payload >> result >> end
