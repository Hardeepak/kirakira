import logging
import re
from typing import Literal, Optional
from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import auth as firebase_auth
from pydantic import BaseModel, Field
from auth import verify_token
from database import db

logger = logging.getLogger(__name__)
router = APIRouter()


class UserProfile(BaseModel):
    name: str = Field(..., min_length=1, max_length=100)
    username: Optional[str] = Field(default=None, max_length=100)
    email: Optional[str] = Field(default=None, max_length=254)
    age: Optional[int] = Field(default=24, ge=15, le=99)
    education: Optional[int] = Field(
        default=2, ge=1, le=3, description="1: Graduate, 2: University, 3: High School"
    )
    target_savings: Optional[float] = Field(default=0.0, ge=0, allow_inf_nan=False)
    target_debt_free_year: Optional[int] = Field(default=None, ge=2020, le=2150)
    preferred_model: Optional[Literal["optimal", "snowball"]] = "optimal"
    dark_mode: Optional[bool] = None
    payment_reminders: Optional[bool] = True
    reminder_day: Optional[int] = Field(
        default=5, ge=1, le=28, description="Monthly payment reminder day (1-28)"
    )
    checkin_reminders: Optional[bool] = True
    checkin_day: Optional[int] = Field(
        default=1, ge=1, le=28, description="Monthly app update reminder day (1-28)"
    )


class ChangePasswordReq(BaseModel):
    current_password: str = Field(..., min_length=6, max_length=128)
    new_password: str = Field(..., min_length=6, max_length=128)


class ResolveLoginReq(BaseModel):
    identifier: str = Field(..., min_length=2, max_length=254)


@router.post("/resolve-login")
def resolve_login(req: ResolveLoginReq):
    ident = req.identifier.strip()
    ident_lower = ident.lower()

    if "@" in ident_lower:
        clean_uid = re.sub(r"[^a-z0-9]", "_", ident_lower)
        return {"uid": clean_uid, "found": True}

    users_col = db.collection("users")
    for field in ("username_lower", "name_lower"):
        matches = list(users_col.where(field, "==", ident_lower).limit(1).stream())
        if matches:
            doc = matches[0]
            data = doc.to_dict()
            # Omit email to avoid unauthenticated PII harvesting; app loads email after auth
            return {"uid": doc.id, "name": data.get("name", ident), "found": True}

    clean_uid = re.sub(r"[^a-z0-9]", "_", ident_lower)
    return {"uid": clean_uid, "name": ident, "found": False}


@router.post("/")
def create_or_update_profile(profile: UserProfile, token: dict = Depends(verify_token)):
    try:
        uid = token.get("uid")
        payload = profile.model_dump(exclude_none=True)
        payload["name_lower"] = profile.name.strip().lower()
        uname = (profile.username or profile.name).strip()
        payload["username"] = uname
        payload["username_lower"] = uname.lower()
        db.collection("users").document(uid).set(payload, merge=True)
        return {"message": "Profile saved successfully!", "uid": uid}
    except Exception:
        logger.exception("Error saving user profile")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Error saving profile",
        )


@router.get("/")
def get_profile(token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).get()
    if not doc_ref.exists:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Profile not found",
        )
    return doc_ref.to_dict()


@router.post("/change-password")
def change_password(req: ChangePasswordReq, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    try:
        firebase_auth.update_user(uid, password=req.new_password)
        return {"message": "Password updated successfully!"}
    except firebase_auth.UserNotFoundError:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Firebase Auth account not found for this user",
        )
    except Exception:
        logger.exception("Password update failed")
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Unable to update password right now",
        )
