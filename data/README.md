# Data

## `raw/`
One file per company, saved from the SEC's free "companyfacts" service on December 26, 2026. No account or key is needed.

| File | Source |
|---|---|
| `kohls.json` | https://data.sec.gov/api/xbrl/companyfacts/CIK0000885639.json |
| `target.json` | https://data.sec.gov/api/xbrl/companyfacts/CIK0000027419.json |
| `macys.json` | https://data.sec.gov/api/xbrl/companyfacts/CIK0000794367.json |

To update the project after new earnings, open each link, save the page over the old file, and run the scripts again. New one-time items have to be added by hand.

## `one_time_items.csv`
Typed in by hand, because the SEC files do not label one-time items clearly. Each row has a source link. Amounts are in millions of dollars.

- **Kohl's** tariff refunds are the "approximately" figures the company gave for the part that raised gross margin ($100M in Q2, $45M in Q3). It received more cash than that (about $150M in Q2).
- **Target** gave exact figures ($994M and $301M).
- **Macy's** Q2 is the $98M it said it received. Q3 ($15M) is calculated: about $113M through three quarters, minus $98M.
