#!/usr/bin/env python3
"""
Prosty symulator alertów SIEM/SOAR dla Bloku 3.
Skanuje `sec_logs.auth_events`, `sec_logs.query_audit_logs` oraz `audit.change_log`
i wypisuje alerty bezpieczeństwa w formacie JSON/tekstowym.
"""

import json
import os
import sys
import psycopg


def main() -> int:
    dsn = os.environ.get(
        "DATABASE_URL",
        "postgresql://postgres:PostgresSuperSecret123!@postgres:5432/secacademy",
    ).replace("postgresql+psycopg://", "postgresql://")

    alerts = []
    with psycopg.connect(dsn) as conn:
        with conn.cursor() as cur:
            # 1. Wykrywanie brute-force (>20 nieudanych prób z jednego IP)
            cur.execute(
                """
                SELECT source_ip::text, username, count(*) AS failed_cnt
                FROM sec_logs.auth_events
                WHERE success = FALSE
                GROUP BY source_ip, username
                HAVING count(*) > 20
                """
            )
            for ip, user, cnt in cur.fetchall():
                alerts.append(
                    {
                        "severity": "CRITICAL",
                        "rule": "BRUTE_FORCE_DETECTED",
                        "source_ip": ip,
                        "username": user,
                        "failed_attempts": cnt,
                    }
                )

            # 2. Wykrywanie nocnej eksfiltracji (>5000 wierszy z sensitive_data)
            cur.execute(
                """
                SELECT username, target_table, count(*), max(rows_returned)
                FROM sec_logs.query_audit_logs
                WHERE target_schema = 'sensitive_data' AND rows_returned > 5000
                GROUP BY username, target_table
                """
            )
            for user, tbl, qcnt, max_rows in cur.fetchall():
                alerts.append(
                    {
                        "severity": "HIGH",
                        "rule": "SENSITIVE_DATA_EXFILTRATION",
                        "username": user,
                        "table": f"sensitive_data.{tbl}",
                        "queries": qcnt,
                        "max_rows_returned": max_rows,
                    }
                )

            # 3. Ostatnie zmiany w audit.change_log
            cur.execute("SELECT count(*) FROM audit.change_log")
            audit_cnt = cur.fetchone()[0]
            alerts.append(
                {
                    "severity": "INFO",
                    "rule": "AUDIT_LOG_STATUS",
                    "recorded_changes": audit_cnt,
                }
            )

    print(json.dumps({"alerts_count": len(alerts), "alerts": alerts}, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
