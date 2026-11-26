import os
import pandas as pd
import numpy as np
import joblib

from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier, RandomForestRegressor
from sklearn.metrics import classification_report, confusion_matrix, r2_score, mean_absolute_error

def train_and_evaluate_models():
    # 1. Load the cleaned dataset
    data_path = os.path.join(os.path.dirname(__file__), "..", "data", "clean_financial_data.csv")
    if not os.path.exists(data_path):
        raise FileNotFoundError(f"Clean dataset not found at: {data_path}. Run prepare_dataset.py first")

    df = pd.read_csv(data_path)
    print(f">>> Loaded {len(df)} financial records from {data_path}")

    # create directory for serialized model
    model_dir = os.path.join(os.path.dirname(__file__), "saved_models")
    os.makedirs(model_dir, exist_ok=True)

    # MODEL 1: RANDOM FOREST CLASSIFIER (FINANCIAL DISTRESS RISK)
    print("\n" + "=" * 70)
    print("      TRAINING MODEL 1: RANDOM FOREST RISK CLASSIFIER      ")
    print("=" * 70)

    feature_cols = ["age", "education", "monthly_income", "credit_limit", "total_debt"]
    X = df[feature_cols]
    y_class = df["high_risk_flag"]

    # 80% - training, 20% - testing split
    X_train, X_test, y_train, y_test = train_test_split( X, y_class, test_size =0.30, random_state=42, stratify=y_class)
    
    clf = RandomForestClassifier(
        n_estimators=100,
        max_depth=8,
        min_samples_split=5,
        class_weight="balanced",
        random_state=42
    )
    clf.fit(X_train, y_train)

    # Evaluate Classifier
    y_pred = clf.predict(X_test)
    print("\nClassification Report (Precision, Recall, F1-Score):")
    print(classification_report(y_test, y_pred, target_names=["Low risk (0)", "High Risk (1)"]))
    print("Confusion Matrix:")
    cm = confusion_matrix(y_test, y_pred)
    print(f" True Negatives: {cm[0][0]:<5} | False Positives: {cm[0][1]}")
    print(f" False Negatives: {cm[1][0]:<5} | True Positives: {cm[1][1]}")

    # Feature Importance 
    print("\nFeature Importance For Risk Prediction:")
    for feat, imp in sorted(zip(feature_cols, clf.feature_importances_), key=lambda x: x[1], reverse=True):
        print(f" -> {feat:<18}: {imp * 100: .2f}%")

    # Save Classifier
    clf_path = os.path.join(model_dir, "risk_classifier.joblib")
    joblib.dump(clf, clf_path)
    print(f"\nRandom Forest Classifier saved to: {clf_path}")

    # MODEL 2: RANDOM FOREST REGRESSOR (SPENDING PREDICTION)
    print("\n" + "=" * 70)
    print("      TRAINING MODEL 2: RANDOM FOREST SPENDING REGRESSOR   ")
    print("=" * 70)

    y_reg = df["discretionary_spending"]
    X_train_r, X_test_r, y_train_r, y_test_r = train_test_split( X, y_reg, test_size=0.30, random_state=42)

    reg = RandomForestRegressor(n_estimators=100, max_depth=8, random_state=42)
    reg.fit(X_train_r, y_train_r)

    # Evaluate Regressor
    y_pred_r = reg.predict(X_test_r)
    mae = mean_absolute_error(y_test_r, y_pred_r)
    r2 = r2_score(y_test_r, y_pred_r)

    print(f"\n[Regression Performance Metrics]:")
    print(f"  -> Mean Absolute Error (MAE): RM {mae:.2f}")
    print(f"  -> R² Score (Goodness of Fit): {r2 * 100:.2f}%")

        # Save Regressor
    reg_path = os.path.join(model_dir, "spending_regressor.joblib")
    joblib.dump(reg, reg_path)
    print(f"Random Forest Regressor saved to: {reg_path}")
    print("\n" + "=" * 70)
    print("🎉 All Models Successfully Trained, Evaluated, and Saved!")
    print("=" * 70)
if __name__ == "__main__":
    train_and_evaluate_models()