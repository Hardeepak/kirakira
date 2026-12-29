from fastapi.testclient import TestClient
from main import app
from auth import verify_token

#1. Create fake token for testing
def override_verify_token():
    return {"uid": "test_user_8"}

# tell FastAPI to use the override function for the verify_token dependency
app.dependency_overrides[verify_token] = override_verify_token

client = TestClient(app)

# Test create user
def test_create_user():
    response = client.post("/api/users/", json={"name": "Test User", "target_savings": 1000.0})
    assert response.status_code == 200
    assert response.json()["message"] == "Profile saved successfully!"

# Test income
def test_add_income():
    response = client.post("/api/incomes/", json={"source": "Test Salary", "amount": 2000.0, "date": "2026-08-25"})
    assert response.status_code == 200
    assert "income_id" in response.json()

# Test add loan
def test_add_loan():
    response = client.post("/api/loans/", json={"loan_type": "PTPTN", "principal_amount": 15000.0, "interest_rate": 1.0, "minimum_payment": 150.0, "remaining_months": 120})
    assert response.status_code == 200
    assert "loan_id" in response.json()

# Test get loan summary
def test_get_loan_summary():
    response = client.get("/api/loans/summary")
    assert response.status_code == 200
    #at least 15000
    assert response.json() ["total_current_debt"] >= 15000.0

def test_optimize_allocation():
    response = client.post("/api/ai/optimize_allocation", json={"surplus_cash": 500.0, "strategy": "optimal"})
    assert response.status_code == 200
    assert "allocation_plan" in response.json()
    assert response.json()["total_annual_interest_saved"] > 0

def test_debt_free_timeline():
    response = client.get("/api/ai/debt_free_timeline")
    assert response.status_code == 200
    assert "baseline_timeline_months" in response.json()
    
def test_financial_health_overview():
    response = client.get("/api/ai/financial_health_overview")
    assert response.status_code == 200
    data = response.json()
    assert "summary" in data
    assert "timeline" in data
    assert "optimal_repayment_plan" in data

def test_auth_rejects_missing_and_malformed_dev_uid():
    app.dependency_overrides.pop(verify_token, None)
    try:
        assert client.get("/api/loans/").status_code == 401
        bad = client.get("/api/loans/", headers={"Authorization": "Bearer dev_uid:../other"})
        assert bad.status_code == 401
        empty = client.get("/api/loans/", headers={"Authorization": "Bearer dev_uid:"})
        assert empty.status_code == 401
    finally:
        app.dependency_overrides[verify_token] = override_verify_token

def test_rejects_negative_and_invalid_allocation_payload():
    neg = client.post("/api/ai/optimize_allocation", json={"surplus_cash": -10.0, "strategy": "optimal"})
    assert neg.status_code == 422
    bad_month = client.post(
        "/api/ai/execute_allocation",
        json={"month": "2026-13", "total_debt_paid": 100.0, "saving_allocated": 50.0, "allocation_plan": {}},
    )
    assert bad_month.status_code == 422
    neg_plan = client.post(
        "/api/ai/execute_allocation",
        json={"month": "2026-12", "total_debt_paid": 100.0, "saving_allocated": 50.0, "allocation_plan": {"loan1": -50.0}},
    )
    assert neg_plan.status_code == 400
