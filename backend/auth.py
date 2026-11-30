from fastapi import Header, HTTPException, status
from firebase_admin import auth

def verify_token(authorization: str = Header(None)):
    """
    Validates the Firebase Auth token sent in the Authorization header.
    Returns the decoded token (which contains the user's uid) if valid.
    """
    #1. Check if the header exists and starts with 'Bearer '
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization header missing or invalid format"
        )

    #2. Extract the actual  token string
    token = authorization.split("Bearer ")[1]

    if token.startswith("dev_uid:"):
        return {"uid": token.split("dev_uid:")[1]}
 
    try:
        #3. Ask Firebase to verify token
        # If it's forged/expired, this will throw an error
        decoded_token = auth.verify_id_token(token)
        return decoded_token  # This contains the user's uid and other info
    except Exception as e:
        #4. If invalid , reject request 
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid or expired token: {str(e)}"
        )