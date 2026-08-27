# Safe measure consolidation

Read this reference before creating the measure table or moving measures.

## Preflight

Build the move map from the pre-change inventory. Each row needs measure name, explicit current table, resolved destination table, destination folder equal to the original table name, lineage tag, expression, format metadata, description, data category, hidden state, and any extended properties.

If a previous partial run already moved a measure and no reliable pre-change map exists, do not infer its source table from naming. Use a trustworthy prior manifest/folder or ask the user.

## Discover the destination table

Do not assume the table is named `Measure`. Use measure distribution, table structure, relationships, columns, annotations, visibility, and partitions to find an existing consolidated measure table. A strong candidate is a disconnected table whose only data column is a hidden placeholder and whose primary purpose is hosting measures. A measure-like name supports the conclusion but is not sufficient by itself.

Reuse the table when exactly one candidate is proven. If more than one table is plausible, or a measure-heavy business table cannot be distinguished from a dedicated container, show the candidates and ask the user. Do not consolidate into a business table based only on measure count.

If no consolidated table exists, default the new table name to `Measure`. If that name is already occupied by a different object, ask the user for the new table name rather than renaming or overwriting anything.

## Destination table

When absent, create a visible, disconnected, one-row Power Query table using this M expression as the reference implementation:

```powerquery
let
    Source = Table.FromRows(
        Json.Document(
            Binary.Decompress(
                Binary.FromText("i45WMlSKjQUA", BinaryEncoding.Base64),
                Compression.Deflate
            )
        ),
        let _t = ((type nullable text) meta [Serialized.Text = true])
        in type table [Column1 = _t]
    ),
    #"Changed column type" = Table.TransformColumnTypes(Source, {{"Column1", Int64.Type}}, "en-US"),
    #"Renamed columns" = Table.RenameColumns(#"Changed column type", {{"Column1", "Measure"}})
in
    #"Renamed columns"
```

Use the resolved table name for the query/table object. Hide the `Measure` placeholder column, create no relationships, and keep the table visible so it acts as the measure container. Do not substitute a DAX calculated `DATATABLE` unless the user explicitly requests that design.

If the engine requires processing to materialize this table, process only the new constant table. Do not refresh any existing business table, and record this narrow exception in the applied-change and validation artifacts.

The operation is idempotent: on reruns, reuse the resolved valid table regardless of its name and never create a second placeholder or relationship.

## Move and organize

Use `measure_operations` with operation `Move`; do not recreate measures. Every move definition must include the explicit current table, measure name, and destination table. Moving preserves object identity better than create/delete and avoids breaking report references.

Set each moved measure's display folder to its original source table. Preserve exactly:

- name and DAX expression;
- lineage/source-lineage tags;
- format string and format-string expression;
- description and data category;
- hidden state, detail-row expression, KPI, annotations, and extended properties;
- valid/ready state.

Put every calculated column, in whatever table owns it, in the exact folder `_Calculated Columns`. Do not move calculated columns between tables.

## Normalize measure references in DAX and qualify column references

After resolving measure identities and moving measures, inspect every executable DAX-bearing property, including:

- measure and calculated-column expressions;
- calculated-table and field-parameter partitions;
- calculation-item expressions and format-string expressions;
- dynamic format strings, detail-row expressions, KPIs, RLS filters, and other model expressions.

### Measure references
Remove the table qualifier only when the referenced object is proven to be a measure:

```DAX
-- Preferred
[Net Sales]

-- Normalize this
'Sales Measures'[Net Sales]
```

### Column references within moved measures
When measures reside within a business table, authors frequently write unqualified column references (for example, `SUM([Qty])` or `SUM([Blocked_Stock])`). While the measure lived in the source table, DAX resolved the column implicitly. Once moved into the dedicated `Measure` container, DAX can no longer locate the unqualified column.
- **Mandatory Pre-Flight**: Inspect every moved measure for column references. If a column reference is unqualified, rewrite it with its explicit source table qualification (for example, `SUM('STOCK_NORMALIZED'[Qty])`).
- Record each column qualification change in `planned-changes.json` under `daxNormalizations` so TMDL validation succeeds and measure calculation invariance is preserved.

Keep all columns table-qualified across all expressions, for example `'Sales'[Net Amount]`. Do not use blind regular-expression replacement: avoid string literals and comments, preserve escaped identifiers and formatting, and resolve the token against measure metadata. If an unqualified form would be ambiguous in its expression context, stop and ask.

This is a syntax normalization, not permission to refactor DAX. After each changed expression, require a valid/ready state and confirm that its dependency targets are unchanged.

## Field parameters

Inspect every calculated-table partition that implements a field parameter. 

- **Disambiguate Column vs. Measure**: Verify the TOM object type of each target entry against the model inventory. A single name may exist as both a measure and a calculated column across different tables (for example, `Display_UOM`).
- **Measure Entries**: For verified measures, normalize to the measure name without a table qualifier:
  ```DAX
  ("Measure Label", NAMEOF([Net Sales]), 0)
  ```
- **Column Entries**: For columns (including calculated columns), leave the reference strictly table-qualified:
  ```DAX
  ("Column Label", NAMEOF('STOCK_NORMALIZED'[Display_UOM]), 1)
  ```
- Preserve identifier escaping, sorting indexes, and row order. Comments are not executable references and need not be rewritten unless the user asks for comment cleanup.
- After updating, require every parameter partition to be `Ready` and confirm that no qualified measure reference remains.

## Post-mutation model recalculation

When calculated-table partitions (including field parameters) or calculated columns are modified via MCP, the Tabular engine marks them as uncalculated. 
- Immediately after committing partition or calculated-table updates, invoke `model_operations` with `operation: "RefreshWithXMLA"` and `refreshType: "Calculate"`.
- Verify that every calculated table returns populated rows before proceeding to final validation.

## Visual calculations and ScopedEval warnings

Power BI Desktop matrix/pivot visuals utilizing "Show value as" (such as *% of Column Total* or *% of Row Total*) serialize client-side `ScopedEval` / `Arithmetic` visual calculations with hardcoded `Entity: "SourceTable"` references in the report layout. 
- External XMLA/MCP tools modify the Tabular model engine but do not rewrite the binary report layout stream.
- When `ScopedEval` visual calculations are detected during pre-flight report parsing, disclose them under **User Review Required** in `implementation_plan.md`, noting that after reopening, the user can quickly re-drag the measure in Desktop to update the visual calculation binding.

## Transaction and rollback

Begin an explicit MCP transaction for mutations. Apply logically grouped batch operations with `continueOnError` disabled. Roll back immediately on any MCP error, invalid state, missing measure, duplicate object, unresolved field-parameter entry, or unexpected property change. Commit only after narrow in-transaction checks pass.

The PBIX backup is still required because an MCP transaction does not replace file-level rollback after a save.

## Validation without query tracing

Do not start a query trace. Validate with:

- before/after metadata and TMDL comparison;
- exact evaluation of every measure in the same stable context;
- `INFO.CALCDEPENDENCY()` comparison;
- a before/after qualified-measure-reference inventory proving no executable qualified measure reference remains and no column qualifier was removed;
- static report-definition parsing and reference resolution;
- counts and ready/valid states for measures, calculated columns, field parameters, pages, visuals, bookmarks, and drillthrough pages;
- save, close, reopen, reconnect, and repeat the final checks against the persisted PBIX.

Only run targeted report-like DAX queries if the user supplied them or a specific static ambiguity needs resolution. Do not expand this into exhaustive slicer/bookmark interaction testing by default.

