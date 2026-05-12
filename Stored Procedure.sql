CREATE OR REPLACE PROCEDURE FRAUD_DETECTION.DATASET.get_fraud_decision(txn_id STRING)
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
  v_pattern STRING DEFAULT 'NONE';
  v_decision STRING DEFAULT 'DISMISS';
  v_confidence NUMBER DEFAULT 0;
  v_justification STRING DEFAULT '';
  v_count NUMBER;
  v_risk_score NUMBER;
  v_amount NUMBER;
  v_ip_country STRING;
  v_mcc_code STRING;
  v_channel STRING;
  v_card_present BOOLEAN;
  v_customer_id STRING;
  v_home_country STRING;
  v_micro_txn_count NUMBER;
  v_new_device BOOLEAN;
  v_first_crypto BOOLEAN;
  v_is_round_amount BOOLEAN;
  v_has_travel_signal BOOLEAN;
  v_cross_border_count NUMBER;
BEGIN

  SELECT COUNT(*) INTO v_count
  FROM FRAUD_DETECTION.DATASET.TRIAGE_QUEUE
  WHERE TRANSACTION_ID = :txn_id;

  IF (v_count = 0) THEN
    RETURN OBJECT_CONSTRUCT(
      'transaction_id', :txn_id,
      'decision', 'NOT_FOUND',
      'confidence', 0,
      'pattern_matched', 'NONE',
      'justification', 'Transaction is not flagged for risk assessment'
    );
  END IF;

  SELECT RISK_SCORE, AMOUNT_USD, IP_COUNTRY, MCC_CODE, CHANNEL, CARD_PRESENT, CUSTOMER_ID
  INTO v_risk_score, v_amount, v_ip_country, v_mcc_code, v_channel, v_card_present, v_customer_id
  FROM FRAUD_DETECTION.DATASET.TRIAGE_QUEUE
  WHERE TRANSACTION_ID = :txn_id;

  LET v_txn_ts TIMESTAMP_NTZ := (SELECT TRANSACTION_TS FROM FRAUD_DETECTION.DATASET.TRIAGE_QUEUE WHERE TRANSACTION_ID = :txn_id);

  SELECT COUNT(*) INTO v_micro_txn_count
  FROM FRAUD_DETECTION.DATASET.TRIAGE_QUEUE
  WHERE CUSTOMER_ID = :v_customer_id
    AND AMOUNT_USD < 10
    AND MCC_CODE IN ('5815','5816','5967')
    AND TRANSACTION_TS >= DATEADD('MINUTE', -15, :v_txn_ts)
    AND TRANSACTION_TS <= :v_txn_ts;

  v_home_country := (
    SELECT t2.IP_COUNTRY
    FROM FRAUD_DETECTION.DATASET.TRANSACTIONS t2
    WHERE t2.CUSTOMER_ID = :v_customer_id
      AND t2.CARD_PRESENT = TRUE
    ORDER BY t2.TRANSACTION_TS DESC
    LIMIT 1
  );
  IF (v_home_country IS NULL) THEN
    v_home_country := (
      SELECT t2.IP_COUNTRY
      FROM FRAUD_DETECTION.DATASET.TRANSACTIONS t2
      WHERE t2.CUSTOMER_ID = :v_customer_id
      ORDER BY t2.TRANSACTION_TS ASC
      LIMIT 1
    );
  END IF;

  v_new_device := (
    SELECT CASE WHEN COUNT(*) = 0 THEN TRUE ELSE FALSE END
    FROM FRAUD_DETECTION.DATASET.TRANSACTIONS
    WHERE CUSTOMER_ID = :v_customer_id
      AND DEVICE_ID = (SELECT DEVICE_ID FROM FRAUD_DETECTION.DATASET.TRIAGE_QUEUE WHERE TRANSACTION_ID = :txn_id)
      AND TRANSACTION_TS < :v_txn_ts
  );

  v_first_crypto := (
    SELECT CASE WHEN COUNT(*) = 0 THEN TRUE ELSE FALSE END
    FROM FRAUD_DETECTION.DATASET.TRANSACTIONS
    WHERE CUSTOMER_ID = :v_customer_id
      AND MCC_CODE IN ('6051','4829')
      AND TRANSACTION_TS < :v_txn_ts
  );

  v_is_round_amount := (v_amount % 100 = 0 AND v_amount >= 500);

  v_has_travel_signal := (
    SELECT CASE WHEN COUNT(*) > 0 THEN TRUE ELSE FALSE END
    FROM FRAUD_DETECTION.DATASET.TRANSACTIONS
    WHERE CUSTOMER_ID = :v_customer_id
      AND MCC_CODE IN ('3000','3001','3002','3003','3299','4511','7011','7012')
      AND TRANSACTION_TS >= DATEADD('DAY', -14, :v_txn_ts)
      AND TRANSACTION_TS < :v_txn_ts
  );

  v_cross_border_count := (
    SELECT COUNT(*)
    FROM FRAUD_DETECTION.DATASET.TRANSACTIONS
    WHERE CUSTOMER_ID = :v_customer_id
      AND IP_COUNTRY != :v_home_country
      AND TRANSACTION_TS >= DATEADD('MONTH', -12, :v_txn_ts)
  );

  IF (v_micro_txn_count >= 3) THEN
    v_pattern := 'P-001';
    v_confidence := LEAST(95, 70 + (v_micro_txn_count * 5) + CASE WHEN v_ip_country != NVL(v_home_country, v_ip_country) THEN 10 ELSE 0 END);
    v_justification := v_micro_txn_count::STRING || ' micro-transactions (<$10) at digital merchants (MCC ' || v_mcc_code || ') within 15-min window from ' || v_ip_country;

  ELSEIF (v_home_country IS NOT NULL AND v_ip_country != v_home_country AND NOT v_has_travel_signal) THEN
    v_pattern := 'P-002';
    v_confidence := LEAST(96, 60 + CASE WHEN v_amount > 1000 THEN 20 WHEN v_amount > 500 THEN 10 ELSE 5 END
                                   + CASE WHEN v_mcc_code = '5944' THEN 10 ELSE 0 END
                                   + CASE WHEN v_card_present = FALSE THEN 5 ELSE 0 END
                                   + (v_risk_score / 10));
    v_justification := 'Transaction from ' || v_ip_country || ' while home country is ' || v_home_country || '. No travel signal in prior 14 days. Amount $' || v_amount::STRING;

  ELSEIF (v_new_device AND v_amount > 500 AND v_channel = 'ONLINE') THEN
    v_pattern := 'P-003';
    v_confidence := LEAST(94, 55 + CASE WHEN v_amount > 2000 THEN 25 WHEN v_amount > 1000 THEN 15 ELSE 10 END
                                   + CASE WHEN v_mcc_code IN ('5944','5732','6051') THEN 10 ELSE 0 END
                                   + (v_risk_score / 10));
    v_justification := 'New device used for $' || v_amount::STRING || ' online purchase at MCC ' || v_mcc_code || '. No prior history with this device.';

  ELSEIF (v_mcc_code IN ('6051','4829') AND v_first_crypto AND v_is_round_amount) THEN
    v_pattern := 'P-004';
    v_confidence := LEAST(88, 50 + CASE WHEN v_amount >= 5000 THEN 25 WHEN v_amount >= 2000 THEN 20 ELSE 10 END
                                   + CASE WHEN v_first_crypto THEN 10 ELSE 0 END
                                   + (v_risk_score / 10));
    v_justification := 'First-ever crypto/transfer transaction for $' || v_amount::STRING || ' (round amount) at MCC ' || v_mcc_code || '. Possible scam victim.';

  ELSEIF (v_home_country IS NOT NULL AND v_ip_country != v_home_country AND v_has_travel_signal AND v_cross_border_count >= 3) THEN
    v_pattern := 'P-005';
    v_confidence := LEAST(90, 70 + CASE WHEN v_cross_border_count >= 5 THEN 15 ELSE 5 END);
    v_justification := 'Frequent traveler with ' || v_cross_border_count::STRING || ' cross-border txns in 12 months and recent travel signal. Likely legitimate.';

  ELSE
    v_pattern := 'NONE';
    v_confidence := v_risk_score;
    v_justification := 'Risk score ' || v_risk_score::STRING || ' from ' || v_ip_country || '. Amount $' || v_amount::STRING || ' at MCC ' || v_mcc_code || '. No specific fraud pattern matched.';
  END IF;

  IF (v_confidence >= 90) THEN
    v_decision := 'AUTO_BLOCK';
  ELSEIF (v_confidence >= 60) THEN
    v_decision := 'ESCALATE';
  ELSE
    v_decision := 'DISMISS';
  END IF;

  IF (v_pattern = 'P-005') THEN
    v_decision := 'DISMISS';
  END IF;

  RETURN OBJECT_CONSTRUCT(
    'transaction_id', :txn_id,
    'decision', v_decision,
    'confidence', v_confidence,
    'pattern_matched', v_pattern,
    'justification', v_justification
  );

END;
$$;



