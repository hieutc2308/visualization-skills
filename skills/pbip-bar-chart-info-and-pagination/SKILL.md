---
name: pbip-bar-chart-info-and-pagination
description: Create or modify Power BI PBIP horizontal bar charts that reserve a dynamic information lane for rank, trend, or other per-bar text and limit the chart to a user-selected page of categories. Use when a PBIP needs a dummy bar/placeholder measure, custom information labels, rank labels, top-N paging, a disconnected page slicer, or next/previous page logic.
---

# PBIP Bar Chart Info and Pagination

Build the verified native `barChart` pattern: a leading dummy series is the information lane, `labels.dynamicLabelValue` writes the rank/trend text into that lane, and two disconnected numeric parameter tables control items per page and page number.

## Discover before editing

1. Resolve the `.pbip` project pointer and inspect both its referenced `.Report` folder and sibling `.SemanticModel` folder before deriving the pattern.
2. Read `definition/model.tmdl`, `relationships.tmdl`, the relevant table TMDL files, `Report/definition/report.json`, target `page.json`, and target `visuals/*/visual.json`.
3. Record the report schema, bar visual type, category field, primary value measure, sort direction, current visual filters, existing ranking measures, and whether the installed Power BI Desktop version exposes a custom data-label field for a series.
4. Reuse an existing measure table and an existing disconnected selector table when suitable. Generate fresh lineage, visual, and filter IDs; never copy reference IDs, page values, or saved selection values.

## DAX formatting

Format every new or modified DAX expression according to the [SQLBI DAX Style Guide](https://docs.sqlbi.com/dax-style/dax-format). Use the SQLBI DAX Formatter when available. Otherwise, use multi-line expressions, spaces around operators, one argument per line for multi-argument functions, four-space indentation, and aligned closing parentheses.

Write every measure in the exact fenced TMDL form below, including simple expressions. The blank line after the opening fence is mandatory and contains three tabs; it preserves the line break after the measure name in Power BI. Do not put DAX on the declaration line and do not omit the fence or blank line.

```tmdl
	measure '<Name>' = ```
			
			<DAX body>
			```
		formatString: <format>
		lineageTag: <fresh GUID>
		displayFolder: <Visual Name>
```

Create or reuse a dedicated measure table. Assign every measure created for this bar-chart visual to a `displayFolder` named exactly after the visual; do not leave those measures in the fact table or either parameter table.

Keep `formatString`, `lineageTag`, and `displayFolder` outside the fenced DAX block. Before handoff, verify every measure has one opening fence, one three-tab blank line immediately after it, one closing fence, and the visual's display folder.

## Verified model pattern

Replace all `<TOKENS>`. Keep both parameter tables disconnected and use the category column consistently. The reference uses `ALL` for rank and dummy sizing, and `ALLSELECTED` only for the item-page filter.

```dax
<Items Parameter Table> =

GENERATESERIES (
    1,
    <Maximum Items>,
    1
)

<Pages Parameter Table> =

GENERATESERIES (
    1,
    <Maximum Pages>,
    1
)

Items Per Page =

SELECTEDVALUE (
    '<Items Parameter Table>'[Value],
    <Default Items>
)

Selected Page =

SELECTEDVALUE (
    '<Pages Parameter Table>'[Value],
    <Default Page>
)

Item Rank =

RANKX (
    ALL ( '<Category Table>'[<Category>] ),
    [<Current Value Measure>]
)

Dummy =

MAXX (
    ALL ( '<Category Table>'[<Category>] ),
    [<Base Value Measure>]
)
    / <Padding Divisor>

Item Filter =

VAR PageNumber = [Selected Page]
VAR Items = [Items Per Page]
VAR Rank = [Item Rank]
VAR PageItems =
    FILTER (
        ALLSELECTED ( '<Category Table>'[<Category>] ),
        Rank > ( PageNumber - 1 ) * Items
            && Rank <= PageNumber * Items
    )
RETURN
    INT ( SELECTEDVALUE ( '<Category Table>'[<Category>] ) IN PageItems )

Page Filter =

VAR NumberOfPages =
    ROUNDUP (
        DIVIDE (
            CALCULATE (
                DISTINCTCOUNT ( '<Category Table>'[<Category>] ),
                ALL ( '<Category Table>'[<Category>] )
            ),
            [Items Per Page]
        ),
        0
    )
RETURN
    INT ( [Selected Page] <= NumberOfPages )

Ranking Development Label =

VAR RankChange = [<Current Rank Measure>] - [<Previous Rank Measure>]
VAR Space = REPT ( "‎ ", <Padding Spaces> )
RETURN
    SWITCH (
        TRUE,
        RankChange = 0, "#" & [<Current Rank Measure>] & Space & "—",
        RankChange > 0, "#" & [<Current Rank Measure>] & Space & "▼" & RankChange,
        "#" & [<Current Rank Measure>] & Space & "▲" & ABS ( RankChange )
    )

Ranking Development Color =

SWITCH (
    TRUE,
    [<Current Rank Measure>] - [<Previous Rank Measure>] = 0, "grey",
    [<Current Rank Measure>] - [<Previous Rank Measure>] > 0, "red",
    "green"
)

X Axis Max =

MAXX (
    ALL ( '<Category Table>'[<Category>] ),
    [<Current Value Measure>]
)
    * <Axis Multiplier>
```

Start with `<Padding Divisor>` of `5` and `<Axis Multiplier>` of `1.3`. Bind `[Dummy]` first in the Y role, then the visible current-value measure. The dummy is intentionally a visible, colored lane; do not make it transparent.

## Report pattern

1. Use the verified native `barChart` visual type. Bind `<Category>` to `Category`; bind `[Dummy]` first and `[<Current Value Measure>]` second to `Y`; sort descending by `[<Current Value Measure>]`.
2. Bind `[X Axis Max]` to `valueAxis.end`, hide the value axis and legend, and preserve nonzero category inner padding.
3. Configure `[Dummy]` labels to `InsideCenter` with a background. Bind `labels.dynamicLabelValue` to `[Ranking Development Label]` using the wildcard/data selector and `metadata: '<Table>.Dummy'`.
4. Bind `[Ranking Development Color]` to the wildcard `dataPoint.fill` selector for `[Dummy]`; give the visible value measure a separate static fill.
5. Add `[Item Filter] = 1` as a saved `filterConfig.filters[].filter` on the chart—not as a `general.filter` object.
6. Add native `slicer` visuals for both parameter tables. Configure items as numeric input; configure pages as horizontal with `strictSingleSelect: true`; add `[Page Filter] = 1` to the page slicer’s `filterConfig` so invalid pages disappear.

## Validate

- Parse every changed JSON and verify schema-version compatibility.
- Confirm both parameter tables have no relationships and that all TMDL references resolve.
- Confirm `[Item Filter] = 1` is an applied chart filter and `[Page Filter] = 1` is an applied page-slicer filter.
- Test changing items per page, page 1, a later page, the final partial page, and ranks tied at the page boundary. Invalid pages must disappear from the slicer.
- Confirm `[Dummy]` uses `dynamicLabelValue`, displays the ranking label inside its lane, and receives its color from `[Ranking Development Color]`.
- Reopen the report in Power BI Desktop and verify dynamic labels, colors, page filtering, and axis sizing.
