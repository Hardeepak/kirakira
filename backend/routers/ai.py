import math
import os
from datetime import datetime
from typing import Literal, Optional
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
# LOAD PRE-TRAINED RANDOM FOREST MODELS (ONCE AT STARTUP)
# -------------------------------------------------------------------
MODEL_DIR = os.path.join(os.path.dirname(__file__), "..", "ml_engine", "saved_models")
CLASSIFIER_PATH = os.path.join(MODEL_DIR, "risk_classifier.joblib")
REGRESSOR_PATH = os.path.join(MODEL_DIR, "spending_regressor.joblib")

try:
    risk_model = joblib.load(CLASSIFIER_PATH)
    spending_model = joblib.load(REGRESSOR_PATH)
    print("Successfully loaded Random Forest ML models into FastAPI!")
except Exception as e:
    risk_model = None
    spending_model = None
    print(f"Warning: Could not load ML models: {e}")


# -------------------------------------------------------------------
# SCHEMAS
# -------------------------------------------------------------------
class OptimizeReq(BaseModel):
    surplus_cash: float = Field(..., ge=0, allow_inf_nan=False, description="Available balance (Income - Expenses)")
    strategy: Literal["optimal", "snowball"] = Field(default="optimal", description="Options: 'optimal' (LP) or 'snowball'")
    saving_allocation: Optional[float] = Field(
        default=None,
        ge=0,
        allow_inf_nan=False,
        description="Optional slider override for savings. Defaults to 1/4 of post-minimum surplus."
    )

class ExecuteAllocationReq(BaseModel):
    month: Optional[str] = Field(
        default=None,
        pattern=r"^\d{4}-(0[1-9]|1[0-2])$",
        description="YYYY-MM format, defaults to current month",
    )
    total_debt_paid: float = Field(..., ge=0, allow_inf_nan=False)
    saving_allocated: float = Field(..., ge=0, allow_inf_nan=False)
    allocation_plan: dict[str, float]

class ColdStartMLReq(BaseModel):
    age: int = Field(default=24, ge=18, le=70)
    education: int = Field(default=2, ge=1, le=3, description="1: Graduate, 2: University, 3: High School")
    monthly_income: float = Field(..., gt=0, allow_inf_nan=False)
    credit_limit: float = Field(default=5000.0, ge=0, allow_inf_nan=False)


# -------------------------------------------------------------------
# HELPERS: FREQUENCY NORMALIZATION, WEALTH TIP, TARGET DATE
# -------------------------------------------------------------------
def _to_monthly_amount(amount: float, is_recurring: bool, frequency: str) -> float:
    if not is_recurring:
        return amount
    freq = (frequency or "monthly").lower()
    if freq == "daily":
        return amount * 30.0
    if freq == "weekly":
        return amount * 4.33
    return amount

def _build_wealth_suggestion(saving_amt: float, is_high_risk: bool) -> dict:
    if saving_amt <= 0:
        return {
            "emergency_fund": 0.0,
            "investment": 0.0,
            "emergency_pct": 0,
            "investment_pct": 0,
            "summary": "Aggressive debt payoff mode is active:",
            "bullets": [
                {"label": "0% : RM 0", "detail": "All surplus is directed toward clearing high-APR debt."},
                {"label": "AI Tip", "detail": "Consider keeping at least RM 200 aside for sudden emergencies."},
            ],
            "message": "Aggressive debt payoff mode active. Consider keeping at least RM 200 aside for sudden emergencies."
        }
    if saving_amt < 300 or is_high_risk:
        amt = round(saving_amt, 2)
        reason = (
            "Your AI risk profile recommends strengthening your safety buffer first:"
            if is_high_risk
            else "Build your emergency cushion first before investing:"
        )
        return {
            "emergency_fund": amt,
            "investment": 0.0,
            "emergency_pct": 100,
            "investment_pct": 0,
            "summary": reason,
            "bullets": [
                {"label": f"100% : RM {amt:.0f}", "detail": "Emergency Fund (3-month safety buffer)"},
                {"label": "0% : RM 0", "detail": "Hold investing until buffer & risk improve"},
            ],
            "message": f"Keep 100% (RM {amt:.0f}) in your Emergency Fund first to build a safe 3-month buffer while clearing high-interest debt."
        }
    emergency = round(saving_amt * 0.70, 2)
    invest = round(saving_amt - emergency, 2)
    return {
        "emergency_fund": emergency,
        "investment": invest,
        "emergency_pct": 70,
        "investment_pct": 30,
        "summary": f"Based on your AI risk profile, split your RM {saving_amt:.0f} savings:",
        "bullets": [
            {"label": f"70% : RM {emergency:.0f}", "detail": "Emergency Fund (3-month safety buffer)"},
            {"label": f"30% : RM {invest:.0f}", "detail": "Low-Risk Investment (ASB / Tabung Haji / Versa ~4.5% p.a.)"},
        ],
        "message": f"Keep RM {emergency:.0f} (70%) in your Emergency Fund and allocate RM {invest:.0f} (30%) to low-risk investments (ASB / Tabung Haji / Versa ~4.5% p.a.) to grow passive returns."
    }

