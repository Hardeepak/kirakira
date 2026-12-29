import uuid
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from auth import verify_token
from database import db

router = APIRouter()


class LoanData(BaseModel):
    loan_type: str = Field(..., min_length=1, max_length=100, description="e.g., PTPTN, Car Loan, Credit Card")
    principal_amount: float = Field(..., gt=0, allow_inf_nan=False, description="Total amount currently owed")
    interest_rate: float = Field(..., ge=0, le=200, allow_inf_nan=False, description="Annual Interest Rate (APR) in %")
    minimum_payment: float = Field(..., gt=0, allow_inf_nan=False, description="Required monthly payment")
    remaining_months: int = Field(..., gt=0, le=1200, description="Months left to pay off")


@router.post("/")
def add_loan(loan: LoanData, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    loan_id = str(uuid.uuid4())
    db.collection("users").document(uid).collection("loans").document(loan_id).set(loan.model_dump())
    return {"message": "Loan added successfully!", "loan_id": loan_id}


@router.get("/")
def get_loans(token: dict = Depends(verify_token)):
    uid = token.get("uid")
    docs = db.collection("users").document(uid).collection("loans").stream()
    return [{**doc.to_dict(), "id": doc.id} for doc in docs]


@router.get("/summary")
def get_loan_summary(token: dict = Depends(verify_token)):
    """Calculates total debt and total required minimum monthly payments across active loans."""
    uid = token.get("uid")
    docs = db.collection("users").document(uid).collection("loans").stream()

    total_debt = 0.0
    total_minimum_monthly = 0.0
    for doc in docs:
        data = doc.to_dict()
        total_debt += data.get("principal_amount", 0)
        total_minimum_monthly += data.get("minimum_payment", 0)

    return {"total_current_debt": total_debt, "total_minimum_monthly": total_minimum_monthly}


@router.put("/{loan_id}")
def update_loan(loan_id: str, updated_loan: LoanData, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("loans").document(loan_id)
    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Loan record not found")
    doc_ref.set(updated_loan.model_dump(), merge=True)
    return {"message": "Loan updated successfully!"}


@router.delete("/{loan_id}")
def delete_loan(loan_id: str, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    doc_ref = db.collection("users").document(uid).collection("loans").document(loan_id)
    if not doc_ref.get().exists:
        raise HTTPException(status_code=404, detail="Loan record not found")
    doc_ref.delete()
    return {"message": "Loan deleted successfully!"}
