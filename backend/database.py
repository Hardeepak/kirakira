import os
import json
import firebase_admin
from firebase_admin import credentials, firestore

# 1. Initialize Firebase Admin SDK (Cloud Env Var OR Secret File OR Local File)
firebase_env_json = os.environ.get("FIREBASE_CREDENTIALS")

if firebase_env_json:
    # Used on Render.com via Environment Variable
    cred_dict = json.loads(firebase_env_json)
    cred = credentials.Certificate(cred_dict)
elif os.path.exists("/etc/secrets/firebase-credentials.json"):
    # Used on Render.com if uploaded as a Secret File
    cred = credentials.Certificate("/etc/secrets/firebase-credentials.json")
else:
    # Used locally on your laptop
    cred = credentials.Certificate("firebase-credentials.json")

firebase_admin.initialize_app(cred)

# 2. Get a reference to the Firestore database
db = firestore.client()

def test_connect():
    print("Attempting to connect to Firestore...")

    #3. Create a reference to a new doc in the 'users' collection
    doc_ref = db.collection("users").document("test_user_123")

    #4. Write data to doc
    doc_ref.set({
        "name": "Deepak Mali",
        "email": "deep@example.com",
        "target_savings": 5000
    })
    print("Data written to Firestore successfully!")

    #5. Run test if this script is executed directly
if __name__ == "__main__":
    test_connect()