def _predict_high_risk(
    profile: dict,
    user_loans: list,
    monthly_income: float,
    available_balance: float,
    total_min: float,
) -> bool:
    if available_balance < total_min:
        return True
    if risk_model is None or not user_loans:
        return False
    # Only unsecured high-APR revolving debt maps to credit_limit utilization in training data
    revolving_debt = sum(
        float(l.get("principal_amount", 0.0))
        for l in user_loans
        if float(l.get("interest_rate", 0.0)) >= 10.0
    )
    safe_income = max(monthly_income, 1000.0)
    est_credit_limit = max(safe_income * 2.5, 5000.0)
    feat = pd.DataFrame([{
        "age": int(profile.get("age", 24)),
        "education": int(profile.get("education", 2)),
        "monthly_income": safe_income,
        "credit_limit": est_credit_limit,
        "total_debt": revolving_debt,
    }])
    return int(risk_model.predict(feat)[0]) == 1


def _add_months_label(months_ahead: int) -> str:
    now = datetime.now()
    total_m = (now.year * 12 + (now.month - 1)) + max(0, months_ahead)
    target_year = total_m // 12
    target_month = (total_m % 12) + 1
    month_names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    return f"{month_names[target_month - 1]} {target_year}"


# -------------------------------------------------------------------
# 1. SMART ALLOCATION (MIN FLOOR + 1/4 SAVING + UNTOUCHED LP / SNOWBALL)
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
            "interest_rate": float(data.get("interest_rate", 0.0)),
            "minimum_payment": float(data.get("minimum_payment", 0.0)),
        })

    if not user_loans:
        safe_cash = round(max(0.0, request.surplus_cash), 2)
        return {
            "available_balance": safe_cash,
            "surplus_cash": safe_cash,
            "total_minimum_payment": 0.0,
            "post_min_surplus": safe_cash,
            "default_saving_allocation": safe_cash,
            "saving_allocation": safe_cash,
            "total_loan_allocation": 0.0,
            "allocation_plan": {},
            "loan_breakdown": [],
            "ml_high_risk_flag": False,
            "ai_wealth_suggestion": _build_wealth_suggestion(safe_cash, False),
            "message": "User has no active loans to optimize!"
        }

    available_balance = max(0.0, float(request.surplus_cash))

    # STEP 1: Mandatory Minimum Payment Floor for EVERY loan (never negative)
    total_min = sum(min(l["minimum_payment"], l["principal_amount"]) for l in user_loans)
    base_allocations = {}
    remaining_loans_for_solver = []

    if available_balance < total_min and total_min > 0:
        scale = available_balance / total_min
        for l in user_loans:
            min_cap = min(l["minimum_payment"], l["principal_amount"])
            base_allocations[l["id"]] = round(min_cap * scale, 2)
        post_min_surplus = 0.0
        default_saving = 0.0
        saving_amt = 0.0
        extra_debt_budget = 0.0
        extra_allocations = {l["id"]: 0.0 for l in user_loans}
    else:
        for l in user_loans:
            min_cap = min(l["minimum_payment"], l["principal_amount"])
            base_allocations[l["id"]] = round(min_cap, 2)
            rem_principal = max(0.0, l["principal_amount"] - min_cap)
            if rem_principal > 0:
                remaining_loans_for_solver.append({
                    "id": l["id"],
                    "loan_type": l["loan_type"],
                    "principal_amount": rem_principal,
                    "interest_rate": l["interest_rate"],
                })

        post_min_surplus = max(0.0, available_balance - total_min)

        # STEP 2: Default 1/4 Saving Rule (only AFTER minimums are satisfied)
        default_saving = round(post_min_surplus * 0.25, 2)
        if request.saving_allocation is None:
            saving_amt = default_saving
        else:
            saving_amt = round(min(max(0.0, request.saving_allocation), post_min_surplus), 2)

        extra_debt_budget = max(0.0, post_min_surplus - saving_amt)

        # STEP 3: Run UNTOUCHED LP or Snowball solver on remaining debt budget
        if extra_debt_budget > 0 and remaining_loans_for_solver:
            if request.strategy.lower() == "snowball":
                extra_allocations = optimize_allocation_snowball(extra_debt_budget, remaining_loans_for_solver)
            else:
                extra_allocations = optimize_allocation_lp(extra_debt_budget, remaining_loans_for_solver)
        else:
            extra_allocations = {}

        used_extra = sum(extra_allocations.values())
        leftover = max(0.0, extra_debt_budget - used_extra)
        saving_amt = round(saving_amt + leftover, 2)

    algorithm_name = (
        "Greedy Snowball"
        if request.strategy.lower() == "snowball"
        else "Linear Programming"
    )

    allocation_plan = {}
    loan_breakdown = []
    total_interest_saved = 0.0
    total_loan_allocation = 0.0

    for l in user_loans:
        lid = l["id"]
        min_part = base_allocations.get(lid, 0.0)
        extra_part = round(float(extra_allocations.get(lid, 0.0)), 2)
        total_for_loan = round(min_part + extra_part, 2)

        allocation_plan[lid] = total_for_loan
        total_loan_allocation += total_for_loan
        # Count only extra repayment above mandatory minimums as interest saved
        total_interest_saved += extra_part * (l["interest_rate"] / 100.0)

        loan_breakdown.append({
            "id": lid,
            "loan_type": l["loan_type"],
            "interest_rate": l["interest_rate"],
            "principal_amount": l["principal_amount"],
            "minimum_payment": l["minimum_payment"],
            "allocated_amount": total_for_loan,
            "extra_amount": extra_part,
        })

    profile_doc = db.collection("users").document(uid).get()
    profile = profile_doc.to_dict() if profile_doc.exists else {}
    income_docs = db.collection("users").document(uid).collection("incomes").stream()
    real_income = sum(
        _to_monthly_amount(
            float(d.to_dict().get("amount", 0.0)),
            d.to_dict().get("is_recurring", False),
            d.to_dict().get("frequency", "monthly"),
        )
        for d in income_docs
    )
    ml_income = real_income if real_income > 0 else max(available_balance * 1.5, 1000.0)
    is_high_risk = _predict_high_risk(profile, user_loans, ml_income, available_balance, total_min)

    return {
        "available_balance": round(available_balance, 2),
        "surplus_cash": round(available_balance, 2),
        "total_minimum_payment": round(total_min, 2),
        "post_min_surplus": round(post_min_surplus, 2),
        "default_saving_allocation": round(default_saving, 2),
        "saving_allocation": round(saving_amt, 2),
        "total_loan_allocation": round(total_loan_allocation, 2),
        "strategy_selected": request.strategy,
        "algorithm_used": algorithm_name,
        "total_annual_interest_saved": round(total_interest_saved, 2),
        "allocation_plan": allocation_plan,
        "loan_breakdown": loan_breakdown,
        "ml_high_risk_flag": is_high_risk,
        "ai_wealth_suggestion": _build_wealth_suggestion(saving_amt, is_high_risk),
    }


