import os
import joblib
import pandas as pd
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from database import db
from auth import verify_token
from ai_engine.linear_programming import optimize_allocation_lp
from ai_engine.greedy_heuristics import optimize_allocation_snowball

router = APIRouter()

# -------------------------------------------------------------------
# LOAD PRE-TRAINED MACHINE LEARNING MODELS (ONCE AT STARTUP)
# -------------------------------------------------------------------
MODEL_DIR = os.path.join(os.path.dirname(__file__), "..", "ml_engine", "saved_models")
CLASSIFIER_PATH = os.path.join(MODEL_DIR, "risk_classifier.joblib")
REGRESSOR_PATH = os.path.join(MODEL_DIR, "spending_regressor.joblib")

# Fallback check if risk classifier has leading space
if not os.path.exists(CLASSIFIER_PATH) and os.path.exists(os.path.join(MODEL_DIR, " risk_classifier.joblib")):
    CLASSIFIER_PATH = os.path.join(MODEL_DIR, " risk_classifier.joblib")

try:
    risk_model = joblib.load(CLASSIFIER_PATH)
    spending_model = joblib.load(REGRESSOR_PATH)
    print("✅ Successfully loaded Random Forest ML models into FastAPI!")
except Exception as e:
    risk_model = None
    spending_model = None
    print(f"⚠️ Warning: Could not load ML models: {e}")


# -------------------------------------------------------------------
# SCHEMAS
# -------------------------------------------------------------------
class OptimizeReq(BaseModel):
    surplus_cash: float = Field(..., gt=0, description="Disposable surplus money to allocate")
    strategy: str = Field(default="optimal", description="Options: 'optimal' (LP) or 'snowball' (Smallest balance first)")

class ColdStartMLReq(BaseModel):
    age: int = Field(default=24, ge=18, le=70)
    education: int = Field(default=2, ge=1, le=3, description="1: Graduate, 2: University, 3: High School")
    monthly_income: float = Field(..., gt=0)
    credit_limit: float = Field(default=5000.0, ge=0)


# -------------------------------------------------------------------
# 1. OPTIMIZATION ENDPOINT (LINEAR PROGRAMMING / SNOWBALL)
# -------------------------------------------------------------------
@router.post("/optimize_allocation")
def get_optimal_allocation(request: OptimizeReq, token: dict = Depends(verify_token)):
    uid = token.get("uid")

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

    if request.strategy.lower() == "snowball":
        allocation_plan = optimize_allocation_snowball(request.surplus_cash, user_loans)
        algorithm_name = "Greedy Snowball (Psychological Momentum)"
    else:
        allocation_plan = optimize_allocation_lp(request.surplus_cash, user_loans)
        algorithm_name = "Linear Programming (Mathematically Optimal)"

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


# -------------------------------------------------------------------
# 2. MACHINE LEARNING COLD-START PREDICTION (DAY 50)
# -------------------------------------------------------------------
@router.post("/predict_spending")
def predict_user_financials(request: ColdStartMLReq, token: dict = Depends(verify_token)):
    """
    Predicts expected discretionary spending and distress risk for a user 
    using the pre-trained Random Forest ML models.
    """
    if risk_model is None or spending_model is None:
        raise HTTPException(status_code=500, detail="Machine learning models are not currently loaded.")

    uid = token.get("uid")

    # Fetch total debt from Firestore
    docs = db.collection("users").document(uid).collection("loans").stream()
    total_debt = sum([doc.to_dict().get("principal_amount", 0.0) for doc in docs])

    # Prepare feature vector for ML models
    feature_df = pd.DataFrame([{
        "age": request.age,
        "education": request.education,
        "monthly_income": request.monthly_income,
        "credit_limit": request.credit_limit,
        "total_debt": total_debt
    }])

    # Run predictions
    pred_risk = int(risk_model.predict(feature_df)[0])
    risk_probs = risk_model.predict_proba(feature_df)[0]
    pred_spending = float(spending_model.predict(feature_df)[0])

    return {
        "monthly_income": request.monthly_income,
        "total_current_debt": round(total_debt, 2),
        "predicted_monthly_discretionary_spending": round(pred_spending, 2),
        "financial_risk_tier": "High Risk (Action Needed)" if pred_risk == 1 else "Healthy / Low Risk",
        "risk_probability_percentage": round(risk_probs[1] * 100.0, 1),
        "recommended_savings_buffer": round(request.monthly_income * 0.15, 2)
    }


