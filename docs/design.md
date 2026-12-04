# Design

Flow: stage files -> RAW (text, append-only) -> STG (typed, validated) -> MEMBER_CURRENT -> TABLE_<COUNTRY>
JSON: RAW_REDEMPTION (VARIANT) -> REDEMPTION (one row per txn_id). Bad rows go to REJECT_MEMBER.

## Decisions and assumptions (confirm with the business)
| Topic | Decision | Reason |
|---|---|---|
| Key | Member_ID | Spec marks Member Name as key and ID as not. Names repeat, so this looks like an error. |
| Member_ID type | VARCHAR(18) | Preserves leading zeros. Assumed global across countries. |
| DOB | MMDDYYYY, left-padded to 8 | Sample staging shows 3051985 (leading zero lost). |
| Other dates | YYYYMMDD | Matches the samples. |
| Post Code | Nullable, VARCHAR, last position | In the layout table but missing from the sample. Postcodes are not numbers. |
| Latest record | file date, then flight date, then load time, then row number | The newest feed is the newest statement of residence. |
| Stale | NULL when no flight date | Unknown is not the same as stale or fresh. |
| Age / Stale | Stored in STG as asked, recomputed in a view | Both change daily without new data. |
| File name | members_YYYYMMDD.txt, redemptions_YYYYMMDD.json | Not specified in the brief. |

## Scale (billions of rows per day)
- COPY INTO many 100-250 MB compressed files; Snowpipe if files arrive continuously.
- Target: process only the current batch (today STG filters RAW by unprocessed file name; use a Stream next).
- Cluster large tables by date / member_id only after checking query profiles.
- Size the warehouse for the batch and auto-suspend it.
- One shared MEMBER_CURRENT drives country tables, so a move deletes the old row.
- Country tables are physical as requested; secure views over one table would be cheaper.

## Data issues seen in samples
- Country codes mix lengths and styles (USA, IND, PHIL, AU): mapped through a reference table.
- Staging column is named County but holds Country.
- Member IDs have varying lengths (6, 5, 4).
- Agent Name blank in staging although present in the file.
- Country files differ in columns and date formats (MDDYYYY without zero, ISO, slashes),
  include an impossible date (2021-13-13) and a literal NULL string.
- IND has an Individual/Corporate column absent from the spec.
- These country files are not loaded by this pipeline; each needs an agreed source mapping.
