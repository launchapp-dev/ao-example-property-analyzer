# Property Analyzer — Implementation Plan

## Overview

Real estate investment analysis pipeline that scrapes property listings, analyzes market comparables, estimates fair value, generates investment reports, flags opportunities, and tracks price changes over time. Demonstrates AO as a general-purpose tool for real-world financial analysis beyond software engineering.

---

## Agents

| Agent ID | Model | Role |
|---|---|---|
| `listing-scout` | claude-haiku-4-5 | Fast scanning agent — scrapes listing sources, extracts structured property data, filters by criteria |
| `market-analyst` | claude-sonnet-4-6 | Analyzes comparable sales, market trends, neighborhood metrics, supply/demand indicators |
| `valuation-engine` | claude-sonnet-4-6 | Estimates fair market value using comps, income approach, and cost approach; produces confidence intervals |
| `investment-advisor` | claude-opus-4-6 | Senior analyst — synthesizes all data into investment recommendation with risk assessment |
| `report-writer` | claude-sonnet-4-6 | Generates polished investment reports with charts, tables, and executive summary |
| `quality-reviewer` | claude-sonnet-4-6 | Reviews reports for accuracy, completeness, and sound methodology; gates publication |

### Model Routing Rationale
- **Haiku** for listing-scout: high-volume, fast scanning — doesn't need deep reasoning
- **Sonnet** for analysis/writing: good balance of quality and speed for structured work
- **Opus** for investment-advisor: highest-stakes decision-making, needs best judgment

---

## Phase Pipeline

### Workflow: `analyze-property` (main workflow)

| # | Phase ID | Mode | Agent | Purpose |
|---|---|---|---|---|
| 1 | `scan-listings` | agent | listing-scout | Search for property listings matching criteria, extract structured data |
| 2 | `analyze-market` | agent | market-analyst | Pull comparable sales, analyze market conditions, assess neighborhood |
| 3 | `estimate-value` | agent | valuation-engine | Run valuation models, produce fair value estimate with confidence range |
| 4 | `investment-decision` | agent | investment-advisor | Synthesize analysis into buy/pass/watch verdict with reasoning |
| 5 | `generate-report` | agent | report-writer | Produce full investment report document |
| 6 | `review-report` | agent | quality-reviewer | Quality gate — verify accuracy, methodology, completeness |

### Workflow: `daily-market-scan` (scheduled)

| # | Phase ID | Mode | Agent | Purpose |
|---|---|---|---|---|
| 1 | `scan-listings` | agent | listing-scout | Daily scan for new/changed listings |
| 2 | `detect-changes` | command | — | Script to diff against previous scan, flag price changes and new listings |
| 3 | `quick-assess` | agent | market-analyst | Rapid assessment of flagged properties |
| 4 | `alert-decision` | agent | investment-advisor | Decide which properties warrant full analysis |

### Workflow: `comp-refresh` (weekly refresh)

| # | Phase ID | Mode | Agent | Purpose |
|---|---|---|---|---|
| 1 | `refresh-comps` | agent | market-analyst | Update comparable sales data for tracked properties |
| 2 | `revalue` | agent | valuation-engine | Re-estimate values with fresh comps |
| 3 | `generate-update` | agent | report-writer | Generate delta report showing value changes |

---

## Decision Contracts

### `investment-decision` phase
```json
{
  "verdict": "buy | pass | watch",
  "reasoning": "string — why this verdict",
  "confidence": "high | medium | low",
  "fair_value_estimate": "number",
  "listing_price": "number",
  "price_gap_pct": "number — positive means undervalued",
  "key_risks": ["string"],
  "key_strengths": ["string"]
}
```

### `review-report` phase
```json
{
  "verdict": "approve | rework | fail",
  "reasoning": "string",
  "issues": ["string — specific problems found"],
  "methodology_sound": "boolean",
  "data_complete": "boolean"
}
```

### `alert-decision` phase
```json
{
  "verdict": "analyze | watch | skip",
  "reasoning": "string",
  "flagged_properties": ["property IDs to send to full analysis"]
}
```

---

## Routing Logic

### `analyze-property` workflow
- `review-report` → **approve**: proceed to post-success (merge/publish)
- `review-report` → **rework**: loop back to `generate-report` (max 3 attempts)
- `review-report` → **fail**: loop back to `analyze-market` (restart analysis)

### `daily-market-scan` workflow
- `alert-decision` → **analyze**: triggers full `analyze-property` workflow for flagged properties
- `alert-decision` → **watch/skip**: complete, no further action

---

## MCP Servers

| Server | Usage |
|---|---|
| `filesystem` | Read/write property data files, reports, config, cached listings |
| `sequential-thinking` | Complex valuation reasoning, multi-factor investment analysis |

