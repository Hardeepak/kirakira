import time
import tracemalloc
import random
from linear_programming import optimize_allocation_lp
from greedy_heuristics import optimize_allocation_avalanche, optimize_allocation_snowball
from genetic_algorithm import optimize_allocation_ga

def generate_mock_loans(n : int) -> list:
    """Generates n mock loans with varying balances and interest rates."""
    loan_types = ["PTPTN", "Car Loan", "Credit Card", "Personal Loan", "Educational Loan"]
    loans = []
    for i in range(n):
        loans.append({
            "id": f"loan_{i+1}",
            "loan_type": random.choice(loan_types),
            "principal_amount": round(random.uniform(1000.0, 40000.0), 2),
            "interest_rate": round(random.uniform(1.0, 20.0), 2)
        })
    return loans

def calculate_interest_saved(allocation: dict, loans: list) -> float:
    """Calculates total annual interest saved by an allocation plan."""
    loan_map = {l['id']: l for l in loans}
    total_saved = 0.0
    for lid, amt in allocation.items():
        if lid in loan_map:
            total_saved += (amt * loan_map[lid]['interest_rate'] / 100.0)
    return round(total_saved, 2)

def benchmark_algorithm(func, surplus_cash, loans, runs=5):
    """Measures execution time (ms), peak memory (KB), and interest saved."""
    #warm up run
    func(surplus_cash, loans)

    # 1. Measure memory
    tracemalloc.start()
    func(surplus_cash, loans)
    _, peak_bytes = tracemalloc.get_traced_memory()
    tracemalloc.stop()
    peak_kb = round(peak_bytes / 1024.0, 2)

    # 2. Measure Execution Time (ave over multiple runs)
    times = []
    for _ in range(runs):
        start = time.perf_counter()
        alloc = func(surplus_cash, loans)
        end = time.perf_counter()
        times.append((end - start) * 1000.0) # convert to ms

    avg_time_ms = round(sum(times) / len(times), 3)
    interest_saved = calculate_interest_saved(alloc, loans)

    return {
        "interest_saved": interest_saved,
        "avg_time_ms": avg_time_ms,
        "peak_kb": peak_kb,
        "allocation": alloc
    }

def run_comparative_experiment():
    print("=" * 70)
    print("      KIRAKIRA AI ENGINE: 6-METRIC COMPARATIVE EVALUATION EXPERIMENT      ")
    print("=" * 70)

    surplus_money = 1000.0

    # Test Scenarios
    scenarios = [
        ("Typical Youth Scenario (N=3 Loans)", [
            {"id": "ptptn_123", "loan_type": "PTPTN", "principal_amount": 20000.0, "interest_rate": 1.0},
            {"id": "car_456", "loan_type": "Car Loan", "principal_amount": 35000.0, "interest_rate": 3.5},
            {"id": "credit_789", "loan_type": "Credit Card", "principal_amount": 2500.0, "interest_rate": 18.0}
        ]),
        ("Multi-Debt Portfolio (N=10 Loans)", generate_mock_loans(10)),
        ("Scalability Stress-Test (N=50 Loans)", generate_mock_loans(50))
    ]
    algorithms = [
        ("Linear Programming (SciPy)", optimize_allocation_lp, "High (Exact Math)"),
        ("Genetic Algorithm (Evolutionary)", optimize_allocation_ga, "Low (Black-box)"),
        ("Greedy Avalanche (Benchmark)", optimize_allocation_avalanche, "Very High (Rule-based)"),
        ("Greedy Snowball (Psychological)", optimize_allocation_snowball, "Very High (Rule-based)")
    ]
    for title, loans in scenarios:
        print(f"\n>>> SCENARIO: {title} | Available Surplus: RM {surplus_money:.2f}")
        print("-" * 70)
        print(f"{'Algorithm':<32} | {'Saved (RM)':<10} | {'Time (ms)':<10} | {'RAM (KB)':<10} | {'Interpretability'}")
        print("-" * 70)
        for name, fn, interpretability in algorithms:
            results = benchmark_algorithm(fn, surplus_money, loans)
            print(f"{name:<32} | RM {results['interest_saved']:<7} | {results['avg_time_ms']:<8} ms | {results['peak_kb']:<8} KB | {interpretability}")
        print("-" * 70)
if __name__ == "__main__":
    run_comparative_experiment()