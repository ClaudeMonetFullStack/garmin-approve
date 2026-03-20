import os

from dotenv import load_dotenv

load_dotenv()

HOST = os.getenv("GARMIN_APPROVE_HOST", "0.0.0.0")
PORT = int(os.getenv("GARMIN_APPROVE_PORT", "8765"))
API_KEY = os.getenv("GARMIN_APPROVE_API_KEY", "")
