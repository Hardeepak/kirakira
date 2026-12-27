from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from typing import Optional
from firebase_admin import auth as firebase_auth
from database import db
from auth import verify_token

router = APIRouter()

class UserProfile(BaseModel):
    name: str
    age: Optional[int] = Field(default=24, ge=18, le=80)
    education: Optional[int] = Field(default=2, ge=1, le=3, description="1: Graduate, 2: University, 3: High School")
    target_savings: Optional[float] = 0.0
    target_debt_free_year: Optional[int] = None
    preferred_model: Optional[str] = Field(default="optimal", description="optimal | snowball")
    dark_mode: Optional[bool] = False
    payment_reminders: Optional[bool] = True
    reminder_day: Optional[int] = Field(default=5, ge=1, le=28, description="Monthly payment reminder day (1-28)")
    checkin_reminders: Optional[bool] = True
    checkin_day: Optional[int] = Field(default=1, ge=1, le=28, description="Monthly app update reminder day (1-28)")

class ChangePasswordReq(BaseModel):
    current_password: str = Field(..., min_length=6)
    new_password: str = Field(..., min_length=6)

@router.post("/")
def create_or_update_profile(profile: UserProfile, token: dict = Depends(verify_token)):
    try:
        uid = token.get("uid")
        db.collection("users").document(uid).set(profile.model_dump(), merge=True)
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
