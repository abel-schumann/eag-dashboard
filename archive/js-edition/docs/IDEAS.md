# Beyond the charts — idea exploration for the enhanced edition (task 5)

Goal: features that go beyond a typical OECD dashboard but are *genuinely* valuable to the
EAG audience (ministry analysts, education journalists, researchers, unions, engaged public).
The test applied to each idea: *what job does this audience actually hire EAG for?*
Mostly: "where does my country stand, what's unusual, what changed, and how do I get this
into my briefing/article?"

## The full idea list (20 explored)

| # | Idea | Value | Effort | Verdict |
|---|------|-------|--------|---------|
| 1 | **Country Profile page** — auto-assembled one-pager: headline indicators with value, OECD avg, rank, sparkline, plain-language sentence | ★★★ replaces the "country notes" everyone reads first | M | **BUILD** |
| 2 | **"What stands out"** — z-scores vs OECD distribution; top unusual highs/lows for the chosen country | ★★★ journalist/briefing gold | M (rides on 1) | **BUILD** |
| 3 | Two-country head-to-head page | ★★ ministries love bilateral compares | M | covered by 17 |
| 4 | Peer-group benchmark (Nordics, EU, custom set) instead of OECD avg | ★★ | M-H | later |
| 5 | Scrollytelling guided stories ("Who pays for university?") | ★★ high wow | H | later |
| 6 | **Chart PNG + data CSV export per panel** | ★★★ the #1 practical ask of any data site | L | **BUILD** |
| 7 | Embed-code snippets per chart for CMS | ★ | M | later |
| 8 | Equity lens page (all gaps in one place, dumbbell charts) | ★★ | M | later |
| 9 | "Is a degree worth it?" public calculator | ★★ engaging, novel | M | later |
| 10 | Event annotations on trend lines (2008 crisis, COVID) | ★★ cheap interpretive win | L | **BUILD** |
| 11 | Rank-evolution bump chart | ★ | M | no — niche |
| 12 | "Which system looks most like yours?" similarity finder | ★★ novel conversation-starter | M | **BUILD** (rides on 1's data) |
| 13 | Printable country brief (print CSS over profile) | ★★ | L (rides on 1) | **BUILD** |
| 14 | Glossary tooltips (NEET, PPP, ISCED-free wording) | ★★ | L | later |
| 15 | Bar→distribution-strip view toggle | ★ design-y | M | no |
| 16 | Data-freshness badges (latest year per panel) | ★ | L | partially (profile shows years) |
| 17 | **Global "compare with" country** — second highlight in every bar chart | ★★★ one control upgrades all ~50 charts | L | **BUILD** |
| 18 | Question-based entry points ("How much do teachers earn?") | ★★ non-expert access | L | **BUILD** (overview chips) |
| 19 | Indicator watchlist with change-since-last-visit | ★ | M | no — localStorage niche |
| 20 | Presentation mode (full-screen chart) | ★ | M | no |

## What was built (originally a separate `v2/` "Companion Edition", now promoted to the
## root as the single edition — the user preferred it and dropped the original)

1. **Country Profile** (new top nav entry): ~12 headline indicators per country —
   latest value + year, OECD average, rank chip ("7th of 38"), 10-year sparkline, and a
   template-generated sentence. Plus:
   - **What stands out** — largest deviations from the OECD average (in SD units),
     phrased in plain language, linking to the relevant page.
   - **Closest education systems** — nearest neighbours on the standardized indicator
     vector (idea 12), one line with links.
   - **Print brief** button → print CSS produces a clean 2-page country note (idea 13).
2. **Compare-with country** (idea 17): second country select in the control bar;
   every bar chart highlights it in teal alongside the orange highlight country;
   profile cards show its value too.
3. **Per-panel toolbar** (idea 6): download chart as PNG, download the plotted data
   as CSV, copy a share link.
4. **Trend annotations** (idea 10): vertical markers for 2008 (financial crisis) and
   2020 (COVID) on every time-series chart.
5. **"I want to know…" chips** (idea 18) on the Overview: a dozen curated questions
   that jump straight to the right page.

Rationale for the cut: 1+2+12+13 form one coherent flagship (the profile page as an
automated country note); 17 and 6 are small in code but multiply the value of every
existing chart; 10 and 18 are cheap delight. Everything else stays on the list above
for future rounds.

These features now ship in the single edition served at `http://localhost:8000/`.
