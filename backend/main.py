import os
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from routers import users, incomes, expenses, loans, ai

app = FastAPI(
    title="KiraKira API",
    description="Backend API for the KiraKira Financial Optimization App",
    version="1.0.0",
)

# Read explicit origins from env; disable credentials if wildcard is used (per CORS spec)
_raw_origins = os.environ.get("ALLOWED_ORIGINS", "*")
allowed_origins = [o.strip() for o in _raw_origins.split(",") if o.strip()]

app.add_middleware(
    CORSMiddleware,
    allow_origins=allowed_origins,
    allow_credentials="*" not in allowed_origins,
    allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)


@app.middleware("http")
async def add_security_headers(request: Request, call_next):
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
    if request.url.scheme == "https" or request.headers.get("x-forwarded-proto") == "https":
        response.headers["Strict-Transport-Security"] = "max-age=31536000"
    return response


app.include_router(users.router, prefix="/api/users", tags=["Users"])
app.include_router(incomes.router, prefix="/api/incomes", tags=["Incomes"])
app.include_router(expenses.router, prefix="/api/expenses", tags=["Expenses"])
app.include_router(loans.router, prefix="/api/loans", tags=["Loans"])
app.include_router(ai.router, prefix="/api/ai", tags=["AI Optimization"])


@app.get("/")
def read_root():
    return {"message": "Welcome to the KiraKira API!"}
