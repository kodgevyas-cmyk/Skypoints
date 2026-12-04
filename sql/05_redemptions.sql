USE DATABASE DEMO;
USE SCHEMA SKYPOINTS;
MERGE INTO REDEMPTION t USING (
  SELECT f.value:txn_id::STRING AS txn_id,
         r.payload:member_id::STRING AS member_id,
         TRY_TO_DATE(f.value:txn_date::STRING,'YYYYMMDD') AS txn_date,
         TRY_TO_DATE(r.payload:feed_date::STRING,'YYYYMMDD') AS feed_date,
         f.value:partner::STRING AS partner,
         TRY_TO_NUMBER(f.value:miles_redeemed::STRING) AS miles_redeemed,
         UPPER(f.value:status::STRING) AS status
  FROM RAW_REDEMPTION r, LATERAL FLATTEN(input => r.payload:redemptions) f
  WHERE txn_id IS NOT NULL AND member_id IS NOT NULL
    AND txn_date IS NOT NULL AND feed_date IS NOT NULL AND miles_redeemed > 0
  QUALIFY ROW_NUMBER() OVER (PARTITION BY txn_id ORDER BY feed_date DESC, r.loaded_at DESC) = 1
) s ON t.txn_id = s.txn_id
WHEN MATCHED AND s.feed_date >= t.feed_date THEN UPDATE ALL BY NAME
WHEN NOT MATCHED THEN INSERT ALL BY NAME;

-- Join: LEFT JOIN keeps transactions whose member has not arrived yet.
CREATE OR REPLACE VIEW V_MEMBER_REDEMPTION AS
SELECT r.*, m.member_name, m.country, m.tier_code, m.member_id IS NULL AS is_orphan
FROM REDEMPTION r
LEFT JOIN MEMBER_CURRENT m ON m.member_id = r.member_id;
