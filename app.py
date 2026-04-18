import os
import json
import logging
import sys
import time

from logging.handlers import RotatingFileHandler
from flask import Flask, request, jsonify, Response
from pathlib import Path


CONFIG_PATH = "/app/config/config.json"
DEFAULT_CONFIG = {
    "welcome_message": "Welcome to the custom app",
    "log_level": "INFO",
    "log_file": "/app/logs/app.log",
    "port": 8080
}


POD_NAME = os.getenv("POD_NAME", "unknown-pod")


def load_config():
    config = DEFAULT_CONFIG.copy()
    if os.path.exists(CONFIG_PATH):
        with open(CONFIG_PATH, "r", encoding="utf-8") as f:
            data = json.load(f)
            if isinstance(data, dict):
                config.update(data)
    return config

def ensure_log_file(log_file):
    path = Path(log_file)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.touch(exist_ok=True)

def setup_logger(log_level, log_file):
    logger = logging.getLogger("server")
    logger.handlers.clear()
    logger.setLevel(getattr(logging, log_level, logging.INFO))

    formatter = logging.Formatter("%(asctime)s %(levelname)s [pod=%(pod_name)s] %(message)s")

    class PodNameFilter(logging.Filter):
        def filter(self, record):
            record.pod_name = POD_NAME
            return True

    ensure_log_file(log_file)

    file_handler = RotatingFileHandler(log_file, maxBytes=5*1024*1024, backupCount=3, encoding="utf-8")
    file_handler.setFormatter(formatter)
    file_handler.addFilter(PodNameFilter())
    logger.addHandler(file_handler)

    stream_handler = logging.StreamHandler(sys.stdout)
    stream_handler.setFormatter(formatter)
    stream_handler.addFilter(PodNameFilter())
    logger.addHandler(stream_handler)

    return logger

config = load_config()
logger = setup_logger(config["log_level"], config["log_file"])

app = Flask(__name__)

@app.after_request
def add_pod_header(response):
    response.headers["X-Pod-Name"] = POD_NAME
    return response

@app.route("/", methods=["GET"])
def root():
    config = load_config()
    return config.get("welcome_message", "Welcome to the custom app"), 200

@app.route("/status", methods=["GET"])
def status():
    return jsonify({"status": "ok"}), 200

@app.route("/log", methods=["POST"])
def write_log():
    data = request.get_json(silent=True)
    if not isinstance(data, dict) or "message" not in data:
        return jsonify({"error": "message is required"}), 400

    message = str(data["message"]).strip()
    if not message:
        return jsonify({"error": "message is required"}), 400


    config = load_config()
    delay = float(config.get("log_endpoint_delay_seconds", 0))
    if delay > 0:
        time.sleep(delay)

    logger.info(message)

    return jsonify({"result": "logged"}), 200

@app.route("/logs", methods=["GET"])
def read_logs():
    config = load_config()
    ensure_log_file(config["log_file"])

    try:
        with open(config["log_file"], "r", encoding="utf-8") as f:
            content = f.read()
    except Exception:
        content = ""

    return Response(content, mimetype="text/plain")
