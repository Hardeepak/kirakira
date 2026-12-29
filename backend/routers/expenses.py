import uuid
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException
from firebase_admin import firestore
from pydantic import BaseModel, Field
from auth import verify_token
from database import db

router = APIRouter()


class Expenses(BaseModel):
    category: str = Field(..., min_length=2, max_length=50)
    amount: float = Field(..., gt=0, allow_inf_nan=False, description="Amount must be greater than 0")
    date: str = Field(..., min_length=1, max_length=32)
    is_recurring: bool = False
    frequency: Literal["monthly", "weekly", "daily"] = "monthly"


@router.post("/")
def add_expense(expense: Expenses, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    expense_id = str(uuid.uuid4())
    db.collection("users").document(uid).collection("expenses").document(expense_id).set(expense.model_dump())
    return {"message": "Expense added successfully!", "expense_id": expense_id}


@router.get("/")
def get_expenses(token: dict = Depends(verify_token)):
    uid = token.get("uid")
    docs = (
        db.collection("users")
        .document(uid)
        .collection("expenses")
        .order_by("date", direction=firestore.Query.DESCENDING)
        .stream()
    )
    return [{**doc.to_dict(), "id": doc.id} for doc in docs]


@router.put("/{expense_id}")
def update_expense(expense_id: str, updated_expense: Expenses, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("expenses").document(expense_id)
    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Expense record not found")
    doc_ref.set(updated_expense.model_dump(), merge=True)
    return {"message": "Expense updated successfully!"}


@router.delete("/{expense_id}")
def delete_expense(expense_id: str, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("expenses").document(expense_id)
    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Expense record not found")
    doc_ref.delete()
    return {"message": "Expense deleted successfully!"}