# -------------------------------------------------------------------
# 3. DEBT-FREE TIMELINE PROJECTION (DAY 51)
# -------------------------------------------------------------------
@router.get("/debt_free_timeline")
def calculate_debt_free_timeline(token: dict = Depends(verify_token)):
    """
    Calculates estimated months until debt freedom comparing standard minimums 
    versus allocating surplus funds.
    """
    uid = token.get("uid")
    docs = db.collection("users").document(uid).collection("loans").stream()

    total_debt = 0.0
    total_min_monthly = 0.0
    for doc in docs:
        data = doc.to_dict()
        total_debt += float(data.get("principal_amount", 0.0))
        total_min_monthly += float(data.get("minimum_payment", 0.0))

    if total_debt <= 0:
        return {"message": "User has zero debt! 100% Debt-Free."}

    if total_min_monthly <= 0:
        return {"error": "Minimum monthly payment cannot be zero."}

    # Standard timeline without extra surplus payments
    baseline_months = int(total_debt / total_min_monthly)

    # Accelerated timeline assuming user puts an extra RM 300 surplus monthly
    accelerated_months = int(total_debt / (total_min_monthly + 300.0))
    months_shaved_off = max(0, baseline_months - accelerated_months)

    return {
        "total_current_debt": round(total_debt, 2),
        "total_required_minimum_payment": round(total_min_monthly, 2),
        "baseline_timeline_months": baseline_months,
        "baseline_timeline_years": round(baseline_months / 12.0, 1),
        "accelerated_timeline_months": accelerated_months,
        "accelerated_timeline_years": round(accelerated_months / 12.0, 1),
        "estimated_months_saved": months_shaved_off
    }

# -------------------------------------------------------------------
# 4. COMPOSITE FINANCIAL HEALTH OVERVIEW (DAY 52)
# -------------------------------------------------------------------
@router.get("/financial_health_overview")
def get_financial_health_overview(token: dict = Depends(verify_token)):
    """
    Unified composite endpoint for the Flutter mobile dashboard.
    Combines debt summaries, predictive ML spending/risk, and optimal allocation.
    """
    uid = token.get("uid")

    # Fetch loans
    docs = db.collection("users").document(uid).collection("loans").stream()
    user_loans = []
    total_debt = 0.0
    total_min_monthly = 0.0

    for doc in docs:
        data = doc.to_dict()
        p_amt = float(data.get("principal_amount", 0.0))
        m_amt = float(data.get("minimum_payment", 0.0))
        rate = float(data.get("interest_rate", 0.0))

        total_debt += p_amt
        total_min_monthly += m_amt
        user_loans.append({
            "id": doc.id,
            "loan_type": data.get("loan_type", "Loan"),
            "principal_amount": p_amt,
            "interest_rate": rate
        })

    # 1. Timeline metrics
    if total_min_monthly > 0:
        baseline_months = int(total_debt / total_min_monthly)
        accelerated_months = int(total_debt / (total_min_monthly + 300.0))
        months_saved = max(0, baseline_months - accelerated_months)
    else:
        baseline_months, accelerated_months, months_saved = 0, 0, 0

    # 2. Linear Programming Surplus Allocation (assuming baseline RM 300 surplus)
    optimal_plan = optimize_allocation_lp(300.0, user_loans) if user_loans else {}

    # 3. ML Risk Tier
    risk_tier = "Healthy"
    if risk_model is not None and user_loans:
        feat = pd.DataFrame([{
            "age": 24, "education": 2, "monthly_income": 3500.0,
            "credit_limit": 5000.0, "total_debt": total_debt
        }])
        pred_risk = int(risk_model.predict(feat)[0])
        risk_tier = "High Risk (Action Needed)" if pred_risk == 1 else "Healthy / Low Risk"

    return {
        "summary": {
            "total_debt": round(total_debt, 2),
            "total_minimum_monthly": round(total_min_monthly, 2),
            "financial_risk_tier": risk_tier
        },
        "timeline": {
            "baseline_months": baseline_months,
            "accelerated_months": accelerated_months,
            "months_saved": months_saved
        },
        "optimal_repayment_plan": optimal_plan
    }