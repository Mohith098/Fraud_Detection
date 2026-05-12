CREATE OR REPLACE PIPE customers_pipe
AUTO_INGEST = TRUE
AS
COPY INTO raw_customers
FROM @fraud_s3_stage
PATTERN = '.*customers.*\\.csv'
FILE_FORMAT = fraud_csv_ff;

CREATE OR REPLACE PIPE merchants_pipe
AUTO_INGEST = TRUE
AS
COPY INTO raw_merchants
FROM @fraud_s3_stage
PATTERN = '.*merchants.*\\.csv'
FILE_FORMAT = fraud_csv_ff;

CREATE OR REPLACE PIPE transactions_pipe
AUTO_INGEST = TRUE
AS
COPY INTO raw_transactions
FROM @fraud_s3_stage
PATTERN = '.*transactions.*\\.csv'
FILE_FORMAT = fraud_csv_ff;

CREATE OR REPLACE PIPE historical_fraud_pipe
AUTO_INGEST = TRUE
AS
COPY INTO raw_historical_fraud_cases
FROM @fraud_s3_stage
PATTERN = '.*historical.*fraud.*\\.csv'
FILE_FORMAT = fraud_csv_ff;

