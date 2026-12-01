"""Cloud5 demo application.

Every page shows WHERE it was served from (pod, node, EC2 instance, availability zone) and writes a visit
in PostgreSQL (RDS), so refreshing the page demonstrates load balancing across pods/AZs and the full
ALB -> Traefik -> pod -> RDS chain.

Endpoints:
  /           HTML page
  /api/info   same data as JSON (used by the test scripts)
  /healthz    liveness/readiness + ALB health check (does not depend on the database)
  /metrics    Prometheus metrics
"""

from __future__ import annotations

import json
import logging
import os
import socket
import sys
import time
import urllib.request
from contextlib import asynccontextmanager
from functools import lru_cache
from html import escape

from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse, JSONResponse, PlainTextResponse
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Gauge, Histogram, generate_latest

APP_VERSION = os.getenv("APP_VERSION", "dev")
APP_COLOR = os.getenv("APP_COLOR", "#4f46e5")
POD_NAME = os.getenv("POD_NAME", socket.gethostname())
NODE_NAME = os.getenv("NODE_NAME", "local")


# --------------------------------------------------------------------------- logging (JSON lines)
class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        payload = {
            "ts": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
            "level": record.levelname.lower(),
            "msg": record.getMessage(),
            "pod": POD_NAME,
            "node": NODE_NAME,
        }
        payload.update(getattr(record, "extra_fields", {}))
        return json.dumps(payload)


handler = logging.StreamHandler(sys.stdout)
handler.setFormatter(JsonFormatter())
log = logging.getLogger("cloud5")
log.handlers = [handler]
log.setLevel(logging.INFO)
log.propagate = False


# --------------------------------------------------------------------------- EC2 metadata (IMDSv2)
@lru_cache(maxsize=1)
def instance_metadata() -> dict[str, str]:
    """Instance ID and AZ of the node running this pod. 'unknown' outside AWS."""
    base = "http://169.254.169.254/latest"
    try:
        token_req = urllib.request.Request(
            f"{base}/api/token", method="PUT", headers={"X-aws-ec2-metadata-token-ttl-seconds": "60"}
        )
        token = urllib.request.urlopen(token_req, timeout=1).read().decode()

        def get(path: str) -> str:
            req = urllib.request.Request(f"{base}/meta-data/{path}", headers={"X-aws-ec2-metadata-token": token})
            return urllib.request.urlopen(req, timeout=1).read().decode()

        return {"instance_id": get("instance-id"), "az": get("placement/availability-zone")}
    except Exception:  # noqa: BLE001 - not running on EC2 (local, CI)
        return {"instance_id": "unknown", "az": os.getenv("AZ", "unknown")}


# --------------------------------------------------------------------------- metrics
REQUESTS = Counter("app_requests_total", "HTTP requests", ["path", "status", "az"])
LATENCY = Histogram("app_request_duration_seconds", "Request duration", ["path"])
DB_UP = Gauge("app_database_up", "1 if the last database call succeeded")


# --------------------------------------------------------------------------- database
def db_configured() -> bool:
    return bool(os.getenv("DB_HOST"))


def db_connect():
    import psycopg  # imported lazily: the app (and its tests) run without a database

    return psycopg.connect(
        host=os.environ["DB_HOST"],
        port=int(os.getenv("DB_PORT", "5432")),
        dbname=os.getenv("DB_NAME", "appdb"),
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
        sslmode=os.getenv("DB_SSLMODE", "require"),
        connect_timeout=3,
    )


def init_db() -> None:
    if not db_configured():
        return
    for attempt in range(10):
        try:
            with db_connect() as conn:
                conn.execute(
                    "CREATE TABLE IF NOT EXISTS visits ("
                    " id BIGSERIAL PRIMARY KEY, pod TEXT NOT NULL, az TEXT NOT NULL,"
                    " ts TIMESTAMPTZ NOT NULL DEFAULT now())"
                )
            DB_UP.set(1)
            log.info("database ready")
            return
        except Exception as exc:  # noqa: BLE001
            DB_UP.set(0)
            log.warning(f"database not ready (attempt {attempt + 1}): {exc}")
            time.sleep(3)


def record_visit(az: str) -> dict:
    """Insert a visit and return totals. Never raises: the page must render even if the DB is down."""
    if not db_configured():
        return {"status": "not configured", "total": None, "by_az": {}}
    try:
        with db_connect() as conn:
            conn.execute("INSERT INTO visits (pod, az) VALUES (%s, %s)", (POD_NAME, az))
            total = conn.execute("SELECT count(*) FROM visits").fetchone()[0]
            rows = conn.execute("SELECT az, count(*) FROM visits GROUP BY az ORDER BY az").fetchall()
        DB_UP.set(1)
        return {"status": "connected", "total": total, "by_az": {r[0]: r[1] for r in rows}}
    except Exception as exc:  # noqa: BLE001
        DB_UP.set(0)
        log.error(f"database error: {exc}")
        return {"status": "error", "total": None, "by_az": {}}


