import os
import json
import firebase_admin
from firebase_admin import credentials, firestore

# 1. Initialize Firebase Admin SDK (Cloud Env Var OR Secret File OR Local File)
firebase_env_json = os.environ.get("FIREBASE_CREDENTIALS")

if firebase_env_json:
    cred_dict = json.loads(firebase_env_json)
    cred = credentials.Certificate(cred_dict)
elif os.path.exists("/etc/secrets/firebase-credentials.json"):
    cred = credentials.Certificate("/etc/secrets/firebase-credentials.json")
else:
    cred = credentials.Certificate("firebase-credentials.json")

firebase_admin.initialize_app(cred)

# 2. Get a reference to the Firestore database
db = firestore.client()
