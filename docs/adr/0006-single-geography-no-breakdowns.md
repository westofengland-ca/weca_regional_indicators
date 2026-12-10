# One DIM record per indicator; geographies and breakdowns are future work

Each indicator has one DIM record and its FACT file holds one series for the
West of England. Multi-geography series (UA, comparator regions, England) and
breakdowns (by sector, mode, tenure) are deliberately out of scope for the DIM
rework. `breakdowns_required` and `comparators` stay as descriptive free text
only. Adding a geography or breakdown key would change the FACT format,
`build_fact()` and every summary table, so it needs its own design rather than
being slipped in alongside the DIM store.