# -------------------------------------------------------------------
# 2. EXECUTE MONTHLY SMART ALLOCATION (SAFE IDEMPOTENT DELTA DEDUCTION)
# -------------------------------------------------------------------
@router.post("/execute_allocation")
def execute_allocation(request: ExecuteAllocationReq, token: dict = Depends(verify_token)):
    uid = token.get("uid")
    month_key = request.month or datetime.now().strftime("%Y-%m")

    # Reject negative or non-finite values so attackers cannot inflate loan balances
    sanitized_plan: dict[str, float] = {}
    for lid, raw_amt in request.allocation_plan.items():
        amt = float(raw_amt)
        if not math.isfinite(amt) or amt < 0:
            raise HTTPException(
                status_code=400,
                detail="Allocation amounts must be finite and non-negative",
            )
        sanitized_plan[str(lid)] = round(amt, 2)

    alloc_ref = db.collection("users").document(uid).collection("allocations").document(month_key)
    prev_snap = alloc_ref.get()
    prev_plan = prev_snap.to_dict().get("allocation_plan", {}) if prev_snap.exists else {}

    loans_col = db.collection("users").document(uid).collection("loans")
    docs = list(loans_col.stream())

    remaining_after_pay = 0.0
    updated_count = 0
    batch = db.batch()

    for doc in docs:
        data = doc.to_dict()
        lid = doc.id
        current_principal = float(data.get("principal_amount", 0.0))
        old_paid = float(prev_plan.get(lid, 0.0))
        new_paid = sanitized_plan.get(lid, 0.0)
        delta = round(new_paid - old_paid, 2)

        if abs(delta) > 0.001:
            new_principal = round(max(0.0, current_principal - delta), 2)
            batch.set(loans_col.document(lid), {"principal_amount": new_principal}, merge=True)
            remaining_after_pay += new_principal
            updated_count += 1
        else:
            remaining_after_pay += current_principal

    record = {
        "month": month_key,
        "total_debt_paid": round(request.total_debt_paid, 2),
        "saving_allocated": round(request.saving_allocated, 2),
        "remaining_debt": round(remaining_after_pay, 2),
        "allocation_plan": sanitized_plan,
        "executed_at": datetime.now().isoformat(),
    }

    batch.set(alloc_ref, record, merge=True)
    batch.commit()
    return {
        "message": "Smart Allocation Executed",
        "updated_loans": updated_count,
        "record": record,
    }


