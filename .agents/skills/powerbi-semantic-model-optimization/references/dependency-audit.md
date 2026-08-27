# Dependency and report-usage audit

Read this reference before classifying or hiding any field.

## Startup backup and audit layout

Save the open PBIX before doing anything else. Copy it to a timestamped backup such as `<model>.backup-YYYYMMDD-HHmmss.pbix`; do not overwrite an existing backup. Record both paths, sizes, timestamps, and SHA-256 hashes, and require the two hashes to match at creation time.

Create a timestamped audit directory with this user-facing layout:

```text
audit/<model>-<timestamp>/
|-- audit-summary.md
|-- field-usage-audit.csv
|-- applied-changes.csv
|-- change-manifest.json
|-- rollback-manifest.json
`-- work/
    |-- baseline/
    |-- final/
    |-- report-definition/
    `-- validation/
```

Keep the audit root limited to those five result files. Put raw metadata, lineage edges, report definitions, parser diagnostics, query results, intermediate move/hide lists, and before/after snapshots under `work/`. The human summary must link to deeper evidence when useful without requiring the user to browse it.

Before mutation, export or query at least:

- tables, columns, measures, relationships, hierarchies, calculation groups/items, perspectives, roles/permissions, cultures/translations, partitions, and named expressions;
- complete model TMDL or equivalent metadata sufficient to compare expressions and object properties;
- `INFO.CALCDEPENDENCY()` as `lineage-edges.csv`;
- report definitions embedded in the PBIX;
- raw and formatted values for every measure in a stable no-filter context, evaluated individually or in small chunks so one failure does not hide others.

Record hashes under unambiguous names: `initialSourceHash`, `backupHash`, and, after the final save, `finalOptimizedHash`. Require the initial source and backup hashes to match at backup creation. Do not compare the final optimized hash to the baseline backup as if they should match.

Use `GetStats` only as a cross-check; do not substitute counts for object-level inventory. Request sufficiently high `maxResults` values so MCP list operations do not silently stop at their normal default.

The audit builder expects these UTF-8 CSV inputs in `<audit-directory>/work/baseline` by default. For the post-reopen pass, provide `-WorkDir '<audit-directory>/work/final'`:

- `tables.csv`
- `columns.csv`
- `measures.csv`
- `relationships.csv`
- `lineage-edges.csv`

Run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File '<skill>/scripts/build-usage-audit.ps1' -PbixPath '<saved.pbix>' -AuditDir '<audit-directory>' -MeasureTableName '<resolved destination table>' -UnusedMeasurePolicy KeepVisible
```

Use `-UnusedMeasurePolicy Hide` only after the user explicitly opts into hiding measures that are unused in the current PBIX. The script supports both legacy `Report/Layout` and `Report/definition/**/*.json` layouts. It writes a phase-local field audit and manifest in the selected `work/` directory. The baseline pass also writes the root files; the final pass merges baseline/final visibility and folder state into the root field audit.

## What counts as usage

Report usage includes all serialized references found in:

- visual queries and projections;
- report, page, and visual filters and slicers;
- conditional and dynamic formatting expressions;
- visual configuration, tooltips, hidden visuals, and small multiples;
- visual calculations and quick measures (`Arithmetic`, `ScopedEval`, *% of Column Total*, *% of Row Total*);
- bookmarks, drillthrough definitions, and page bindings;
- field-parameter tables and parameter-driven bindings.

Model usage includes inbound dependencies from:

- measures, calculated columns, calculated tables, calculation items, and format-string expressions;
- relationships, including inactive relationships, recorded separately as relationship usage;
- sort-by and group-by columns, hierarchies and levels, keys, variations, and metadata expressions;
- perspectives, RLS/OLS, translations, detail-row expressions, KPIs, and other structural consumers when present.

Inspect field-parameter partition expressions and every other DAX-bearing object directly. Resolve every `NAMEOF()` target even when `INFO.CALCDEPENDENCY()` omits the edge. Treat the display, field-reference (`ParameterMetadata`), and order columns as one protected field-parameter bundle. Write resolved targets to `field-parameter-usage.csv`; any missing or ambiguous target goes to `field-parameter-unresolved.csv`, sets `safeToMutate` to false, and requires user-visible resolution. Record qualified measure references separately from dependency classification. Disambiguate column vs measure target entries before normalization. `INFO.CALCDEPENDENCY()`, TMDL, and report JSON are complementary; none alone is sufficient.


## Classification rules

Apply these classes to every column and measure:

| Classification | Evidence | Default action |
|---|---|---|
| `Report + model used` | At least one report reference and one inbound model dependency | Keep visible state unchanged |
| `Report used` | Report reference, no inbound model dependency | Keep visible state unchanged |
| `Model used` | Inbound DAX or structural dependency, no report reference | Keep visible state unchanged |
| `Relationship only` | Column participates only in relationships and has no report, DAX, formatting, or structural reference | Hide when this workflow's relationship-only policy is in scope |
| `Proven unused in current PBIX` | No report reference and no inbound DAX, relationship, or structural dependency | Hide columns; keep measures visible unless the user opted into hiding unused measures |
| `Uncertain` | Parse/unresolved reference, invalid state, system-managed object, incomplete inventory, or ambiguous identity | Do not change |
| `Field parameter metadata` | A column belongs to a detected field-parameter display/reference/order bundle and has no stronger direct report classification | Preserve its existing visibility and metadata |

For measures, do not use `Relationship only`; measures are either used, proven unused, or uncertain.

Current-report usage is not the same as authoring value. A ready measure can be intentionally retained for future visuals or external clients even when no current report or model object references it. Record `KeepVisible` or `Hide` as the unused-measure policy; never infer `Hide` from a general optimization request.

System-managed objects, including `LocalDateTable_*`, are never hide candidates. After Auto Date/Time is disabled, save, close, reopen, reconnect, and verify the local date tables are actually absent before reclassifying their source date columns.

## Safety review before mutation

Require all of the following:

- `report-unresolved.csv` is empty;
- `report-parse-errors.csv` is empty;
- inventory counts agree across MCP metadata and exported files;
- no object proposed for hiding is report-used, DAX-used, structurally used, system-managed, invalid, or uncertain;
- every pre-existing hidden field is distinguished from a new candidate;
- every measure has a known original table before it moves;
- the consolidated measure-table name has been resolved unambiguously;
- every qualified DAX token proposed for normalization resolves to a measure rather than a column, string, comment, or ambiguous object.
- classification totals are separate from mutation totals: newly visible columns to hide, newly visible measures to hide, already-hidden safe fields, and unchanged uncertain fields;
- any tool-managed operational annotation is either absent or listed by exact key/value in an explicitly approved manifest exception.

On a model already consolidated by this workflow, the script treats a non-empty display folder on a measure in the resolved destination table as its recorded original source table. If that folder is missing or ambiguous, do not infer the source; ask the user or use a trustworthy earlier manifest.

If any check fails, produce the audit but set `safeToMutate` to false and ask the user about the specific uncertainty.

## Reviewable Power BI housekeeping

Do not treat all persisted metadata differences as equivalent. Value differences, invalid objects, unresolved references, and unplanned semantic-model changes remain rollback conditions. For a non-behavioral Power BI-generated difference—such as removal of suggested Q&A synonym properties during save/reopen—capture the exact culture, object path, property, and before/after value, then ask the user to accept or reject that exact delta. Do not normalize or accept an entire culture file. On approval, retain the evidence under `work/final/` and record the precise exception in the root manifest and applied-change list. On rejection, restore the backup.

## Visible table usage in the human summary

For the final pass, `build-usage-audit.ps1` writes `visible-table-usage.csv` and the Markdown fragment `visible-table-usage.md`. Copy the complete fragment into `audit-summary.md` under `## Visible table usage`; do not sample or omit rows. It must contain one row for every table with final `IsHidden = false` and answer:

