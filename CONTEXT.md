# Regional Indicators

The West of England regional priorities report: a set of indicators, grouped by
priority, each described once and observed over time.

## Language

### Indicators

**Indicator**:
A single measure the report tracks, identified by an indicator ID such as
`RI_1A1_employment_rate`.
_Avoid_: metric, KPI, measure

**Indicator ID**:
The permanent identifier of an indicator, encoding its priority (and, below
priority level, its outcome position, e.g. `1A1`). Fixed once the indicator is
implemented; a renamed indicator is a retired one plus a new one.
_Avoid_: sub_id, code

**Priority**:
One of the numbered regional priorities (1–6) that indicators are grouped under.
_Avoid_: theme, chapter (a chapter presents a priority but is not one)

**Owner**:
The analyst responsible for an indicator's definition and data.
_Avoid_: analyst (as a field name)

### Data

**DIM record**:
The descriptive metadata for one indicator: what it means, how it is measured,
where its data comes from and how it is presented. One per indicator.
_Avoid_: dimension row, master sheet row, register entry

**FACT file**:
The observations for one indicator: values over time periods.
_Avoid_: data file, fact table (when meaning one indicator's file)

**Observation**:
One value of an indicator for one period.
_Avoid_: data point, reading

### Lifecycle

**Status**:
Where an indicator stands in the framework: **proposed**, **adopted** or
**retired**. The editorial decision about the indicator, independent of whether
data exists.
_Avoid_: include, pipeline status, readiness

**Proposed**:
An indicator under consideration but not yet committed to the report.

**Adopted**:
An indicator in the report's scope. Adopted indicators must have a complete
DIM record.
_Avoid_: included, live

**Retired**:
An indicator dropped from the report but kept for history. Indicators are
retired, never deleted.
_Avoid_: deleted, excluded

**Implemented**:
An indicator that has a FACT file. Derived, never recorded. An adopted
indicator without a FACT file is **planned**.
_Avoid_: done, live, available

**Planned**:
An adopted indicator that is not yet implemented.
_Avoid_: missing, gap

**Data availability**:
Whether a usable source exists for an indicator: **available**,
**in development** or **gap**. Describes the source, not our decision.
_Avoid_: readiness, data readiness status
