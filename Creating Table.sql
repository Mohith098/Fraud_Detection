USE DATABASE fraud_detection;

use schema dataset;


CREATE OR REPLACE TABLE raw_customers (
  customer_id STRING,
  full_name STRING,
  email STRING,
  phone STRING,
  date_of_birth STRING,
  home_city STRING,
  home_country STRING,
  account_open_date STRING,
  avg_monthly_spend_usd STRING,
  customer_tier STRING,
  kyc_status STRING,
  risk_tier STRING
);

CREATE OR REPLACE TABLE raw_merchants (
  merchant_id STRING,
  merchant_name STRING,
  merchant_category STRING,
  mcc_code STRING,
  city STRING,
  country STRING,
  registered_date STRING,
  chargeback_rate_pct STRING,
  merchant_risk_rating STRING,
  is_high_risk_category STRING
);

CREATE OR REPLACE TABLE raw_transactions (
  transaction_id STRING,
  customer_id STRING,
  merchant_id STRING,
  amount_usd STRING,
  currency STRING,
  transaction_ts STRING,
  channel STRING,
  card_present STRING,
  device_id STRING,
  ip_address STRING,
  ip_country STRING,
  mcc_code STRING,
  authorization_status STRING,
  risk_score STRING,
  initial_decision STRING
);

CREATE OR REPLACE TABLE raw_historical_fraud_cases (
  case_id STRING,
  customer_id STRING,
  fraud_type STRING,
  first_fraud_txn_ts STRING,
  detected_at_ts STRING,
  total_loss_usd STRING,
  num_fraudulent_txns STRING,
  resolution STRING,
  root_cause_summary STRING
);



