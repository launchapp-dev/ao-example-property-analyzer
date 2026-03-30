# Property Analyzer — Agent Context

This is a real estate investment analysis pipeline built on AO. It runs fully autonomously,
scanning property listings, analyzing comparable sales, estimating fair market value, and
generating investment reports without human intervention.

## What This Project Does

Three automated pipelines run on schedule:

1. **analyze-property** (on-demand) — Full investment analysis for a specific property:
   scan → market analysis → valuation → investment decision → report → quality review

2. **daily-market-scan** (weekdays 8am) — Monitor the market daily:
   scan → detect changes → quick assessment → flag opportunities for full analysis

3. **comp-refresh** (Mondays 9am) — Keep valuations current:
   refresh comps → re-estimate values → generate delta report

## Directory Structure

```
property-analyzer/
├── .ao/workflows/          # AO agent/phase/workflow definitions
├── config/
│   ├── analysis-criteria.json   # Investor criteria (cap rate, price range, etc.)
│   └── report-template.md       # Report format template
├── data/
│   ├── sample-listings.json     # Property listings to analyze (10 Austin properties)
│   ├── sample-comps.json        # Comparable sales database (20 Austin comps)
│   └── market-config.json       # Market parameters (zip codes, neighborhoods, scores)
├── output/
│   ├── reports/                 # Generated investment reports (Markdown)
│   ├── scans/                   # Scan results, market analyses, valuations, decisions
│   └── alerts/                  # Change detection results, quick assessments
└── scripts/
    └── detect-changes.sh        # Bash script: diff today's scan vs yesterday's
```

## Key Files for Agents

When you are an agent in this pipeline, read these files to understand your context:

- **data/market-config.json** — Target market: Central Austin, TX (zip codes 78701-78705, 78751).
  Contains neighborhood scores, median $/sqft by zip, rental rates, land values.

- **data/sample-listings.json** — 10 sample properties across Central Austin. This is your
  listing data source. In production, this would be replaced by a live web search MCP.

- **data/sample-comps.json** — 20 recent comparable sales. Used by market-analyst and
  valuation-engine for CMA and three-approach valuation.

- **config/analysis-criteria.json** — Investor settings: target cap rate ≥5.5%, min cash-on-cash
  ≥7%, price range $300K-$1.2M, 25% down, 7% mortgage rate. This defines what "a good deal" means.

- **config/report-template.md** — The report structure all reports must follow. The report-writer
  agent should use this as the structural guide.

## Output File Naming Conventions

Agents MUST follow these naming conventions for outputs so downstream agents can find them:

| File | Pattern | Example |
|---|---|---|
| Daily scan | `output/scans/scan-YYYY-MM-DD.json` | `output/scans/scan-2026-03-28.json` |
| Market analysis | `output/scans/market-analysis-<property_id>.json` | `output/scans/market-analysis-ATX-2026-001.json` |
| Valuation | `output/scans/valuation-<property_id>.json` | `output/scans/valuation-ATX-2026-001.json` |
| Decisions | `output/scans/decisions-YYYY-MM-DD.json` | `output/scans/decisions-2026-03-28.json` |
| Report | `output/reports/<property_id>-report-YYYY-MM-DD.md` | `output/reports/ATX-2026-001-report-2026-03-28.md` |
| Change detection | `output/alerts/changes-YYYY-MM-DD.json` | `output/alerts/changes-2026-03-28.json` |
| Quick assessment | `output/alerts/quick-assess-YYYY-MM-DD.json` | `output/alerts/quick-assess-2026-03-28.json` |
| Comp refresh | `output/scans/comp-refresh-YYYY-MM-DD.json` | `output/scans/comp-refresh-2026-03-28.json` |
| Revalue summary | `output/scans/revalue-summary-YYYY-MM-DD.json` | `output/scans/revalue-summary-2026-03-28.json` |
| Update report | `output/reports/market-update-YYYY-MM-DD.md` | `output/reports/market-update-2026-03-28.md` |

## Data Flow

```
sample-listings.json
        ↓
  listing-scout (scan-listings)
        ↓
  output/scans/scan-YYYY-MM-DD.json
        ↓
  market-analyst (analyze-market)
        ↓
  output/scans/market-analysis-<id>.json
        ↓
  valuation-engine (estimate-value)
        ↓
  output/scans/valuation-<id>.json
        ↓
  investment-advisor (investment-decision)
        ↓
  output/scans/decisions-YYYY-MM-DD.json
        ↓
  report-writer (generate-report)
        ↓
  output/reports/<id>-report-YYYY-MM-DD.md
        ↓
  quality-reviewer (review-report)
        ↓ approve / rework / fail
```

## Investment Criteria Summary

| Criterion | Threshold |
|---|---|
| Minimum cap rate | 5.5% |
| Minimum cash-on-cash | 7.0% |
| Minimum price discount to FMV | 8% for BUY |
| Minimum neighborhood score | 6.5 for BUY |
| Target price range | $300K – $1.2M |
| Target market | Central Austin, TX |

## Agent Responsibilities Summary

| Agent | Model | Primary Job |
|---|---|---|
| listing-scout | Haiku | Read listings, filter, structure, flag notable |
| market-analyst | Sonnet | CMA, market metrics, neighborhood scoring |
| valuation-engine | Sonnet | Three-approach valuation, reconciliation |
| investment-advisor | Opus | Buy/pass/watch decision with full reasoning |
| report-writer | Sonnet | Polished investment reports |
| quality-reviewer | Sonnet | Accuracy/completeness/methodology QA |

## Notes for Agents

- All file paths are relative to the project root: `examples/property-analyzer/`
- The filesystem MCP server is mounted at the project root
- Today's date for file naming: use the actual current date, not a hardcoded value
- If a required input file doesn't exist yet (e.g., no prior scan for detect-changes), handle gracefully
- The detect-changes.sh script requires Python 3 to be installed
- Report verdicts must be one of: `buy`, `pass`, `watch` (lowercase)
- Review verdicts must be one of: `approve`, `rework`, `fail` (lowercase)
