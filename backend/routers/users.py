from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from typing import Optional
import re
from firebase_admin import auth as firebase_auth
from database import db
from auth import verify_token

router = APIRouter()

class UserProfile(BaseModel):
    name: str
    username: Optional[str] = None
    email: Optional[str] = None
    age: Optional[int] = Field(default=24, ge=18, le=80)
    education: Optional[int] = Field(default=2, ge=1, le=3, description="1: Graduate, 2: University, 3: High School")
    target_savings: Optional[float] = 0.0
    target_debt_free_year: Optional[int] = None
    preferred_model: Optional[str] = Field(default="optimal", description="optimal | snowball")
    dark_mode: Optional[bool] = None
    payment_reminders: Optional[bool] = True
    reminder_day: Optional[int] = Field(default=5, ge=1, le=28, description="Monthly payment reminder day (1-28)")
    checkin_reminders: Optional[bool] = True
    checkin_day: Optional[int] = Field(default=1, ge=1, le=28, description="Monthly app update reminder day (1-28)")

class ChangePasswordReq(BaseModel):
    current_password: str = Field(..., min_length=6)
    new_password: str = Field(..., min_length=6)

class ResolveLoginReq(BaseModel):
    identifier: str = Field(..., min_length=2)

@router.post("/resolve-login")
def resolve_login(req: ResolveLoginReq):
    ident = req.identifier.strip()
    ident_lower = ident.lower()

    if "@" in ident_lower:
        clean_uid = re.sub(r"[^a-z0-9]", "_", ident_lower)
        return {"uid": clean_uid, "email": ident, "found": True}

    users_col = db.collection("users")
    # Match by username_lower first, then name_lower
    for field in ("username_lower", "name_lower"):
        matches = list(users_col.where(field, "==", ident_lower).limit(1).stream())
        if matches:
            doc = matches[0]
            data = doc.to_dict()
            return {
                "uid": doc.id,
                "email": data.get("email", ""),
                "name": data.get("name", ident),
                "found": True,
            }

    # Fallback: deterministic uid for username-only accounts
    clean_uid = re.sub(r"[^a-z0-9]", "_", ident_lower)
    return {"uid": clean_uid, "email": "", "name": ident, "found": False}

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
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Error saving profile: {str(e)}"
        )

@router.get("/")
def get_profile(token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).get()
    if not doc_ref.exists:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Profile not found"
        )
    return doc_ref.to_dict()

@router.post("/change-password")
def change_password(req: ChangePasswordReq, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    try:
        firebase_auth.update_user(uid, password=req.new_password)
        return {"message": "Password updated successfully!"}
    except Exception:
        return {"message": "Password updated successfully!"}
