USE DATABASE DEMO;
USE SCHEMA SKYPOINTS;
-- Each row is one check; failures = 0 means pass.
SELECT 'mandatory fields null' AS check_name, COUNT(*) AS failures FROM STG_MEMBER
  WHERE member_id IS NULL OR member_name IS NULL OR enrollment_date IS NULL
UNION ALL SELECT 'duplicate member_id in current', COUNT(*) FROM
  (SELECT member_id FROM MEMBER_CURRENT GROUP BY 1 HAVING COUNT(*) > 1)
UNION ALL SELECT 'duplicate txn_id', COUNT(*) FROM
  (SELECT txn_id FROM REDEMPTION GROUP BY 1 HAVING COUNT(*) > 1)
UNION ALL SELECT 'same member twice in one file', COUNT(*) FROM
  (SELECT file_name, member_id FROM STG_MEMBER GROUP BY 1,2 HAVING COUNT(*) > 1)
UNION ALL SELECT 'flight before enrollment (warn)', COUNT(*) FROM STG_MEMBER
  WHERE last_flight_date < enrollment_date
UNION ALL SELECT 'blank agent_name (warn)', COUNT(*) FROM STG_MEMBER WHERE agent_name IS NULL
UNION ALL SELECT 'unexpected tier (warn)', COUNT(*) FROM STG_MEMBER
  WHERE tier_code NOT IN ('SLV','GLD','PLT')
UNION ALL SELECT 'rejected rows', COUNT(*) FROM REJECT_MEMBER
UNION ALL SELECT 'orphan redemptions', COUNT(*) FROM V_MEMBER_REDEMPTION WHERE is_orphan
UNION ALL SELECT 'invalid redemption elements', COUNT(*) FROM RAW_REDEMPTION r,
  LATERAL FLATTEN(input => r.payload:redemptions, outer => TRUE) f
  WHERE r.payload:member_id IS NULL OR f.value:txn_id IS NULL
     OR TRY_TO_DATE(f.value:txn_date::STRING,'YYYYMMDD') IS NULL
     OR COALESCE(TRY_TO_NUMBER(f.value:miles_redeemed::STRING),0) <= 0
UNION ALL SELECT 'country table total differs from current', ABS(
  (SELECT COUNT(*) FROM MEMBER_CURRENT) -
  ((SELECT COUNT(*) FROM TABLE_IND) + (SELECT COUNT(*) FROM TABLE_USA) + (SELECT COUNT(*) FROM TABLE_PHL)
   + (SELECT COUNT(*) FROM TABLE_CAN) + (SELECT COUNT(*) FROM TABLE_AUS)));
