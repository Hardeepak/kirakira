def optimize_allocation_avalanche(surplus_cash: float, loans: list) -> dict:
    """
    Greedy Strategy 1: Debt Avalanche
    Sorts loans by highest interest rate first (descending).
    Allocates maximum possible surplus to the most expensive debt.
    """
    if surplus_cash <= 0 or not loans:
        return {}

    # 1. Sort loans by interest_rate descending
    sorted_loans = sorted(loans, key=lambda l: l['interest_rate'], reverse=True)
    
    remaining_cash = surplus_cash
    allocation_plan = {loan['id']: 0.0 for loan in loans}

    # 2. Greedily fill each loan up to its principal amount
    for loan in sorted_loans:
        if remaining_cash <= 0:
            break
        # Allocate up to the loan principal or whatever cash is left
        alloc = min(loan['principal_amount'], remaining_cash)
        allocation_plan[loan['id']] = round(alloc, 2)
        remaining_cash -= alloc

    return allocation_plan


def optimize_allocation_snowball(surplus_cash: float, loans: list) -> dict:
    """
    Greedy Strategy 2: Debt Snowball
    Sorts loans by lowest principal balance first (ascending).
    Allocates maximum possible surplus to the smallest debt for quick psychological wins.
    """
    if surplus_cash <= 0 or not loans:
        return {}

    # 1. Sort loans by principal_amount ascending
    sorted_loans = sorted(loans, key=lambda l: l['principal_amount'])
    
    remaining_cash = surplus_cash
    allocation_plan = {loan['id']: 0.0 for loan in loans}

    # 2. Greedily fill each loan up to its principal amount
    for loan in sorted_loans:
        if remaining_cash <= 0:
            break
        alloc = min(loan['principal_amount'], remaining_cash)
        allocation_plan[loan['id']] = round(alloc, 2)
        remaining_cash -= alloc

    return allocation_plan


# --- TEST BLOCK ---
if __name__ == "__main__":
    print("--- KiraKira Greedy Heuristics Test ---")
    surplus_money = 500.0
    dummy_loans = [
        {"id": "ptptn_123", "loan_type": "PTPTN", "principal_amount": 20000, "interest_rate": 1.0},
        {"id": "car_456", "loan_type": "Car Loan", "principal_amount": 35000, "interest_rate": 3.5},
        {"id": "credit_789", "loan_type": "Credit Card", "principal_amount": 2500, "interest_rate": 18.0}
    ]

    print("\n1. Avalanche Allocation (Highest APR First):")
    avalanche_result = optimize_allocation_avalanche(surplus_money, dummy_loans)
    for lid, amt in avalanche_result.items():
        print(f"-> Allocate RM {amt} to Loan ID: {lid}")

    print("\n2. Snowball Allocation (Smallest Balance First):")
    snowball_result = optimize_allocation_snowball(surplus_money, dummy_loans)
    for lid, amt in snowball_result.items():
        print(f"-> Allocate RM {amt} to Loan ID: {lid}")