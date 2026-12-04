USE DATABASE DEMO;
USE SCHEMA SKYPOINTS;
-- Run once, then run 03 and 04. Expect: Ravi moves IND to USA, 3 rows rejected.
INSERT INTO RAW_MEMBER
SELECT column1, column2, column3, column4, column5, column6, column7,
       column8, column9, column10, column11, NULL,
       'members/members_20240116.txt', column12, CURRENT_TIMESTAMP()::TIMESTAMP_NTZ
FROM VALUES
 ('D','Ravi','223458','20101012','20240110','SLV','Sam','CA','USA','03051985','A',1),
 ('D','BadDate','900001','20211313','20240101','GLD','Sam','CA','USA','03051985','A',2),
 ('D','BadCountry','900002','20101012','20240101','GLD','Sam','CA','XYZ','03051985','A',3),
 ('D',NULL,'900003','20101012','20240101','GLD','Sam','CA','USA','03051985','A',4);