# -------------------------------------------------------------------
# 3. MACHINE LEARNING COLD-START PREDICTION
# -------------------------------------------------------------------
@router.post("/predict_spending")
def predict_user_financials(request: ColdStartMLReq, token: dict = Depends(verify_token)):
    if risk_model is None or spending_model is None:
        raise HTTPException(status_code=500, detail="Machine learning models are not currently loaded.")

    uid = token.get("uid")
    docs = db.collection("users").document(uid).collection("loans").stream()
    total_debt = sum([float(doc.to_dict().get("principal_amount", 0.0)) for doc in docs])

    feature_df = pd.DataFrame([{
        "age": request.age,
        "education": request.education,
        "monthly_income": request.monthly_income,
        "credit_limit": request.credit_limit,
        "total_debt": total_debt
    }])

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
# 4. DEBT-FREE TIMELINE PROJECTION (REAL INCOME/EXPENSE SURPLUS)
# -------------------------------------------------------------------
@router.get("/debt_free_timeline")
def calculate_debt_free_timeline(token: dict = Depends(verify_token)):
    uid = token.get("uid")

    incomes = [d.to_dict() for d in db.collection("users").document(uid).collection("incomes").stream()]
    expenses = [d.to_dict() for d in db.collection("users").document(uid).collection("expenses").stream()]
    loans = [d.to_dict() for d in db.collection("users").document(uid).collection("loans").stream()]

    total_income = sum(_to_monthly_amount(float(i.get("amount", 0)), i.get("is_recurring", False), i.get("frequency", "monthly")) for i in incomes)
    total_expenses = sum(_to_monthly_amount(float(e.get("amount", 0)), e.get("is_recurring", False), e.get("frequency", "monthly")) for e in expenses)
    total_debt = sum(float(l.get("principal_amount", 0.0)) for l in loans)
    total_min_monthly = sum(float(l.get("minimum_payment", 0.0)) for l in loans)

    if total_debt <= 0:
        return {"message": "User has zero debt! 100% Debt-Free."}
    if total_min_monthly <= 0:
        return {"error": "Minimum monthly payment cannot be zero."}

    available = max(0.0, total_income - total_expenses)
    post_min = max(0.0, available - total_min_monthly)
    extra_for_debt = post_min * 0.75

    baseline_months = int(total_debt / total_min_monthly)
    accelerated_monthly = total_min_monthly + extra_for_debt
    accelerated_months = int(total_debt / accelerated_monthly) if accelerated_monthly > 0 else baseline_months
    months_shaved_off = max(0, baseline_months - accelerated_months)

    return {
        "total_current_debt": round(total_debt, 2),
        "total_required_minimum_payment": round(total_min_monthly, 2),
        "baseline_timeline_months": baseline_months,
        "baseline_timeline_years": round(baseline_months / 12.0, 1),
        "accelerated_timeline_months": accelerated_months,
        "accelerated_timeline_years": round(accelerated_months / 12.0, 1),
        "estimated_months_saved": months_shaved_off,
        "debt_free_target_date": _add_months_label(accelerated_months),
    }


