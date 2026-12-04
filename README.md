# SkyPoints member pipeline (Snowflake)

## Run in Snowflake
1. Run `sql/01_ddl.sql`.
2. PUT the files in `data/` to the stage (commands at the top of `sql/02_load_raw.sql`).
3. Run `02` to `06` in order. Every check in `06` shows its failure count.

## Run locally
    pip install pytest
    python -m pytest -q
    python -m src.demo

## Joining redemptions to members
`REDEMPTION.member_id` joins to `MEMBER_CURRENT.member_id` (view `V_MEMBER_REDEMPTION`).
LEFT JOIN keeps orphan transactions. This shows the member's current profile; reporting the profile
as of the transaction date would need an SCD2 history table.

## Design
See [docs/design.md](docs/design.md) for assumptions, scale and data issues.

## Limitations
- The Python tests cover the reference rules, not the SQL. The SQL was run manually on a Snowflake trial, including the move and reject demo in 07.
- Country tables are fully rewritten each run. Next: Streams and Tasks to update only changed members.
- Staging finds new files by scanning RAW; a Stream on RAW would avoid that.
- Run one pipeline instance at a time.
- Rejected redemption elements are counted, not stored.
- Only the pipe-delimited layout is loaded, not the per-country CSV/XLSX files.

## AI use
Built with Claude (Anthropic): design, code and tests were AI-generated, then run on Snowflake by the author.
