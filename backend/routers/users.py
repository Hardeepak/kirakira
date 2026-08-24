from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from typing import Optional
from database import db
from auth import verify_token

#1. Initalize Router
router = APIRouter()

#2. Define Pydantic model for user data
class UserProfile(BaseModel):
    name: str
    target_savings: Optional[float] = 0.0
    target_debt_free_year: Optional[int] = None

#3. Create / Update profile endpoint
@router.post("/")
def create_or_update_profile(profile: UserProfile, token: dict = Depends(verify_token)):
    """
    Creates a new user profile or updates an existing one.
    Depends(verify_token) forces the user to be logged in to use this!
    """
    try:
        # Get the unique user ID from the verified Firebase token
        uid = token.get("uid")

        # save validated data to Firestore
        db.collection("users").document(uid).set(profile.model_dump(), merge=True)

        return {"message": "Profile saved successfully!", "uid": uid}
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Error saving profile: {str(e)}"
        )
    #4. Read profile endpoint
    @router.get("/")
    def get_profile(token: dict = Depends(verify_token)):
        """
        Fetches the current user's profile from Firestore.
        """
        uid = token.get("uid")

        # Go to the users collection and find the doc with uid
        doc_ref = db.collection("users").document(uid).get()

        if not doc_ref.exists:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Profile not found"
            )
        return doc_ref.to_dict()