# -------------------------------------------------------------------
# 5. COMPOSITE FINANCIAL HEALTH OVERVIEW (POWERS HOME DASHBOARD)
# -------------------------------------------------------------------
@router.get("/financial_health_overview")
def get_financial_health_overview(token: dict = Depends(verify_token)):
    uid = token.get("uid")

    profile_doc = db.collection("users").document(uid).get()
    profile = profile_doc.to_dict() if profile_doc.exists else {}

    incomes = [d.to_dict() for d in db.collection("users").document(uid).collection("incomes").stream()]
    expenses = [d.to_dict() for d in db.collection("users").document(uid).collection("expenses").stream()]
    loan_docs = list(db.collection("users").document(uid).collection("loans").stream())
    alloc_docs = list(db.collection("users").document(uid).collection("allocations").stream())

    total_income = sum(_to_monthly_amount(float(i.get("amount", 0)), i.get("is_recurring", False), i.get("frequency", "monthly")) for i in incomes)
    total_expenses = sum(_to_monthly_amount(float(e.get("amount", 0)), e.get("is_recurring", False), e.get("frequency", "monthly")) for e in expenses)

    user_loans = []
    total_debt = 0.0
    total_min_monthly = 0.0
    for doc in loan_docs:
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
            "interest_rate": rate,
            "minimum_payment": m_amt,
        })

    available = max(0.0, total_income - total_expenses)
    post_min = max(0.0, available - total_min_monthly)
    saving_default = round(post_min * 0.25, 2)
    extra_debt = max(0.0, post_min - saving_default)
    debt_allocation_total = round(min(available, total_min_monthly + extra_debt), 2)

    if total_min_monthly > 0 and total_debt > 0:
        baseline_months = max(1, int(total_debt / total_min_monthly))
        accel_pay = total_min_monthly + extra_debt
        accelerated_months = max(1, int(total_debt / accel_pay)) if accel_pay > 0 else baseline_months
        months_saved = max(0, baseline_months - accelerated_months)
    else:
        baseline_months, accelerated_months, months_saved = 0, 0, 0

    preferred_model = (profile.get("preferred_model") or "optimal").lower()
    remaining_for_solver = [
        {
            "id": l["id"],
            "loan_type": l["loan_type"],
            "principal_amount": max(0.0, l["principal_amount"] - min(l["minimum_payment"], l["principal_amount"])),
            "interest_rate": l["interest_rate"],
        }
        for l in user_loans
        if l["principal_amount"] > min(l["minimum_payment"], l["principal_amount"])
    ]
    if extra_debt > 0 and remaining_for_solver:
        optimal_plan = (
            optimize_allocation_snowball(extra_debt, remaining_for_solver)
            if preferred_model == "snowball"
            else optimize_allocation_lp(extra_debt, remaining_for_solver)
        )
    else:
        optimal_plan = {}

    is_high_risk = _predict_high_risk(profile, user_loans, total_income, available, total_min_monthly)
    risk_tier = "High Risk (Action Needed)" if is_high_risk else "Healthy / Low Risk"

    history = [d.to_dict() for d in alloc_docs]
    history.sort(key=lambda x: x.get("month", ""))

    return {
        "cashflow": {
            "total_income": round(total_income, 2),
            "total_expenses": round(total_expenses, 2),
            "debt_allocation": debt_allocation_total,
            "savings": saving_default,
        },
        "summary": {
            "total_debt": round(total_debt, 2),
            "total_minimum_monthly": round(total_min_monthly, 2),
            "financial_risk_tier": risk_tier,
        },
        "timeline": {
            "baseline_months": baseline_months,
            "accelerated_months": accelerated_months,
            "months_saved": months_saved,
            "target_date": _add_months_label(accelerated_months),
        },
        "performance_history": history[-5:],
        "optimal_repayment_plan": optimal_plan,
    }
