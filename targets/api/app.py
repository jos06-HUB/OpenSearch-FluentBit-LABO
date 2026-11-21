"""API cible de la boutique G5 : produit des logs JSON réalistes pour OpenSearch."""
import json
import os
import sys
import time
from datetime import datetime, timezone
from urllib.parse import unquote_plus

import psycopg
from flask import Flask, g, jsonify, request
from werkzeug.exceptions import HTTPException

app = Flask(__name__)

DB_DSN = (
    f"host={os.environ.get('DB_HOST', 'db')} "
    f"dbname={os.environ['POSTGRES_DB']} "
    f"user={os.environ['POSTGRES_USER']} "
    f"password={os.environ['POSTGRES_PASSWORD']}"
)


# ---------------------------------------------------------------- logs JSON
def log(level, message, **fields):
    """Écrit une ligne JSON sur la sortie standard (récupérée par Docker puis Fluent Bit)."""
    entry = {
        "time": datetime.now(timezone.utc).isoformat(),
        "level": level,
        "service": "api",
        "message": message,
        **fields,
    }
    print(json.dumps(entry, ensure_ascii=False), file=sys.stdout, flush=True)


def client_ip():
    # Derrière Nginx, la vraie IP du client est dans X-Forwarded-For (première adresse)
    xff = request.headers.get("X-Forwarded-For", "")
    return xff.split(",")[0].strip() if xff else request.remote_addr


@app.before_request
def start_timer():
    g.start = time.perf_counter()
    g.sql_ms = 0.0
    g.user = None


@app.after_request
def access_log(response):
    if request.path != "/health":
        log(
            "WARN" if response.status_code >= 400 else "INFO",
            "requete",
            method=request.method,
            route=request.path,
            # query DÉCODÉE : l'injection apparaît en clair (' UNION SELECT…) et non en %27%20UNION…
            query=unquote_plus(request.query_string.decode(errors="replace")),
            status=response.status_code,
            duration_ms=round((time.perf_counter() - g.start) * 1000, 2),
            sql_ms=round(g.sql_ms, 2),
            user=g.user,
            client_ip=client_ip(),
            user_agent=request.headers.get("User-Agent", ""),
        )
    return response


# ---------------------------------------------------------------- base de données
def query(sql, params=()):
    """Exécute une requête PARAMÉTRÉE (protégée contre l'injection SQL) et mesure sa durée."""
    t0 = time.perf_counter()
    with psycopg.connect(DB_DSN) as conn, conn.cursor() as cur:
        cur.execute(sql, params)
        rows = cur.fetchall() if cur.description else []
    g.sql_ms += (time.perf_counter() - t0) * 1000
    return rows


def ensure_demo_user():
    """Crée/actualise le compte de démo avec le mot de passe du .env (jamais écrit dans Git)."""
    password = os.environ.get("APP_DEMO_PASSWORD")
    if not password:
        log("WARN", "APP_DEMO_PASSWORD absent : compte de démo non créé")
        return
    for attempt in range(30):
        try:
            with psycopg.connect(DB_DSN) as conn:
                conn.execute(
                    "INSERT INTO users (username, password_hash) "
                    "VALUES ('alice', crypt(%s, gen_salt('bf'))) "
                    "ON CONFLICT (username) DO UPDATE SET password_hash = EXCLUDED.password_hash",
                    (password,),
                )
            log("INFO", "compte de démo prêt", user="alice")
            return
        except psycopg.OperationalError:
            time.sleep(2)  # la base n'est pas encore prête
    log("ERROR", "base de données injoignable au démarrage")


# ---------------------------------------------------------------- routes
@app.get("/health")
def health():
    try:
        query("SELECT 1")
        return jsonify(status="ok")
    except psycopg.Error:
        return jsonify(status="db_down"), 503


@app.get("/products")
def products():
    search = request.args.get("search", "")
    rows = query(
        "SELECT id, name, category, price, stock FROM products "
        "WHERE name ILIKE %s OR category ILIKE %s ORDER BY id",
        (f"%{search}%", f"%{search}%"),
    )
    return jsonify(
        [{"id": r[0], "name": r[1], "category": r[2], "price": float(r[3]), "stock": r[4]} for r in rows]
    )


@app.post("/login")
def login():
    data = request.get_json(silent=True) or request.form
    username = data.get("username", "")
    password = data.get("password", "")
    rows = query(
        "SELECT id FROM users WHERE username = %s AND password_hash = crypt(%s, password_hash)",
        (username, password),
    )
    g.user = username or None
    if rows:
        log("INFO", "connexion reussie", event="login_success", user=username, client_ip=client_ip())
        return jsonify(status="ok", user=username)
    log("WARN", "echec de connexion", event="login_failed", user=username, client_ip=client_ip())
    return jsonify(status="unauthorized"), 401


@app.errorhandler(Exception)
def handle_error(exc):
    # 404 (route inconnue), 405 (mauvaise méthode)… : on garde le VRAI code HTTP.
    # Sinon un simple scan de routes produirait des 500 et fausserait le SLO et les alertes.
    if isinstance(exc, HTTPException):
        return jsonify(status=exc.name), exc.code
    log("ERROR", "erreur interne", error=type(exc).__name__, detail=str(exc)[:200], route=request.path)
    return jsonify(status="error"), 500


ensure_demo_user()
