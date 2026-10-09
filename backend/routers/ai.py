from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from database import db
from auth import verify_token
from ai_engine.linear_programming import optimize_allocation_lp

router = APIRouter()

class OptimizeReq(BaseModel):
    surplus_cash: float

@router.post("/optimize_allocation")
def get_optimal_allocation(request: OptimizeReq, token: dict = Depends(verify_token)):
    uid = token.get("uid")

    # Fetch user's loans from db
    docs = db.collection("users").document(uid).collection("loans").stream()

    user_loans = []
    for doc in docs:
        data = doc.to_dict()
        user_loans.append({
            "id": doc.id,
            "loan_type": data.get("loan_type"),
            "principal_amount": data.get("principal_amount", 0.0),
            "interest_rate": data.get("interest_rate", 0.0)
        })

    # If no loans, tell app
    if not user_loans:
        return{"message": "User has no active loans to optimize!"}

    # Run AI engine
    optimal_plan = optimize_allocation_lp(request.surplus_cash, user_loans)

    return{"surplus_cash": request.surplus_cash, "algorithm_used": "Linear Programming", "optimal_allocation": optimal_plan }
    

