---
name: line-chart-highlight-multi-period
description: Create or modify Power BI PBIP visuals that let users select multiple individual calendar dates in a disconnected multi-select list slicer and display them as background highlights behind a line or column chart. Use when a PBIP needs a Select highlight dates list slicer, a disconnected selected-date table, dynamically scaled highlight measures, line-and-column highlights, or the stepped-line/error-bar workaround for column foregrounds.
---

# PBIP Multiple Period Highlight

Create selectable individual-date highlights from a completed PBIP pattern. Always use the disconnected **Select highlight dates** list slicer; do not create a predefined-period toggle, period flags, or a switch table.

- Use the line foreground pattern for a line over background highlight columns.
- Use the column foreground pattern only when columns must remain the foreground; it uses stepped highlight areas and error bars as the columns.

## Discover before editing

1. Read `SemanticModel/definition/model.tmdl`, `relationships.tmdl`, relevant table TMDL files, `Report/definition/report.json`, target `page.json`, and existing `visuals/*/visual.json`.
2. Record the report schema versions, canvas size, existing date table, date-to-fact relationship, value measure, measure table, page layout, and naming conventions.
3. Reuse a complete day-grain date dimension and a measure table when present. Never create a relationship to the selected-date table.
4. Generate fresh page, visual, filter, and lineage IDs. Do not copy reference IDs, default filters, exact colors, titles, or positions.

## DAX formatting

Format every new or modified DAX expression according to the [SQLBI DAX Style Guide](https://docs.sqlbi.com/dax-style/dax-format) before writing TMDL. Never write compact one-line DAX. Use the SQLBI DAX Formatter `format_dax` tool to format and validate each expression when it is available; otherwise, apply the guide manually: use spaces around operators, one argument per line for multi-argument functions, and four-space indentation with aligned closing parentheses.

Store every measure in this exact fenced TMDL form, even when its DAX body is only one expression. The line after the opening fence is a required blank line containing three tabs; it preserves the formula-bar line break after the measure name. Never write DAX on the `measure` declaration line.

```tmdl
	measure '<Name>' = ```
			
			<DAX body>
			```
		formatString: <format>
		lineageTag: <fresh GUID>
		displayFolder: <Visual Name>
```

Create or reuse a dedicated measure table. Put every measure created for this multiple-date-highlight visual in a `displayFolder` named exactly after that visual; do not store the measures in the fact, calendar, or disconnected selected-date table.

## Model pattern

1. Always use a separate disconnected calculated date table:

```dax
Selected Highlight Dates = VALUES ( '<Date Table>'[<Axis Date>] )
```

Never relate this table to the fact table or date table.

2. Add these measures to the existing measure table. Replace every token.

```dax
Highlight Max =

MAXX ( ALLSELECTED ( '<Date Table>'[<Axis Date>] ), [<Value Measure>] ) * 1.1

Highlight Min =

MINX ( ALLSELECTED ( '<Date Table>'[<Axis Date>] ), [<Value Measure>] ) * 1.1

Highlight Selected Dates =

IF (
    ISFILTERED ( 'Selected Highlight Dates'[Date] )
        && SELECTEDVALUE ( '<Date Table>'[<Axis Date>] )
            IN VALUES ( 'Selected Highlight Dates'[Date] ),
    [Highlight Max],
    BLANK ()
)

Highlight Date Color =

IF ( NOT ISBLANK ( [Highlight Selected Dates] ), "#DFF9EE", "rgba(0,0,0,0)" )

Highlight Selected Dates Zero =

COALESCE ( [Highlight Selected Dates], 0 )
Dummy Zero =

0
```

For negative value domains, create a negative highlight measure that returns `[Highlight Min]` on selected dates and set both axes explicitly to `Highlight Min` / `Highlight Max`.

## Report pattern

1. Add a native `listSlicer` using `Selected Highlight Dates[Date]`, sorted ascending with `singleSelect: false`, titled **Select highlight dates**. Keep it disconnected and use `templates/selected-date-list-slicer.visual.json` as the structural reference.
2. Use the day-level date column on the category axis and sort ascending. Apply the same report/page filters to the chart as the foreground measure.
3. For a line foreground, use `lineClusteredColumnComboChart`: bind a combined highlight measure to `Y` (columns) and the value measure to `Y2` (line). Set category inner padding to `0`, hide axis titles/gridlines/legend, set a smooth line, and keep the highlight columns behind the line. Bind a conditional-format color measure to the highlight data point when period-specific colors are needed.
4. For a column foreground, use `lineClusteredColumnComboChart`: bind the actual value to `Y` and zero-returning highlight measures to `Y2`. Set the highlight lines to stepped with zero-width/hidden strokes and visible shaded areas. Use the actual value series' error bar with lower bound `[Dummy Zero]`, upper bound `[<Value Measure>]`, no markers, and a wide bar to render the foreground columns.
5. Use a light, muted highlight color and keep its opacity lower than the foreground data. Do not add visual calculations or a relationship from the selected-date table.

## Templates

- Read `templates/line-highlight.visual.json` for the line foreground structure.
- Read `templates/column-highlight.visual.json` for the stepped-area and error-bar workaround.
- Read `templates/selected-date-list-slicer.visual.json` for the required multi-select list selector. Its `general.filter` is optional initial state; generate new initial values only when wanted.

Replace all `<TOKENS>`, then adapt the object names to the destination report schema. Templates omit page filters, visual-container chrome, and extra format objects intentionally.

## Validate

- Parse every changed JSON and confirm its schema version matches the destination PBIP.
- Confirm each visual field and each measure reference resolves in TMDL.
- Confirm the selected-date table occurs in no relationship.
- Test no selection and multiple selections. Highlights must appear only on selected axis dates and scale with the visible value range.
- Confirm category padding is zero for the line foreground and that the column foreground has shaded stepped areas plus visible error-bar columns.
- Reopen in Power BI Desktop and verify the highlights render behind the foreground data without clipping.
