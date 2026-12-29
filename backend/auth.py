import logging
import os
import re
from fastapi import Header, HTTPException, status
from firebase_admin import auth

logger = logging.getLogger(__name__)

# Matches safe Firestore document IDs (prevents empty UIDs, traversal, or control chars)
_UID_PATTERN = re.compile(r"^[a-zA-Z0-9_-]{2,128}$")

# shortcut: dev_uid auth remains enabled by default until Flutter uses Firebase Auth SDK;
# set ALLOW_DEV_AUTH=false in Render env vars once client-side Firebase Auth is wired up.
_ALLOW_DEV_AUTH = os.environ.get("ALLOW_DEV_AUTH", "true").lower() == "true"


def verify_token(authorization: str = Header(None)):
    """Validates Bearer tokens (Firebase ID token, or gated dev_uid in prototype mode)."""
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization header missing or invalid format",
        )

    token = authorization.removeprefix("Bearer ").strip()
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization token missing",
        )

    if token.startswith("dev_uid:"):
        if not _ALLOW_DEV_AUTH:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Dev authentication is disabled",
            )
        uid = token.removeprefix("dev_uid:").strip()
        if not _UID_PATTERN.fullmatch(uid):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid user identifier format",
            )
        return {"uid": uid}

    try:
        return auth.verify_id_token(token)
    except Exception:
        logger.warning("Firebase ID token verification failed", exc_info=True)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
        )
