CREATE DATABASE IF NOT EXISTS fraud_detection

USE DATABASE fraud_detection;
CREATE SCHEMA IF NOT EXISTS dataset;

USE SCHEMA dataset;

CREATE OR REPLACE FILE FORMAT fraud_csv_ff
TYPE = CSV
SKIP_HEADER = 1
FIELD_OPTIONALLY_ENCLOSED_BY = '"'
TRIM_SPACE = TRUE
ERROR_ON_COLUMN_COUNT_MISMATCH = FALSE;

create or replace storage integration fraud_s3_int
type = external_stage
storage_provider = S3
enabled = TRUE
storage_aws_role_arn = 'arn:aws:iam::777311273477:role/Fraud_Detection'
storage_allowed_locations = ('s3://sprint-data-s3/')
comment = 'No Comments'

DESCRIBE INTEGRATION fraud_s3_int;

CREATE OR REPLACE STAGE fraud_s3_stage
URL = 's3://sprint-data-s3/Data/'
STORAGE_INTEGRATION = fraud_s3_int
FILE_FORMAT = fraud_csv_ff;

LIST @fraud_s3_stage;