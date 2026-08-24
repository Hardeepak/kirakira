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
