from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from database import db
from auth import verify_token
from ai_engine.linear_programming import optimize_allocation_lp
from ai_engine.greedy_heuristics import optimize_allocation_snowball

router = APIRouter()

class OptimizeReq(BaseModel):
    surplus_cash: float = Field(..., gt=0, description="Disposable surplus money to allocate")
    strategy: str = Field(default="optimal", description="Options: 'optimal' (LP) or 'snowball' (Smallest balance first)")

@router.post("/optimize_allocation")
def get_optimal_allocation(request: OptimizeReq, token: dict = Depends(verify_token)):
    uid = token.get("uid")

    # 1. Fetch user's real active loans from Firestore
    docs = db.collection("users").document(uid).collection("loans").stream()

    user_loans = []
    for doc in docs:
        data = doc.to_dict()
        user_loans.append({
            "id": doc.id,
            "loan_type": data.get("loan_type", "Loan"),
            "principal_amount": float(data.get("principal_amount", 0.0)),
            "interest_rate": float(data.get("interest_rate", 0.0))
        })

    if not user_loans:
        return {"message": "User has no active loans to optimize!"}

    # 2. Execute selected optimization algorithm
    if request.strategy.lower() == "snowball":
        allocation_plan = optimize_allocation_snowball(request.surplus_cash, user_loans)
        algorithm_name = "Greedy Snowball (Psychological Momentum)"
    else:
        allocation_plan = optimize_allocation_lp(request.surplus_cash, user_loans)
        algorithm_name = "Linear Programming (Mathematically Optimal)"

    # 3. Calculate total estimated annual interest saved
    loan_lookup = {l['id']: l for l in user_loans}
    total_interest_saved = 0.0
    for loan_id, allocated_amount in allocation_plan.items():
        if loan_id in loan_lookup:
            rate = loan_lookup[loan_id]['interest_rate']
            total_interest_saved += allocated_amount * (rate / 100.0)

    return {
        "surplus_cash": request.surplus_cash,
        "strategy_selected": request.strategy,
        "algorithm_used": algorithm_name,
        "total_annual_interest_saved": round(total_interest_saved, 2),
        "allocation_plan": allocation_plan
    }