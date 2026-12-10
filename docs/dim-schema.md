# DIM field reference

<!-- Generated from data/dim/schema.yml by scripts/R/build_dim_schema_doc.R.
     Do not edit by hand: change the schema and regenerate. -->

One YAML file per indicator in `data/dim/indicators/`, named
`{indicator_id}.yml`. Fields appear in the order below; leave a field out
rather than writing an empty value.

**Required** column:

- **Always**: every record, whatever its status.
- **When adopted**: required once `status` is `adopted`; the report renders these.
- **Warning if missing when adopted**: catalogue fields. Missing values are
  reported as warnings, not errors, until every adopted record has them.

| Field | Type | Allowed values | Required | Description |
|---|---|---|---|---|
| `indicator_id` | string | pattern `^RI_[1-6]([A-Z][0-9]+)?_[a-z0-9_]+$` | Always | Permanent identifier, e.g. RI_1A1_employment_rate. The digit after RI_ is the priority. Must match the file name. Fixed once the indicator has a FACT file: to rename, retire this record and create a new one. |
| `status` | string | `proposed`, `adopted`, `retired` | Always | Editorial status. proposed = under consideration; adopted = in the report; retired = dropped but kept for history. Whether an indicator is implemented is derived from its FACT file, never recorded here. |
| `priority` | integer | >= 1, <= 6 | Always | Regional priority number (1-6). Descriptions are held in lookups/priorities.csv. |
| `owner` | string | pattern `^[A-Z]{2,3}$` | Always | Initials of the analyst responsible for this indicator. |
| `outcome_area` | string |  |  | The growth strategy outcome this indicator evidences. |
| `indicator_summary` | string |  | Always | Short display name, shown in summary tables. |
| `indicator_definition` | string |  | Warning if missing when adopted | What the indicator measures, in a sentence or two. |
| `polarity` | integer | `-1`, `0`, `1` | When adopted | Whether an increase is good (1), bad (-1) or neutral (0). Drives the arrow colour in summary tables. |
| `units` | string |  | When adopted | Display units, e.g. "%", "£m", "kilotonnes CO2e". A single measure: adopted indicators may not use TBC, "and" or a comma. |
| `unit_type` | string | `percent`, `count`, `currency`, `rate`, `index`, `score`, `ratio` | When adopted | Kind of quantity. Controls number formatting and whether change is shown in percentage points (see docs/summary-table-units.md). |
| `order_within_priority` | integer | >= 1 | When adopted | Row order within the priority's summary table. Unique per priority. |
| `numerator_description` | string |  |  | What is counted in the numerator. |
| `denominator_description` | string |  |  | What the numerator is divided by, if anything. |
| `baseline_year` | integer | >= 1900, <= 2100 |  | Year that targets or indices are measured from. |
| `data_source_name` | string |  | Warning if missing when adopted | Publisher and dataset, e.g. "ONS Labour Force Survey". |
| `dataset_table_id` | string |  |  | Table or dataset identifier within the source. |
| `data_source_link` | string |  |  | URL of the source dataset. |
| `source_geography` | string | `LA`, `UA`, `MCA`, `ITL2/3`, `Catchment Area`, `Resilience Forum Area`, `Other` | Warning if missing when adopted | Geography the source publishes at. |
| `geographic_aggregation_method` | string | `Sum`, `Area-weighted`, `Not applicable` |  | How source geographies are combined into the West of England figure. |
| `frequency` | string | `Monthly`, `Quarterly`, `Annual`, `Biennial`, `Ad hoc` | Warning if missing when adopted | How often the source publishes. |
| `latest_available_period` | string |  |  | Latest period the source covers, as free text. For implemented indicators the FACT file is authoritative; candidate for removal. |
| `expected_next_release` | string |  |  | When the source next publishes, as free text (e.g. "April"). |
| `lag_months` | integer | >= 0 |  | Months between the end of a period and its publication. |
| `breakdowns_required` | string |  |  | Breakdowns wanted (e.g. by sector). Descriptive only: breakdowns are not modelled (ADR-0006). |
| `comparators` | string |  |  | Comparisons wanted (e.g. previous year, England). Descriptive only. |
| `target_ambition` | string |  |  | Any stated target, e.g. "15% growth over 10 years". |
| `suggested_visualisation` | string |  |  | How the indicator should be charted. |
| `data_availability` | string | `available`, `in development`, `gap` | Warning if missing when adopted | Whether a usable source exists. Describes the source, not the editorial status. |
| `confidence_quality_rating` | string | `Low`, `Medium`, `High` |  | Confidence in the data's quality at West of England level. |
| `known_limitations` | string |  |  | Caveats a reader should know. |
| `integrated_settlement` | string |  |  | Whether the indicator is part of the Integrated Settlement outcomes framework. |
| `local_authority_mhclg` | string |  |  | Whether, and how, the indicator appears in the MHCLG local authority set. |
| `framework_alignment` | string |  |  | Other frameworks the indicator aligns with. |
| `analysis` | string |  |  | Link to supporting analysis. |
| `notes` | string |  |  | Free-text notes. |
| `other` | string |  |  | Other related frameworks or references. |

## Rules beyond single fields

- Adopted `units` must be a single measure (pattern `^(?!TBC$)(?!.*\band\b)[^,]+$`): not `TBC`, no "and", no comma.
- The file name must match `indicator_id`, and IDs must be unique.
- The digit after `RI_` in the ID must equal `priority`.
- Adopted indicators in the same priority need different `order_within_priority` values.
- Every FACT file in `data/fact/` needs a DIM record.
- Warnings: an adopted indicator with no FACT file (planned); a FACT file for
  a proposed or retired indicator.

Check everything with `Rscript scripts/R/validate_dim.R`.
