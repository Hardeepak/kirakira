from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

# Initialize FastAPI app
app = FastAPI(
    title="KiraKira API",
    description="Backend API for the KiraKira Financial Optimization App",
    version="1.0.0"
)

# Configure CORS (Cross-Origin Resource Sharing) to allow requests from the frontend
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Adjust this to your frontend's origin in production
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

from routers import users , incomes, expenses, loans, ai
app.include_router(users.router, prefix="/api/users", tags=["Users"])
app.include_router(incomes.router, prefix="/api/incomes", tags=["Incomes"])
app.include_router(expenses.router, prefix="/api/expenses", tags=["Expenses"])
app.include_router(loans.router, prefix="/api/loans", tags=["Loans"])  
app.include_router(ai.router, prefix="/api/ai", tags=["AI Optimization"])  # Include the AI optimization router

@app.get("/")
def read_root():
    return {"message": "Welcome to the KiraKira API!"}