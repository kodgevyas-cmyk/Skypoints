USE DATABASE DEMO;
USE SCHEMA SKYPOINTS;

-- Only files not yet processed.
CREATE OR REPLACE TEMPORARY TABLE BATCH AS
WITH typed AS (
  SELECT r.*,
    TRY_TO_DATE(REGEXP_SUBSTR(r.file_name, '[0-9]{8}'), 'YYYYMMDD') AS file_dt,
    IFF(REGEXP_LIKE(r.enrollment_date,'[0-9]{8}'), TRY_TO_DATE(r.enrollment_date,'YYYYMMDD'), NULL) AS enroll_dt,
    IFF(REGEXP_LIKE(r.last_flight_date,'[0-9]{8}'), TRY_TO_DATE(r.last_flight_date,'YYYYMMDD'), NULL) AS flight_dt,
    IFF(REGEXP_LIKE(r.dob,'[0-9]{7,8}'), TRY_TO_DATE(LPAD(r.dob,8,'0'),'MMDDYYYY'), NULL) AS dob_dt,
    c.country_code
  FROM RAW_MEMBER r
  LEFT JOIN REF_COUNTRY c ON c.source_code = UPPER(r.country)
  WHERE r.record_type = 'D'
    AND r.file_name NOT IN (SELECT file_name FROM STG_MEMBER
                            UNION SELECT file_name FROM REJECT_MEMBER)
)
SELECT *,
  NULLIF(ARRAY_TO_STRING(ARRAY_CONSTRUCT_COMPACT(
    IFF(member_name IS NULL, 'missing member_name', NULL),
    IFF(member_id IS NULL, 'missing member_id', NULL),
    IFF(LENGTH(member_id) > 18 OR NOT REGEXP_LIKE(member_id,'[0-9]+'), 'invalid member_id', NULL),
    IFF(enroll_dt IS NULL, 'missing or invalid enrollment_date', NULL),
    IFF(last_flight_date IS NOT NULL AND flight_dt IS NULL, 'invalid last_flight_date', NULL),
    IFF(dob IS NOT NULL AND dob_dt IS NULL, 'invalid dob', NULL),
    IFF(country_code IS NULL, 'missing or unknown country', NULL),
    IFF(file_dt IS NULL, 'no date in file name', NULL),
    IFF(enroll_dt > file_dt OR flight_dt > file_dt OR dob_dt > file_dt, 'date after file date', NULL),
    IFF(dob_dt < '1900-01-01', 'dob before 1900', NULL),
    IFF(LENGTH(member_name) > 255 OR LENGTH(agent_name) > 255, 'name too long', NULL),
    IFF(LENGTH(tier_code) > 5 OR LENGTH(state) > 5 OR LENGTH(post_code) > 5, 'field too long', NULL),
    IFF(is_active NOT IN ('A','I'), 'invalid is_active', NULL)
  ), '; '), '') AS reason
FROM typed;

BEGIN;

INSERT INTO REJECT_MEMBER (file_name, row_num, reason, record)
SELECT file_name, row_num, reason,
       OBJECT_CONSTRUCT('member_id', member_id, 'member_name', member_name, 'country', country,
                        'enrollment_date', enrollment_date, 'last_flight_date', last_flight_date, 'dob', dob)
FROM BATCH WHERE reason IS NOT NULL;

INSERT INTO STG_MEMBER
SELECT member_name, member_id, enroll_dt, flight_dt, tier_code, agent_name, state,
       country_code, post_code, dob_dt, is_active,
       DATEDIFF(year, dob_dt, CURRENT_DATE())
         - IFF(DATEADD(year, DATEDIFF(year, dob_dt, CURRENT_DATE()), dob_dt) > CURRENT_DATE(), 1, 0),
       DATEDIFF(day, flight_dt, CURRENT_DATE()) > 90,
       file_dt, file_name, row_num, loaded_at
FROM BATCH WHERE reason IS NULL;

COMMIT;