> Note: Web search would be ideal for live listing data, but we use filesystem-based sample data to keep the example self-contained and runnable without API keys. The architecture supports swapping in web search MCP for production use.

---

## Output Contracts

### Property Listing (scan output)
```json
{
  "property_id": "string",
  "address": "string",
  "listing_price": "number",
  "bedrooms": "number",
  "bathrooms": "number",
  "sqft": "number",
  "lot_size_sqft": "number",
  "year_built": "number",
  "property_type": "single-family | condo | townhouse | multi-family",
  "listing_date": "ISO date",
  "days_on_market": "number",
  "price_per_sqft": "number",
  "source": "string",
  "url": "string"
}
```

### Market Analysis (analysis output)
```json
{
  "subject_property_id": "string",
  "comparable_sales": [
    {
      "address": "string",
      "sale_price": "number",
      "sale_date": "ISO date",
      "sqft": "number",
      "price_per_sqft": "number",
      "adjustments": {"description": "number"}
    }
  ],
  "market_metrics": {
    "median_price_per_sqft": "number",
    "avg_days_on_market": "number",
    "inventory_months": "number",
    "yoy_price_change_pct": "number",
    "market_temperature": "hot | warm | balanced | cool | cold"
  },
  "neighborhood_score": {
    "schools": "1-10",
    "walkability": "1-10",
    "transit": "1-10",
    "safety": "1-10",
    "overall": "1-10"
  }
}
```

### Investment Report (final output)
```json
{
  "property_id": "string",
  "address": "string",
  "report_date": "ISO date",
  "verdict": "buy | pass | watch",
  "executive_summary": "string",
  "fair_value_estimate": "number",
  "listing_price": "number",
  "price_gap_pct": "number",
  "cap_rate_estimate": "number",
  "cash_on_cash_return": "number",
  "risk_factors": ["string"],
  "opportunity_factors": ["string"],
  "comparable_analysis_summary": "string",
  "market_conditions_summary": "string",
  "recommendation_detail": "string"
}
```

---

## Supporting Files

### Sample Data
- `data/sample-listings.json` — 10-15 sample property listings for demo
- `data/sample-comps.json` — comparable sales data for the market area
- `data/market-config.json` — target market configuration (zip codes, property types, price range)

### Config
- `config/analysis-criteria.json` — investment criteria (min cap rate, max price, target neighborhoods)
- `config/report-template.md` — Markdown template for investment reports

### Output
- `output/reports/` — generated investment reports
- `output/scans/` — daily scan results
- `output/alerts/` — flagged opportunity alerts

---

## Schedules

| Schedule | Cron | Workflow | Purpose |
|---|---|---|---|
| `daily-scan` | `0 8 * * 1-5` | `daily-market-scan` | Weekday morning listing scan |
| `weekly-revalue` | `0 9 * * 1` | `comp-refresh` | Monday morning comp refresh |

---

## Directory Structure

```
examples/property-analyzer/
├── .ao/
│   └── workflows/
│       ├── agents.yaml
│       ├── phases.yaml
│       ├── workflows.yaml
│       ├── mcp-servers.yaml
│       └── schedules.yaml
├── config/
│   ├── analysis-criteria.json
│   └── report-template.md
├── data/
│   ├── sample-listings.json
│   ├── sample-comps.json
│   └── market-config.json
├── output/
│   ├── reports/
│   ├── scans/
│   └── alerts/
├── scripts/
│   └── detect-changes.sh          # Diff script for daily scan
├── CLAUDE.md
├── README.md
└── PLAN.md
```

---

## Key AO Features Demonstrated

1. **Multi-model routing** — Haiku for fast scanning, Sonnet for analysis, Opus for investment decisions
2. **Scheduled workflows** — daily market scans and weekly comp refreshes via cron
3. **Decision contracts** — buy/pass/watch verdicts with structured reasoning
4. **Output contracts** — structured JSON for listings, analysis, and reports
5. **Phase routing with rework loops** — review gates that send back for revision
6. **Command phases** — shell script for diffing scan results
7. **Multiple workflows** — full analysis, daily scan, and weekly refresh
8. **Sequential-thinking MCP** — for complex valuation and investment reasoning

---

## README Outline

1. **What This Is** — AI-powered real estate investment analysis pipeline
2. **How It Works** — pipeline diagram showing agent flow
3. **Workflows** — describe all three workflows
4. **Agents** — table of agents with roles and models
5. **Getting Started** — `ao daemon start`, configure market criteria, run analysis
6. **Sample Output** — example investment report
7. **Customization** — how to change markets, criteria, report format
8. **Architecture** — how the pieces fit together, MCP server usage
