---
name: line-chart-highlight-slider-range
description: Create or modify Power BI PBIP line charts with a user-adjustable continuous date window selected by a Between slider. Use when adding a disconnected slider range slicer, start/end reference-line shading, or a continuous range highlight to a PBIP report; also use when reverse-engineering an existing PBIP visual into a reusable visualization pattern.
---

# PBIP Slider Range Highlight

Create an adjustable highlighted window with a disconnected date slicer and X-axis reference lines. The baseline pattern has one value series only: do not use a visual calculation or data-label helper series unless the user explicitly asks for them. Explicitly hide X- and Y-axis titles unless the user requests titles. Use a smooth line and a 110 px-high slicer by default so the Between slider remains visible.

## DAX formatting

Format every new or modified DAX expression according to the [SQLBI DAX Style Guide](https://docs.sqlbi.com/dax-style/dax-format) before writing TMDL. Never write compact one-line DAX. Use the SQLBI DAX Formatter `format_dax` tool to format and validate each expression when it is available; otherwise, apply the guide manually: use spaces around operators, one argument per line for multi-argument functions, and four-space indentation with aligned closing parentheses.

Store every measure, including a simple `MIN` or `MAX`, in this exact fenced TMDL layout. The line immediately after the opening fence must be blank and contain three tabs, matching the verified PBIP reference. Never put the DAX expression on the `measure` declaration line.

```tmdl
	measure '<Name>' = ```
			
			<DAX body>
			```
		formatString: <format>
		lineageTag: <fresh GUID>
		displayFolder: <Visual Name>
```

Create or reuse a dedicated measure table. Put every measure created for this range-highlight visual in a `displayFolder` named exactly after that visual; do not store the measures in the fact, calendar, or disconnected slicer table.

## Reverse-engineer first

1. Inspect the PBIP's `SemanticModel/definition/tables/*.tmdl`, `model.tmdl`, and—when modifying an existing page—the target page's `visuals/*/visual.json`.
2. When creating a new page, inspect comparable existing report pages instead. There is no target-page visual to reverse-engineer yet; use the templates in `templates/` as a structural reference only.
3. Record the existing page size, visual positions, tables, date columns, measures, and report naming convention.
4. Preserve the project's current schema version and JSON/TMDL conventions. Power BI Desktop can upgrade schema versions when it saves; treat its saved files as the source of truth.
5. Derive unique visual, filter, and lineage IDs; never copy IDs from another project or from the templates.
6. Validate every changed visual JSON file and reopen the PBIP in Power BI Desktop to verify rendering.

## Reference templates

`templates/slicer.visual.json` and `templates/line-chart.visual.json` show the required visual-object structure for a new-page implementation. Replace every `<TOKEN>` before use, including visual names, filter names, model object names, and initial dates.

The templates use adjustable default canvas positions and dimensions. Adapt these to the destination page; preserve the destination PBIP's schema version and object conventions over the templates whenever they differ.

## Model discovery and setup

1. Find an existing date/calendar table first. Prefer its day-level date column for the slicer and a month-end/date axis column for the line chart.
2. Find an existing measure table first. Put `Window Start Date` and `Window End Date` there.
3. Find an existing value measure. Do not create a duplicate measure if one already exists.
4. If no calendar table exists, create a dedicated calendar table from the fact table's date column. If no measure table exists, create one before adding helper measures.
5. Create a disconnected calculated slicer table from `VALUES(<calendar>[<date>])`; do not create a relationship from it.
6. Add these measures:

```dax
Window Start Date =

MIN ( '<Slicer Table>'[Date] )

Window End Date =

MAX ( '<Slicer Table>'[Date] )
```

## Report pattern

1. Add a standalone slicer visual using `<Slicer Table>[Date]`, with `mode` set to `Between`. A saved report may include `startDate`, `endDate`, and the corresponding `general.filter`; preserve or set those only as the initial selection, not as a fixed chart filter.
2. Place the slicer fully inside the page bounds, use a height of at least 110 px, and give it a visible title such as `Highlight date range`.
3. Add a line chart with the selected month/date axis and existing value measure. Set `lineStyles.lineChartType` to `smooth` unless the user explicitly requests linear interpolation.
4. Add `Window Start Date` and `Window End Date` to tooltips.
5. Add two X-axis reference lines whose `value.expr` refers directly to the measures:
   - End: `[Window End Date]`, shaded and behind the line with transparency around `85D`.
   - Start: `[Window Start Date]`, shaded `before`, solid white and behind the line. This masks the area before the selected window so it remains white.
6. Keep the legend hidden. Set both `valueAxis.showAxisTitle` and `categoryAxis.showAxisTitle` to `false`; do not remove the axes.
7. Do not add `NativeVisualCalculation`, `Data Labels Window`, or a secondary Y series unless explicitly requested.

## New-page workflow

1. Generate a fresh page ID and add it to `Report/definition/pages/pages.json`.
2. Create `Report/definition/pages/<PAGE_ID>/page.json` using the destination report's page schema and dimensions.
3. Generate fresh visual container names and filter IDs; create the slicer and line-chart `visual.json` files under that page.
4. Start from the reference templates only after replacing all tokens. The template IDs are placeholders, never valid values to reuse.
5. Adjust the position, width, height, and tab order after the visual renders in Power BI Desktop.

## Validation

- The slicer is visible and adjusts both date inputs.
- The slicer table has no relationship to the model.
- Moving either slicer bound moves both reference lines.
- The selected interval is highlighted; the area before it is white, not theme-colored.
- JSON parses successfully and all field references resolve to the chosen model objects.
