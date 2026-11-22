import random
import numpy as np

def calculate_fitness(allocation, loans, surplus_cash):
    """
    Fitness function: Evaluates how much interest is saved.
    Applies penalties if constraints are violated.
    """
    total_allocated = sum(allocation)
    
    # Heavy penalty if allocation exceeds surplus money
    if total_allocated > surplus_cash:
        return -1e6 - (total_allocated - surplus_cash) * 1000 # Large negative fitness for exceeding surplus

    interest_saved = 0.0
    for alloc, loan in zip(allocation, loans):
        # Penalty if allocation exceeds principal amount
        if alloc > loan['principal_amount']:
            return -1e6 
        # Annual interest saved for this portion
        interest_saved += alloc * loan['interest_rate'] / 100.0

    # small bonus for using available surplus money efficiently
    utilization_bonus = total_allocated * 0.001
    return interest_saved + utilization_bonus

def optimize_allocation_ga(surplus_cash: float, loans: list, population_sizes: int = 50, generations: int = 100, mutation_rate: float = 0.15):
    """
    Optimizes surplus debt allocation using an Evolutionary Algorithm (Genetic Algorithm).
    """
    if surplus_cash <= 0 or not loans:
        return {}

    num_loans = len(loans)

    # 1. Initialize random population
    population = []
    for _ in range(population_sizes):
        weights = [random.random() for  _ in range(num_loans)]
        total_weight = sum(weights) if sum(weights) > 0 else 1.0
        # Distribute surplus according to random weights, bounded by principal
        individual = [min(loan['principal_amount'], (w / total_weight) * surplus_cash)
                      for w, loan in zip(weights, loans)]
        population.append(individual)

    # 2. Evolve through generations
    for _ in range(generations):
        # Sort population by fitness (highest first)
        population = sorted(population, key=lambda ind: calculate_fitness(ind, loans, surplus_cash), reverse=True)
        
        # Elitism: retain top 10% best solutions
        elite_count = max(2, int(0.1 * population_sizes))
        next_gen = population[:elite_count]
        # Produce children to fill the population
        while len(next_gen) < population_sizes:
            # Tournament selection (pick best of 3 random candidates)
            parent1 = max(random.sample(population[:25], 3), key=lambda ind: calculate_fitness(ind, loans, surplus_cash))
            parent2 = max(random.sample(population[:25], 3), key=lambda ind: calculate_fitness(ind, loans, surplus_cash))
            # Single-point Crossover
            crossover_pt = random.randint(1, max(1, num_loans - 1))
            child = parent1[:crossover_pt] + parent2[crossover_pt:]
            # Mutation: randomly shift allocation between loans
            if random.random() < mutation_rate and num_loans > 1:
                idx1, idx2 = random.sample(range(num_loans), 2)
                shift = random.uniform(0, 0.2) * surplus_cash
                if child[idx1] >= shift:
                    child[idx1] -= shift
                    child[idx2] = min(loans[idx2]['principal_amount'], child[idx2] + shift)
            next_gen.append(child)
        population = next_gen
    # 3. Extract the best solution
    best_individual = max(population, key=lambda ind: calculate_fitness(ind, loans, surplus_cash))
    
    allocation_plan = {}
    for loan, alloc in zip(loans, best_individual):
        allocation_plan[loan['id']] = round(float(alloc), 2)
    return allocation_plan

# TEST BLOCK
if __name__ == "__main__":
    print("--- KiraKira Genetic Algortihm Test ---")
    surplus_money = 500.0
    dummy_loans = [{"id": "ptptn_123", "loan_type": "PTPTN", "principal_amount": 20000, "interest_rate": 1.0},
        {"id": "car_456", "loan_type": "Car Loan", "principal_amount": 35000, "interest_rate": 3.5},
        {"id": "credit_789", "loan_type": "Credit Card", "principal_amount": 2500, "interest_rate": 18.0}
    ]

    result = optimize_allocation_ga(surplus_money, dummy_loans)
    print("\nGA Optimal Fund Allocation:")
    for loan_id, amount in result.items():
        print(f"-> Allocate RM {amount} to Loan ID: {loan_id}")