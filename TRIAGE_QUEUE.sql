CREATE OR REPLACE VIEW triage_queue AS
SELECT
    t.transaction_id,
    t.transaction_ts,
    t.customer_id,
    t.merchant_id,
    t.amount_usd,
    t.currency,
    t.channel,
    t.card_present,
    t.device_id,
    t.ip_country,
    t.mcc_code,
    t.authorization_status,
    t.risk_score,
    t.initial_decision,

    c.full_name,
    c.customer_tier,
    c.home_country,
    c.avg_monthly_spend_usd,
    c.account_open_date,

    m.merchant_name,
    m.merchant_category,
    m.country            AS merchant_country,
    m.merchant_risk_rating,
    m.is_high_risk_category
FROM transactions t
JOIN customers c
  ON t.customer_id = c.customer_id
JOIN merchants m
  ON t.merchant_id = m.merchant_id
WHERE t.initial_decision = 'REVIEW'
  AND t.risk_score >= 70;

  SELECT
  transaction_id,
  risk_score,
  merchant_name,
  merchant_country,
  customer_tier
FROM triage_queue
ORDER BY transaction_ts;