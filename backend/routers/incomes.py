import uuid
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from firebase_admin import firestore
from pydantic import BaseModel, Field
from auth import verify_token
from database import db

router = APIRouter()


class Income(BaseModel):
    source: str = Field(..., min_length=2, max_length=50)
    amount: float = Field(..., gt=0, allow_inf_nan=False, description="Amount must be greater than 0")
    date: str = Field(..., min_length=1, max_length=32)
    is_recurring: bool = False
    frequency: Literal["monthly", "weekly", "daily"] = "monthly"


@router.post("/")
def add_income(income: Income, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    income_id = str(uuid.uuid4())
    db.collection("users").document(uid).collection("incomes").document(income_id).set(income.model_dump())
    return {"message": "Income added successfully!", "income_id": income_id}


@router.get("/")
def get_incomes(token: dict = Depends(verify_token)):
    uid = token.get("uid")
    docs = (
        db.collection("users")
        .document(uid)
        .collection("incomes")
        .order_by("date", direction=firestore.Query.DESCENDING)
        .stream()
    )
    return [{**doc.to_dict(), "id": doc.id} for doc in docs]


@router.put("/{income_id}")
def update_income(income_id: str, updated_income: Income, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("incomes").document(income_id)
    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Income record not found")
    doc_ref.set(updated_income.model_dump(), merge=True)
    return {"message": "Income updated successfully!"}


@router.delete("/{income_id}")
def delete_income(income_id: str, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("incomes").document(income_id)
    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Income record not found")
    doc_ref.delete()
    return {"message": "Income deleted successfully!"}
