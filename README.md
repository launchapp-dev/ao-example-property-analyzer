# property-analyzer

AI-powered real estate investment analysis pipeline — scans listings, analyzes comparable sales, estimates fair market value using three approaches, generates investment reports, and monitors the market daily on a cron schedule.

---

## How It Works

```
┌─────────────────────────────────────────────────────────────────────────┐
│                     analyze-property  (on-demand)                       │
│                                                                         │
│  listings.json                                                          │
│       │                                                                 │
│       ▼                                                                 │
│  [listing-scout]  →  scan-YYYY-MM-DD.json                              │
│  Filter, rank,       (structured listings)                              │
│  flag notable                                                           │
│       │                                                                 │
│       ▼                                                                 │
│  [market-analyst] →  market-analysis-<id>.json                         │
│  CMA, comps,         (comparables, adjustments,                         │
│  neighborhood        market metrics, neighborhood scores)               │
│  scoring                                                                │
│       │                                                                 │
│       ▼                                                                 │
│  [valuation-engine] → valuation-<id>.json                              │
│  Sales comparison,    (fair value, confidence interval,                 │
│  income approach,     cap rate, cash-on-cash)                           │
│  cost approach                                                          │
│       │                                                                 │
│       ▼                                                                 │
│  [investment-advisor] → decisions-YYYY-MM-DD.json                      │
│  BUY / PASS / WATCH     (verdict, reasoning, risks/strengths)           │
│  with full reasoning                                                    │
│       │                                                                 │
│       ▼                                                                 │
│  [report-writer] → output/reports/<id>-report.md                       │
│  Polished report       (executive summary, comps table,                 │
│  with all sections     valuation, metrics, recommendation)              │
│       │                                                                 │
│       ▼                                                                 │
│  [quality-reviewer] ──→ approve ──→ merge/publish                      │
│  Check accuracy,     ↗                                                  │
│  completeness,  rework ──→ [report-writer] (max 3x)                    │
│  methodology         ↘                                                  │
│                       fail ──→ [market-analyst] (restart analysis)      │
└─────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│               daily-market-scan  (weekdays 8:00am)                      │
│                                                                         │
│  [listing-scout] → [detect-changes.sh] → [market-analyst] →            │
│  Scan listings     Diff vs yesterday     Quick assess      [investment-  │
│                    Output changes JSON   flagged props      advisor]     │
│                                                            decide:       │
│                                                            analyze /     │
│                                                            watch / skip  │
└─────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│               comp-refresh  (Mondays 9:00am)                            │
│                                                                         │
│  [market-analyst] → [valuation-engine] → [report-writer]               │
│  Update comps DB     Re-estimate values  Delta report:                  │
│  Flag changed        for tracked props   value movements,               │
│  properties                              new opportunities               │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## Agents

| Agent | Model | Role |
|---|---|---|
| `listing-scout` | claude-haiku-4-5 | High-volume listing scanner — fast filtering, structuring, flagging |
| `market-analyst` | claude-sonnet-4-6 | CMA expert — comp selection, adjustments, market metrics, neighborhood scoring |
| `valuation-engine` | claude-sonnet-4-6 | Three-approach appraiser — sales comparison, income, cost, reconciliation |
| `investment-advisor` | claude-opus-4-6 | Senior analyst — buy/pass/watch verdict with full risk/opportunity assessment |
| `report-writer` | claude-sonnet-4-6 | Financial writer — polished reports with comps table, valuation summary, metrics |
| `quality-reviewer` | claude-sonnet-4-6 | QA gate — verifies accuracy, completeness, methodology before publication |

**Model routing rationale:**
- **Haiku** for listing-scout: speed matters for bulk scanning, reasoning depth not needed
- **Sonnet** for analysis and writing: good balance of quality/speed for structured analytical work
- **Opus** for investment-advisor: highest-stakes decisions require the best judgment

---

## AO Features Demonstrated

| Feature | Where |
|---|---|
| Multi-model routing | Haiku → Sonnet → Opus based on task complexity |
| Scheduled workflows | Weekday 8am scan, Monday 9am comp refresh |
| Decision contracts | buy/pass/watch with required fields; approve/rework/fail review |
| Output contracts | Structured JSON for listings, analyses, valuations, decisions |
| Rework loops | review-report routes back to generate-report (max 3x) |
| Fail routing | review-report fail sends back to analyze-market for full restart |
| Command phases | detect-changes.sh runs as a shell command, no agent needed |
| Multiple workflows | analyze-property, daily-market-scan, comp-refresh |
| Sequential-thinking MCP | Complex valuation reconciliation and investment reasoning |
| Filesystem MCP | All inter-agent data exchange via structured JSON files |

---

## Quick Start

```bash
cd examples/property-analyzer

