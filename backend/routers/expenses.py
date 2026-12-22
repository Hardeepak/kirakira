from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
import uuid
from database import db
from auth import verify_token
from firebase_admin import firestore

#1. Initialize Router
router = APIRouter()

class Expenses(BaseModel):
    category: str = Field(..., min_length=2, max_length=50)
    amount: float = Field(..., gt=0, description="Amount must be greater than 0")
    date: str
    is_recurring: bool = False
    frequency: str = Field(default="monthly", description="monthly | weekly | daily")

@router.post("/")
def add_expense(expense: Expenses, token: dict = Depends(verify_token)):
    uid = token.get("uid")

    expense_id = str(uuid.uuid4())

    db.collection("users").document(uid).collection("expenses").document(expense_id).set(expense.model_dump())

    return {"message": "Expense added successfully!", "expense_id": expense_id}

@router.get("/")
def get_expenses(token: dict = Depends(verify_token)):
    uid = token.get("uid")
    docs = db.collection("users").document(uid).collection("expenses").order_by("date", direction=firestore.Query.DESCENDING).stream()

    expenses_list = []
    for doc in docs:
        data = doc.to_dict()
        data["id"] = doc.id
        expenses_list.append(data)

    return expenses_list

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