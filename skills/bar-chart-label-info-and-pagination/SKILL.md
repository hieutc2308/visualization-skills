---
name: bar-chart-label-info-and-pagination
description: Create or modify Power BI PBIP horizontal bar charts that use a transparent dummy lane for dynamic per-bar information, conditionally colored rank or trend labels, and user-selected category pages. Use when a PBIP needs a dummy bar/placeholder measure, custom information labels, rank-change colors, top-N paging, a disconnected page slicer, or next/previous page logic.
---

# PBIP Bar Chart Info and Pagination

Build the verified native `barChart` pattern: a leading transparent dummy series reserves the information lane, `labels.dynamicLabelValue` writes the rank/trend text into that lane, `labels.color` conditionally colors that text, and two disconnected numeric parameter tables control items per page and page number.

## Discover before editing

1. Resolve the `.pbip` project pointer and inspect both its referenced `.Report` folder and sibling `.SemanticModel` folder before deriving the pattern.
2. Read `definition/model.tmdl`, `relationships.tmdl`, the relevant table TMDL files, `Report/definition/report.json`, target `page.json`, and target `visuals/*/visual.json`.
3. Record the report schema, bar visual type, category field, primary value measure, sort direction, current visual filters, existing ranking measures, and whether the installed Power BI Desktop version exposes a custom data-label field for a series.
4. Reuse an existing measure table and an existing disconnected selector table when suitable. Generate fresh lineage, visual, and filter IDs; never copy reference IDs, page values, or saved selection values.

## Reference templates

Read the template that corresponds to every visual being created or rebuilt:

- `templates/bar-chart.visual.json` contains the category/Y bindings, transparent dummy series, dynamic label, wildcard `labels.color`, static visible-bar fill, axis maximum, sort, and applied item filter.
- `templates/items-slicer.visual.json` contains the numeric items-per-page input and optional saved default.
- `templates/page-slicer.visual.json` contains the horizontal strict-single-select page slicer, optional saved page, and applied page-validity filter.

Replace every `<TOKEN>`, including schema URLs, visual/filter IDs, model objects, query references, colors, and saved numeric literals. Generate fresh IDs and adapt positions to the destination page. Preserve the destination PBIP's schema version and saved object conventions when they differ from a template.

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

Start with `<Padding Divisor>` of `5` and `<Axis Multiplier>` of `1.3`. Bind `[Dummy]` first in the Y role, then the visible current-value measure. Use the dummy only for sizing and label placement: make its bar fill fully transparent. Do not conditionally color the dummy bar.

## Report pattern

1. Use the verified native `barChart` visual type. Bind `<Category>` to `Category`; bind `[Dummy]` first and `[<Current Value Measure>]` second to `Y`; sort descending by `[<Current Value Measure>]`.
2. Bind `[X Axis Max]` to `valueAxis.end`, hide the value axis and legend, and preserve nonzero category inner padding.
3. Configure `[Dummy]` labels to `InsideCenter` with `enableBackground: true` when the reference-style light label pill is desired. Bind `labels.dynamicLabelValue` to `[Ranking Development Label]` using the wildcard/data selector and the dummy measure's exact query-reference metadata. Use `templates/bar-chart.visual.json` for the selector shape.
4. Bind `[Ranking Development Color]` to the wildcard `labels.color` selector for `[Dummy]`. Give the visible value measure a separate static `dataPoint.fill`. Preserve these as separate objects exactly as shown in `templates/bar-chart.visual.json`.
5. Give `[Dummy]` a static literal `dataPoint.fill` plus `transparency: 100D`, selected only by the dummy measure's metadata. Do not use `ThemeDataColor` for the placeholder because the same color ID can render blue or another visible color under a different report theme. Do not bind `[Ranking Development Color]` to `dataPoint.fill`.
6. Add `[Item Filter] = 1` as a saved `filterConfig.filters[].filter` on the chart—not as a `general.filter` object.
7. Add native `slicer` visuals for both parameter tables. Configure items as numeric input; configure pages as horizontal with `strictSingleSelect: true`; add `[Page Filter] = 1` to the page slicer’s `filterConfig` so invalid pages disappear.

## Validate

- Parse every changed JSON and verify schema-version compatibility.
- Confirm both parameter tables have no relationships and that all TMDL references resolve.
- Confirm `[Item Filter] = 1` is an applied chart filter and `[Page Filter] = 1` is an applied page-slicer filter.
- Test changing items per page, page 1, a later page, the final partial page, and ranks tied at the page boundary. Invalid pages must disappear from the slicer.
- Confirm `[Dummy]` uses `dynamicLabelValue`, displays the ranking label inside its transparent lane, and keeps `enableBackground: true` when the light label pill is required.
- Confirm the wildcard `labels.color` selector receives `[Ranking Development Color]`; the wildcard conditional-format object must not be under `dataPoint`.
- Confirm the `[Dummy]` `dataPoint` object has `transparency: 100D`, has no conditional color measure, and remains invisible under the active report theme.
- Parse every file in `templates/` as JSON and confirm each template token is documented or self-explanatory before publishing the skill.
- Reopen the report in Power BI Desktop and verify dynamic labels, colors, page filtering, and axis sizing.
