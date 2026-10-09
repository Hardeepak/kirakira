from scipy.optimize import linprog
import numpy as np

def optimize_allocation_lp(surplus_cash: float, loans: list):
    """
    Allocates surplus cash to list of loans using linear programming to maximize total interes savings.
    
    loans format: [{'id: '1', 'interest_rate': 5.0, 'pricipal_amount': 10000}, ...]
    """
    # No extra money return nothing
    if surplus_cash <= 0 or not loans:
        return {}

    num_loans = len(loans)

    # Objective function: maximize interest saved
    # lp only does *minimization*, so interest rate will be -ve
    # Maximum 5% = -0.05 (minimizing rate)
    c =[-1 * (loan['interest_rate'] / 100.0) for loan in loans]

    # Constraint: Cannot allocate > user have
    # matrix equation means: (x1 + x2 + x3 ...) <= surplus_cash
    A_ub = [np.ones(num_loans)]
    b_ub = [surplus_cash]

    # Bounds: Each loan, allocated amount must be >=0, !> principal amount owed
    bounds = [(0, loan['principal_amount']) for loan in loans]

    # Solve the linear programming problem
    result = linprog(c, A_ub=A_ub, b_ub=b_ub, bounds=bounds, method='highs')

    allocation_plan = {}
    if result.success:
        for i, loan in enumerate(loans):
            allocation_plan[loan['id']] = round(result.x[i], 2)

    return allocation_plan

# --- TEST DATA ---
if __name__ == "__main__":
    print("---KiraKira LP Test---")

    #1. user has 500 extra this month to pay off debt
    surplus_money = 500.0

    #dummy data for loans
    my_loans = [
        {"id": "ptptn_123", "loan_type": "PTPTN", "principal_amount": 20000, "interest_rate": 1.0},
        {"id": "car_456", "loan_type": "Car Loan", "principal_amount": 35000, "interest_rate": 3.5},
        {"id": "credit_789", "loan_type": "Credit Card", "principal_amount": 2500, "interest_rate": 18.0}
    ]

    print(f"User has RM {surplus_money} to distribute.")
    print("Running LP Optimization Algorithm...")

    # Run the algo
    result = optimize_allocation_lp(surplus_money, my_loans)

    print("\n--- Allocation Plan ---")
    for load_id, amount in result.items():
        print(f"-> Allocate RM {amount} to Loan ID: {load_id}")