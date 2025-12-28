import json
import csv
from datetime import datetime
import re

with open("2015-01-01-15.json", "r", encoding="utf-8") as f:
    first = json.loads(f.readline())

# ---- Headers ----
main_headers  = [k for k in first.keys() if k not in ("actor", "repo", "org", "payload")]
main_headers += ["actor_id", "repo_id"]

actor_headers = list(first["actor"].keys())
repo_headers  = list(first["repo"].keys())
org_headers = ["id", "login", "gravatar_id", "url", "avatar_url", "main_id"]

# ---- Rows ----
main_rows, actor_rows, repo_rows, org_rows = [], [], [], []

with open("2015-01-01-15.json", "r", encoding="utf-8") as f:
    for line in f:
        record = json.loads(line)
        
        def parse_datetime(value):
            if not value:
                return None
            return datetime.strptime(value, "%Y-%m-%dT%H:%M:%SZ").strftime("%Y-%m-%d %H:%M:%S")
        
        # ---- Fact table ----
        main_row = [
                    int(record.get(h)) if h == "public"
                    else parse_datetime(record.get(h)) if h == "created_at"
                    else record.get(h)
                    for h in main_headers[:-2]
        ]

        main_row += [
            record.get("actor", {}).get("id"),
            record.get("repo", {}).get("id")
        ]

        main_rows.append(main_row)

        # ---- Dimension tables ----
        if "actor" in record:
            actor_rows.append([record["actor"].get(h) for h in actor_headers])

        if "repo" in record:
            repo_rows.append([record["repo"].get(h) for h in repo_headers])

        if "org" in record:
            org_rows.append([record.get("id") if h == "main_id" else record["org"].get(h) for h in org_headers])

# ---- CSV Export ----
def write_csv(name, headers, rows):
    with open(name, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, quoting=csv.QUOTE_MINIMAL)
        w.writerow(headers)
        w.writerows(rows)

write_csv("fact_events.csv", main_headers, main_rows)
write_csv("dim_actor.csv", actor_headers, actor_rows)
write_csv("dim_repo.csv", repo_headers, repo_rows)
write_csv("dim_org.csv", org_headers, org_rows)
