

  CREATE OR REPLACE VIEW customers AS
  SELECT
    customer_id,
    full_name,
    email,
    phone,
    TO_DATE(date_of_birth) AS date_of_birth,
    home_city,
    home_country,
    TO_DATE(account_open_date) AS account_open_date,
    TO_NUMBER(avg_monthly_spend_usd) AS avg_monthly_spend_usd,
    customer_tier,
    kyc_status,
    risk_tier
  FROM raw_customers;

  CREATE OR REPLACE VIEW merchants AS
  SELECT
    merchant_id,
    merchant_name,
    merchant_category,
    mcc_code,
    city,
    country,
    TO_DATE(registered_date) AS registered_date,
    TO_NUMBER(chargeback_rate_pct) AS chargeback_rate_pct,
    merchant_risk_rating,
    IFF(is_high_risk_category = 'TRUE', TRUE, FALSE) AS is_high_risk_category
  FROM raw_merchants;

  CREATE OR REPLACE VIEW transactions AS
  SELECT
    transaction_id,
    customer_id,
    merchant_id,
    TO_NUMBER(amount_usd) AS amount_usd,
    currency,
    TO_TIMESTAMP_NTZ(transaction_ts) AS transaction_ts,
    channel,
    IFF(card_present = 'TRUE', TRUE, FALSE) AS card_present,
    device_id,
    ip_address,
    ip_country,
    mcc_code,
    authorization_status,
    TO_NUMBER(risk_score) AS risk_score,
    initial_decision
  FROM raw_transactions;

  CREATE OR REPLACE VIEW historical_fraud_cases AS
  SELECT
    case_id,
    customer_id,
    fraud_type,
    TO_TIMESTAMP_NTZ(first_fraud_txn_ts) AS first_fraud_txn_ts,
    TO_TIMESTAMP_NTZ(detected_at_ts) AS detected_at_ts,
    TO_NUMBER(total_loss_usd) AS total_loss_usd,
    TO_NUMBER(num_fraudulent_txns) AS num_fraudulent_txns,
    resolution,
    root_cause_summary
  FROM raw_historical_fraud_cases;