# --------------------------------------------------------------------------- app
@asynccontextmanager
async def lifespan(_: FastAPI):
    init_db()
    log.info(f"started version={APP_VERSION}")
    yield


app = FastAPI(title="cloud5-app", version=APP_VERSION, lifespan=lifespan)


@app.middleware("http")
async def observe(request: Request, call_next):
    start = time.perf_counter()
    response = await call_next(request)
    duration = time.perf_counter() - start
    path = request.url.path
    if path not in ("/healthz", "/metrics"):
        REQUESTS.labels(path=path, status=str(response.status_code), az=instance_metadata()["az"]).inc()
        LATENCY.labels(path=path).observe(duration)
        record = logging.LogRecord("cloud5", logging.INFO, "", 0, "request", None, None)
        record.extra_fields = {
            "path": path,
            "status": response.status_code,
            "duration_ms": round(duration * 1000, 1),
            "az": instance_metadata()["az"],
            "client": request.headers.get("x-forwarded-for", request.client.host if request.client else ""),
        }
        log.handle(record)
    return response


def info_payload() -> dict:
    meta = instance_metadata()
    return {
        "version": APP_VERSION,
        "pod": POD_NAME,
        "node": NODE_NAME,
        "instance_id": meta["instance_id"],
        "az": meta["az"],
        "database": record_visit(meta["az"]),
    }


@app.get("/healthz", response_class=PlainTextResponse)
def healthz() -> str:
    return "ok"


@app.get("/metrics")
def metrics() -> PlainTextResponse:
    return PlainTextResponse(generate_latest().decode(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api/info")
def api_info() -> JSONResponse:
    return JSONResponse(info_payload())


@app.get("/", response_class=HTMLResponse)
def index() -> str:
    data = info_payload()
    db = data["database"]
    db_color = {"connected": "#16a34a", "error": "#dc2626"}.get(db["status"], "#6b7280")
    by_az = "".join(
        f"<tr><td>{escape(az)}</td><td>{count}</td></tr>" for az, count in sorted(db["by_az"].items())
    ) or "<tr><td colspan=2>—</td></tr>"
    color = escape(APP_COLOR)
    return f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Cloud5 — Terraform platform</title>
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>
 body{{margin:0;font-family:system-ui,-apple-system,Segoe UI,sans-serif;background:#0f172a;color:#e2e8f0;
      display:flex;min-height:100vh;align-items:center;justify-content:center}}
 .card{{background:#1e293b;border-radius:16px;padding:32px 40px;width:min(560px,90vw);
       box-shadow:0 20px 50px rgba(0,0,0,.4);border-top:6px solid {color}}}
 h1{{margin:0 0 4px;font-size:26px}} .sub{{color:#94a3b8;margin-bottom:24px}}
 table{{width:100%;border-collapse:collapse}} td{{padding:8px 0;border-bottom:1px solid #334155}}
 td:first-child{{color:#94a3b8;width:45%}} .v{{font-family:ui-monospace,monospace}}
 .pill{{display:inline-block;padding:2px 10px;border-radius:999px;background:{db_color};color:#fff;font-size:13px}}
 h2{{font-size:15px;color:#94a3b8;margin:24px 0 4px}}
 .foot{{margin-top:20px;font-size:12px;color:#64748b}}
</style></head>
<body><div class="card">
 <h1>Terraform Cloud Platform</h1>
 <div class="sub">AWS · k3s · ArgoCD — refresh to see the load balancing</div>
 <table>
  <tr><td>Pod</td><td class="v">{escape(data['pod'])}</td></tr>
  <tr><td>Node</td><td class="v">{escape(data['node'])}</td></tr>
  <tr><td>EC2 instance</td><td class="v">{escape(data['instance_id'])}</td></tr>
  <tr><td>Availability zone</td><td class="v"><b>{escape(data['az'])}</b></td></tr>
  <tr><td>Version</td><td class="v">{escape(data['version'])}</td></tr>
  <tr><td>Database (RDS)</td><td><span class="pill">{escape(db['status'])}</span></td></tr>
  <tr><td>Total visits</td><td class="v">{db['total'] if db['total'] is not None else '—'}</td></tr>
 </table>
 <h2>Visits served per availability zone</h2>
 <table>{by_az}</table>
 <div class="foot">Internet → ALB → Traefik (NodePort) → pod → PostgreSQL (private subnet)</div>
</div></body></html>"""