- where the table is directly used: report pages plus bindings, filters, formatting expressions, bookmarks, or report-level configuration;
- why it remains visible: field-parameter targets, hosted measures, report-used fields, model dependencies, relationships, or an explicit statement that no in-scope consumer was detected.

Keep the wording evidence-based. Do not invent a business purpose from a table name. A table with no direct report reference may still be model-used, a measure container, or retained for authoring.

## Baseline/final audit preservation

Each pass writes `field-usage-audit.csv` and `change-manifest.json` inside its own work directory. Do not overwrite the baseline copy during final validation. When a final pass finds the baseline audit, the root `field-usage-audit.csv` must append:

- `BaselineHidden` and `FinalHidden`;
- `HiddenByWorkflow`;
- `BaselineDisplayFolder` and `FinalDisplayFolder`;
- `DisplayFolderChangedByWorkflow`.

The root change manifest must report classification totals separately from actual new mutations. Keep compatibility counts such as total INFO columns distinct from user-column counts when engine-generated RowNumber columns explain the difference.

## Final comparison

After save/reopen, rebuild the final inventory and report usage once. Accept only these intended deltas:

- measure home table;
- measure display folder;
- calculated-column display folder;
- approved hidden states;
- a newly created disconnected consolidated measure table and hidden placeholder column, when needed;
- removal of verified table qualifiers from measure references, including the unqualified `NAMEOF([Measure])` field-parameter form.

Everything else must match unless it is a fully disclosed and explicitly approved Power BI housekeeping delta. Compare measure results exactly, including row/column shape, type, order, BLANK/null behavior, raw values, and formatted values. Do not refresh existing business tables between snapshots. Processing only a newly created constant measure table is permitted when required and must appear in `applied-changes.csv` and the validation summary.

For visibility/folder-only runs, validate TMDL with:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File '<skill>/scripts/validate-tmdl-delta.ps1' -Baseline '<audit>/work/baseline/tmdl' -Candidate '<audit>/work/final/tmdl' -PlanPath '<audit>/work/baseline/planned-changes.json'
```

The plan may include exact `permittedModelAnnotations`, `measureMoves`, and `daxNormalizations` entries. Each move must identify source table, destination table, measure, lineage tag, and before/after display folder. Each DAX normalization must identify the object/property plus exact before/after text. The validator must compare these exact changes and fail closed on any additional delta. Approved persisted housekeeping differences remain a post-reopen review step and must not be broadly normalized by the validator.