# Start the AO daemon
ao daemon start

# Run a full property analysis (analyzes top properties from sample data)
ao workflow run analyze-property

# Watch the pipeline execute
ao daemon stream --pretty

# View generated reports
ls output/reports/

# Check the investment decision
cat output/scans/decisions-*.json | jq '.[] | {property: .property_id, verdict: .verdict, gap: .price_gap_pct}'
```

### Schedule the automated workflows

```bash
# Weekday morning scans and Monday comp refreshes run automatically via schedules
ao workflow list
ao daemon status
```

### Customize the investment criteria

Edit `config/analysis-criteria.json` to change:
- Target zip codes and neighborhoods
- Price range and property type filters
- Minimum cap rate, cash-on-cash return thresholds
- Down payment and mortgage rate assumptions
- Comp selection radius and age limits

---

## Requirements

| Requirement | Notes |
|---|---|
| AO daemon | `ao daemon start` from this directory |
| Node.js 18+ | For MCP server `npx` execution |
| Python 3 | For `detect-changes.sh` diff script |
| No API keys | Uses local sample data — no external services needed |

### Optional: Live listing data

The pipeline is architected to support live listing data via a web search MCP. To enable:
1. Add a web search MCP server to `.ao/workflows/mcp-servers.yaml`
2. Update `listing-scout` in `agents.yaml` to use the web search server
3. Update the `scan-listings` phase directive to query live sources

---

## Sample Output

After running `analyze-property`, you'll find a report like:

```
output/reports/ATX-2026-001-report-2026-03-28.md
```

Containing:
- **Executive summary** with verdict and key number
- **Property overview** table
- **Market conditions** with temperature and neighborhood scores
- **Comparable sales table** with adjustments
- **Valuation summary** (three approaches + reconciled value)
- **Investment metrics** (cap rate, cash-on-cash, monthly cash flow)
- **Risk and opportunity factors**
- **Full recommendation narrative**

---

## File Structure

```
property-analyzer/
├── .ao/
│   └── workflows/
│       ├── agents.yaml          # 6 agents: scout, analyst, valuation, advisor, writer, reviewer
│       ├── phases.yaml          # 12 phases across 3 workflows
│       ├── workflows.yaml       # 3 workflows: analyze, daily-scan, comp-refresh
│       ├── mcp-servers.yaml     # filesystem + sequential-thinking
│       └── schedules.yaml       # Mon-Fri 8am, Mon 9am
├── config/
│   ├── analysis-criteria.json   # Investor criteria and deal thresholds
│   └── report-template.md       # Report format template
├── data/
│   ├── sample-listings.json     # 10 Austin property listings
│   ├── sample-comps.json        # 20 comparable sales
│   └── market-config.json       # Neighborhood scores, rental rates, market metrics
├── output/
│   ├── reports/                 # Generated .md investment reports
│   ├── scans/                   # Scan results, analyses, valuations, decisions
│   └── alerts/                  # Change detection, quick assessments
├── scripts/
│   └── detect-changes.sh        # Python-based diff script for daily scan
├── CLAUDE.md                    # Agent context (read by all agents in this repo)
└── README.md
```
