---
name: line-chart-dynamic-labels-and-error-band
description: Create or modify Power BI PBIP line charts with threshold-driven data-label visibility, conditional positive/negative label colors, a matching symmetric forecast error band, and a disconnected numeric threshold slicer. Use when labels should appear only for material variances or outliers, when transparent RGBA label colors should suppress clutter, or when one user-selected tolerance must drive both labels and an error band.
---

# PBIP Dynamic Labels and Error Band

Build the verified native `lineChart` pattern in which one disconnected threshold controls both actual-series label visibility and a symmetric band around a comparison series.

## Discover before editing

1. Resolve the `.pbip` pointer and inspect its referenced `.Report` folder and sibling `.SemanticModel` folder.
2. Read `report.json`, `pages.json`, the destination `page.json`, relevant `visual.json` files, `model.tmdl`, `relationships.tmdl`, and all referenced table TMDL files.
3. Identify the date/category field, actual measure, forecast measure, dedicated measure table, report schema versions, and active theme. If no forecast data exists, create an explicitly simulated forecast as `[<Actual Measure>] * 1.2`.
4. Evaluate the actual measure at the chart's category grain and record its maximum before choosing the threshold parameter's maximum and increment. Never copy the range from the reference or use an arbitrary fixed maximum.
5. Reuse a suitable disconnected numeric parameter table when present. Otherwise create one with `GENERATESERIES`; do not relate it to the model. Prefer a calculated upper bound derived from the actual metric at model refresh when the source and grain support it.
6. Generate fresh page, visual, filter, lineage, and partition IDs. Never reuse IDs or saved values from the reference PBIP.

## Reference templates

Read every template used for the implementation:

- `templates/line-chart.visual.json` contains the two-series bindings, actual-series wildcard `labels.color`, forecast-series hidden labels, dashed comparison line, and forecast `error.errorRange` selector.
- `templates/threshold-slicer.visual.json` contains the disconnected numeric slicer and optional saved default.
- `templates/model-pattern.tmdl` contains the parameter table and four measures.

Replace every `<TOKEN>`, including schema URLs, IDs, model objects, query references, colors, numeric values, positions, and display-folder names. Preserve destination schema conventions. Keep the wildcard matching options unchanged unless a saved destination visual proves a newer equivalent: label color uses `matchingOption: 1`; error range uses `matchingOption: 0` plus `highlightMatching: 1`.

## DAX and TMDL rules

Format all DAX according to the SQLBI DAX Style Guide. Use multi-line expressions, spaces around operators, four-space indentation, and aligned closing parentheses. Use the SQLBI formatter when available.

Create or reuse a dedicated measure table. Put the selected threshold, actual, forecast, and label-color measures in a `displayFolder` named exactly after the visual. Keep the numeric parameter column in its own disconnected table.

Do not use DAX reserved words or function names as variable identifiers. In particular, do not use `Variance`; use an unambiguous name such as `DifferenceAmount` or `VarianceAmount`.

Write every measure in this fenced TMDL form. Preserve the blank line containing three tabs immediately after the opening fence.

```tmdl
	measure '<Name>' = ```
			
			<DAX body>
			```
		formatString: <format>
		lineageTag: <fresh GUID>
		displayFolder: <Visual Name>
```

Use this color-routing logic, adapting measure names and colors:

```dax
VAR ThresholdValue = [<Threshold Value Measure>]
VAR DifferenceAmount = [<Actual Measure>] - [<Forecast Measure>]
RETURN
    SWITCH (
        TRUE (),
        DifferenceAmount >= ThresholdValue, "<Positive Color>",
        DifferenceAmount <= -ThresholdValue, "<Negative Color>",
        "rgba(0,0,0,0)"
    )
```

Return a fully transparent color inside the tolerance band. Use an opaque supported CSS/hex color outside it. Keep the same threshold measure bound to the error-band delta so visual emphasis and label visibility cannot disagree.

## Report pattern

1. Add the actual and forecast measures to the native `lineChart` `Y` role and the date/category field to `Category`. Use the model's forecast when available; otherwise bind a clearly named simulated forecast measure defined as `[<Actual Measure>] * 1.2`.
2. Enable labels globally, hide them for the forecast series, and bind the color measure to actual-series `labels.color` with a data-view wildcard selector. Do not bind it to `dataPoint.fill`.
3. Bind the threshold measure to forecast-series `error.errorRange.symmetricalExplicit.delta`. Enable shading and suppress error bars when a clean tolerance band is desired.
4. Distinguish geometry from stroke: use `lineStyles.lineStyle: dashed` for the comparison line; do not confuse it with `lineChartType`.
5. Add a native `slicer` on the disconnected threshold column. Preserve `general.filter` only when a saved default is desired; otherwise rely on the threshold measure's `SELECTEDVALUE` fallback.
6. Add the page to `pages.json` and keep every visual inside the page canvas.

## Validate

- Parse all changed JSON and all JSON templates.
- Confirm all TMDL references resolve and the threshold table has no relationships.
- Confirm the threshold maximum is at least the observed maximum of the actual measure at the chart grain, rounded to a usable increment. For a refresh-time adaptive table, confirm the calculated-table expression groups at the same grain as the chart.
- Confirm every new measure uses fenced TMDL, a fresh lineage tag, and the visual display folder.
- Confirm every measure `formatString` matches a known-valid destination-model convention. Inspect the saved text for doubled or shell-escaped quotes; for example, reject malformed currency text such as `"$""#,##0.00`.
- Confirm `labels.color` targets the actual series with `matchingOption: 1`; reject a look-alike `dataPoint.fill` binding.
- Confirm `error.errorRange` targets the forecast series with the threshold measure and the verified wildcard selector.
- Test no slicer selection, the saved/default threshold, zero, and a high threshold. Labels inside the band must disappear; labels outside it must use the correct sign color; the band must resize with the same selection.
- Reopen the PBIP in Power BI Desktop and verify the slicer, line rendering, data labels, error shade, and canvas layout.
