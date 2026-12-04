USE DATABASE DEMO;
USE SCHEMA SKYPOINTS;
-- Upload first (SnowSQL):  PUT file://data/members_20240115.txt @LANDING/members/;
--                          PUT file://data/redemptions_20240115.json @LANDING/redemptions/;
-- COPY skips files it has already loaded, so re-running is safe.
-- Rows start with '|', so $1 is empty and $2 is the record type.
COPY INTO RAW_MEMBER FROM (
  SELECT $2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,
         METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, CURRENT_TIMESTAMP()::TIMESTAMP_NTZ
  FROM @LANDING/members/
) FILE_FORMAT = (FORMAT_NAME = 'FF_MEMBER') ON_ERROR = 'ABORT_STATEMENT';

COPY INTO RAW_REDEMPTION FROM (
  SELECT $1, METADATA$FILENAME, CURRENT_TIMESTAMP()::TIMESTAMP_NTZ FROM @LANDING/redemptions/
) FILE_FORMAT = (FORMAT_NAME = 'FF_JSON') ON_ERROR = 'ABORT_STATEMENT';
