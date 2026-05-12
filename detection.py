import streamlit as st
import pandas as pd
import os
import json
from snowflake.snowpark import Session

# -----------------------------
# Snowflake Connection
# -----------------------------
conn = {
    "account": "XDZYNCP-VI12805",
    "user": "MOHITHGOWDAV",
    "password": os.getenv("SNOWFLAKE_PASSWORD"),
    "role": "ACCOUNTADMIN",
    "warehouse": "COMPUTE_WH",
    "database": "FRAUD_DETECTION",
    "schema": "DATASET"
}

session = Session.builder.configs(conn).create()

# -----------------------------
# Page Setup
# -----------------------------
st.set_page_config(
    page_title="Fraud Decision System",
    page_icon="🚨",
    layout="centered"
)

st.title("🚨 Fraud Decision System")
st.caption("Policy‑driven fraud triage built on Snowflake")

st.divider()

# -----------------------------
# Customer Lookup
# -----------------------------
st.subheader("🔍 Customer Lookup")

customer_input = st.text_input(
    "Enter Customer ID or Customer Name",
    placeholder="Example: CUST123 or John"
)

if customer_input:
    customer_df = session.sql(f"""
        SELECT customer_id, full_name, customer_tier, home_country
        FROM customers
        WHERE customer_id = '{customer_input}'
           OR LOWER(full_name) LIKE LOWER('%{customer_input}%')
        LIMIT 1
    """).to_pandas()

    if customer_df.empty:
        st.warning("❌ No customer found")
    else:
        customer = customer_df.iloc[0]

        st.success("✅ Customer Found")

        c1, c2, c3 = st.columns(3)
        c1.metric("Customer", customer["FULL_NAME"])
        c2.metric("Tier", customer["CUSTOMER_TIER"])
        c3.metric("Home Country", customer["HOME_COUNTRY"])

        st.divider()

        # -----------------------------
        # Transactions
        # -----------------------------
        st.subheader("💳 Customer Transactions")

        txn_df = session.sql(f"""
            SELECT
                transaction_id,
                transaction_ts,
                amount_usd,
                risk_score
            FROM transactions
            WHERE customer_id = '{customer["CUSTOMER_ID"]}'
            ORDER BY transaction_ts DESC
        """).to_pandas()

        if txn_df.empty:
            st.warning("No transactions found for this customer.")
        else:
            st.dataframe(txn_df, use_container_width=True, hide_index=True)

            selected_txn = st.selectbox(
                "Select a Transaction to Analyze",
                txn_df["TRANSACTION_ID"]
            )

            # -----------------------------
            # Fraud Decision
            # -----------------------------
            if st.button("🚦 Get Fraud Decision", type="primary"):
                with st.spinner("Analyzing transaction…"):
                    result = session.sql(
                        f"CALL get_fraud_decision('{selected_txn}')"
                    ).collect()

                # Snowflake may return VARIANT as string or dict
                raw_decision = result[0][0]
                if isinstance(raw_decision, str):
                    decision = json.loads(raw_decision)
                else:
                    decision = raw_decision

                st.divider()
                st.subheader("📌 Fraud Decision Result")

                decision_color = {
                    "AUTO_BLOCK": "🔴",
                    "ESCALATE": "🟠",
                    "DISMISS": "🟢"
                }.get(decision.get("decision"), "⚪")

                d1, d2, d3 = st.columns(3)
                d1.metric("Decision", f'{decision_color} {decision.get("decision")}')
                d2.metric("Confidence", f'{decision.get("confidence")} %')
                d3.metric("Pattern", decision.get("pattern_matched"))

                with st.expander("📖 Why this decision was made"):
                    st.write(decision.get("justification"))

                with st.expander("🧾 Raw JSON Output"):
                    st.json(decision)
