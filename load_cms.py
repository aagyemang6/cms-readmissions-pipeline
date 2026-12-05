"""Load the raw CMS files into BigQuery, untouched, with every column as STRING.

Cleaning and typing happen later in dbt (the "T" in ELT).
Usage: python load_cms.py <folder containing the CMS files>

The files come in three formats:
- CSV with the header on the first row (Provider Data Catalog downloads)
- tab-separated text with a title line above the header (IPPS final rule files)
- CSV with a title line above the header (the FY 2025 HRRP file)
- a JSON array of records (data.cms.gov API downloads)
Each is read into a header and rows of text, then sent to BigQuery the same way.
"""
import csv
import io
import json
import os
import re
import sys
from pathlib import Path

import google.auth
from google.cloud import bigquery

# Google Cloud project: set GCP_PROJECT to use your own
PROJECT = os.environ.get("GCP_PROJECT", "cms-readmissions")
DATASET = "cms_raw"

# file path (inside the data folder) -> (BigQuery table name, format)
FILES = {
    "Hospital_General_Information_2.csv": ("hospital_general_information", "csv"),
    "FY_2026_Hospital_Readmissions_Reduction_Program_Hospital.csv": ("hrrp_readmissions", "csv"),
    # FY 2026 IPPS final rule: each hospital's HRRP payment adjustment factor
    "hrrp_supplemental/FR FY 2026.txt": ("hrrp_payment_adjustments", "tsv_titled"),
    # FY 2026 IPPS final rule impact file: cases, case mix and wage index per hospital
    "impact_file/FY 2026 IPPS Final Rule Impact File.txt": ("ipps_impact_file", "tsv_titled"),
    # HRRP payment files from earlier IPPS final rules, for the multi-year trend
    "hrrp_supplemental_fy2025/508-Version-FR-FY-2025.csv": ("hrrp_payment_adjustments_fy2025", "csv_titled"),
    "hrrp_supplemental_fy2024/508 version of FY2024_Final_Rule_Supplemental_File Variations FR FY 2024 tab .txt": (
        "hrrp_payment_adjustments_fy2024", "tsv_titled"),
    "hrrp_supplemental_fy2023/FY2023_FR_Supplemental_File FR FY 2023.txt": ("hrrp_payment_adjustments_fy2023", "tsv_titled"),
    # Medicare Inpatient Hospitals - by Provider, calendar year 2024 (data.cms.gov API)
    "inpatient_by_provider/inpatient_by_provider.json": ("medicare_inpatient_by_provider", "json"),
}


def snake_case(header: str) -> str:
    """'Facility ID' -> 'facility_id' (BigQuery column names can't contain spaces)."""
    name = re.sub(r"[^0-9a-zA-Z]+", "_", header.strip()).strip("_").lower()
    return f"_{name}" if name[0].isdigit() else name


def read_file(path: Path, file_format: str) -> tuple[list[str], list[list[str]]]:
    """Return (headers, rows), all as text, for one file."""
    if file_format == "csv":
        with path.open(newline="", encoding="utf-8-sig") as f:
            rows = list(csv.reader(f))
        return rows[0], rows[1:]

    if file_format in ("tsv_titled", "csv_titled"):
        # IPPS files: line 1 is a title, line 2 the header. The text files are Windows-1252.
        if file_format == "tsv_titled":
            with path.open(newline="", encoding="cp1252") as f:
                rows = list(csv.reader(f, delimiter="\t"))
        else:
            with path.open(newline="", encoding="utf-8-sig") as f:
                rows = list(csv.reader(f))
        headers, data = rows[1], rows[2:]
        # drop the empty column made by the separator at the end of every line
        keep = [i for i, h in enumerate(headers) if h.strip()]
        return [headers[i] for i in keep], [[r[i] if i < len(r) else "" for i in keep] for r in data]

    if file_format == "json":
        records = json.loads(path.read_text(encoding="utf-8"))
        headers = list(records[0].keys())
        return headers, [["" if r.get(h) is None else str(r.get(h)) for h in headers] for r in records]

    raise ValueError(f"unknown format: {file_format}")


def main(data_dir: Path) -> None:
    # Uses the same Google sign-in as dbt (gcloud application default credentials).
    credentials, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/bigquery"])
    client = bigquery.Client(project=PROJECT, credentials=credentials)

    for file_name, (table_name, file_format) in FILES.items():
        headers, rows = read_file(data_dir / file_name, file_format)
        schema = [bigquery.SchemaField(snake_case(h), "STRING") for h in headers]

        # send every file to BigQuery as a plain UTF-8 CSV, so all formats load the same way
        buffer = io.StringIO()
        csv.writer(buffer).writerows(rows)
        payload = io.BytesIO(buffer.getvalue().encode("utf-8"))

        job_config = bigquery.LoadJobConfig(
            schema=schema,
            source_format=bigquery.SourceFormat.CSV,
            allow_quoted_newlines=True,
            write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,  # safe to re-run
        )
        table_id = f"{PROJECT}.{DATASET}.{table_name}"
        client.load_table_from_file(payload, table_id, job_config=job_config).result()
        table = client.get_table(table_id)
        print(f"{table_id}: {table.num_rows} rows, {len(table.schema)} columns")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
