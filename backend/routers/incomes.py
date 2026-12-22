from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
import uuid
from database import db
from auth import verify_token
from firebase_admin import firestore

router = APIRouter()

#1. Define data model for income
class Income(BaseModel):
    source: str = Field(..., min_length=2, max_length=50)
    amount: float = Field(..., gt=0, description="Amount must be greater than 0")
    date: str
    is_recurring: bool = False
    frequency: str = Field(default="monthly", description="monthly | weekly | daily")

#2. Add Income endpoint
@router.post("/")
def add_income(income: Income, token: dict = Depends(verify_token)):
    uid = token.get("uid")

    # Generate a unique ID for the income entry
    income_id = str(uuid.uuid4())

    #Save it inside the income subcollection of the specific user
    db.collection("users").document(uid).collection("incomes").document(income_id).set(income.model_dump())

    return {"message": "Income added successfully!", "income_id": income_id}

#3. Get all income endpoint
@router.get("/")
def get_incomes(token: dict = Depends(verify_token)):
    uid = token.get("uid")
    # Fetch all income documents for the user
    docs = db.collection("users").document(uid).collection("incomes").order_by("date", direction=firestore.Query.DESCENDING).stream()

    incomes_list = []
    for doc in docs:
        data = doc.to_dict()
        data["id"] = doc.id #add id so the mobile app knows
        incomes_list.append(data)

    return incomes_list

#4. Update Income Endpoint (PUT)
@router.put("/{income_id}")
def update_income(income_id: str, updated_income: Income, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("incomes").document(income_id)

    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Income record not found")

    doc_ref.set(updated_income.model_dump(), merge=True)
    return {"message": "Income updated successfully!"}

#5. Delete Income Endpoint (DELETE)      
@router.delete("/{income_id}")
def delete_income(income_id: str, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("incomes").document(income_id)

    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Income record not found")

    doc_ref.delete()
    return {"message": "Income deleted successfully!"}
