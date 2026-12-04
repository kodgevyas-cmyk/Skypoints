USE DATABASE DEMO;
USE SCHEMA SKYPOINTS;

-- Latest record wins. Recomputed from members in unapplied batches only; MERGE is idempotent.
MERGE INTO MEMBER_CURRENT t USING (
  SELECT * FROM STG_MEMBER
  WHERE loaded_at > (SELECT COALESCE(MAX(loaded_at), '1900-01-01') FROM MEMBER_CURRENT)
  QUALIFY ROW_NUMBER() OVER (PARTITION BY member_id
    ORDER BY file_date DESC, last_flight_date DESC NULLS LAST, loaded_at DESC, row_num DESC) = 1
) s ON t.member_id = s.member_id
WHEN MATCHED AND (s.file_date > t.file_date
     OR (s.file_date = t.file_date
         AND COALESCE(s.last_flight_date,'1900-01-01') >= COALESCE(t.last_flight_date,'1900-01-01')))
  THEN UPDATE ALL BY NAME
WHEN NOT MATCHED THEN INSERT ALL BY NAME;

-- Sync every country table. New country: add it to REF_COUNTRY and re-run.
EXECUTE IMMEDIATE $$
DECLARE
  countries CURSOR FOR SELECT DISTINCT country_code FROM REF_COUNTRY;
BEGIN
  FOR c IN countries DO
    LET code STRING := c.country_code;
    LET tbl STRING := 'TABLE_' || code;
    EXECUTE IMMEDIATE 'CREATE TABLE IF NOT EXISTS ' || tbl || ' LIKE STG_MEMBER';
    BEGIN TRANSACTION;
    -- Full rewrite per country: simple and correct. See README for the incremental path.
    EXECUTE IMMEDIATE 'INSERT OVERWRITE INTO ' || tbl ||
      ' SELECT * FROM MEMBER_CURRENT WHERE country = ''' || code || '''';
    COMMIT;
  END FOR;
END;
$$;

CREATE OR REPLACE VIEW V_MEMBER_PROFILE AS
SELECT * EXCLUDE (age, stale_member),
  DATEDIFF(year, dob, CURRENT_DATE())
    - IFF(DATEADD(year, DATEDIFF(year, dob, CURRENT_DATE()), dob) > CURRENT_DATE(), 1, 0) AS age,
  DATEDIFF(day, last_flight_date, CURRENT_DATE()) > 90 AS stale_member
FROM MEMBER_CURRENT;
