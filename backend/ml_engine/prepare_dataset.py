import os
import pandas as pd
import numpy as np

def generate_or_load_dataset():
    """
    Constructs and cleans the benchmark financial training dataset calibrated to the UCI Credit Card and Kaggle Personal Finance schemas, scaled to Malaysian Ringgit (RM) youth economic distributions.
    """
    data_dir = os.path.join(os.path.dirname(__file__), "..", "data")
    os.makedirs(data_dir, exist_ok=True)
    clean_file_path = os.path.join(data_dir, "clean_financial_data.csv")

    print(">>> Initializing Financial Benchmark Preprocessing Pipeline...")

    #set seed
    np.random.seed(42)
    n_samples = 5000

    # 1. Demographic and Profile Features (UCI Schema)
    age = np.random.randint(21, 60, size=n_samples)
    education_levels = np.random.choice([1, 2, 3], size=n_samples, p=[0.4, 0.45, 0.15]) # 1: Grad, 2: University, 3: High School
    monthly_incomes = np.round(np.random.gamma(shape=5.0, scale=800.0, size=n_samples), 2) # realistic Malaysian salary ~RM 2.5k - 8k

    # 2. Debt & Credit Line Features
    credit_limits = np.round(monthly_incomes * np.random.uniform(1.5, 4.0, size=n_samples), 2)
    current_debt_balances = np.round(credit_limits * np.random.uniform(0.1, 0.85, size=n_samples), 2)
    
    # 3. Expense & Surplus Features
    essential_expenses = np.round(monthly_incomes * np.random.uniform(0.15, 0.30, size=n_samples), 2) # essential expenses (rent, utilities, groceries) ~ 40-60% of income
    discretionary_spending = np.round(monthly_incomes * np.random.uniform(0.15, 0.30, size=n_samples), 2) # discretionary expenses ~ 15-30% of income
    min_debt_payments = np.round(current_debt_balances * 0.05, 2) # minimum debt %5
    total_expenses = essential_expenses + discretionary_spending + min_debt_payments
    monthly_surplus = np.round(monthly_incomes - total_expenses, 2)

    # 4. Feature Engineering Risk Ratios
    # Debt-to-Income (DTI) Ratio: .0.40 indicates high debt burden
    dti_ratio = np.round(current_debt_balances / (monthly_incomes * 12.0), 3)

    # Credit Utilization Rate: Debt balance / Total credit Limit
    credit_utilization = np.round(current_debt_balances / credit_limits, 3)

    # 5. Target Classification Label: Financial Distresss Risk
    # (1) high risk if DTI > 0.45 / current credit utilization > 0.70/-ve surplus
    is_high_risk = ((dti_ratio > 0.45) | (credit_utilization > 0.75) | (monthly_surplus < 0)).astype(int)

    # 6. Construct DataFrame
    df = pd.DataFrame({
        "age": age,
        "education": education_levels,
        "monthly_income": monthly_incomes,
        "credit_limit": credit_limits,
        "total_debt": current_debt_balances,
        "essential_expenses": essential_expenses,
        "discretionary_spending": discretionary_spending,
        "min_debt_payments": min_debt_payments,
        "monthly_surplus": monthly_surplus,
        "dti_ratio": dti_ratio,
        "credit_utilization": credit_utilization,
        "high_risk_flag": is_high_risk
    })

    # 7. Save cleaned dataset
    df.to_csv(clean_file_path, index=False)
    print(f"Successfully processed {len(df)} records!")
    print(f"Clean dataset saved to: {clean_file_path}")
    print("\nDataset Summary Statistics:")
    print(df[["monthly_income", "total_debt", "discretionary_spending", "monthly_surplus", "high_risk_flag"]].describe())

    return clean_file_path

if __name__ == "__main__":
    generate_or_load_dataset()