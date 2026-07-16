---
name: pbip-native-box-plot
description: Create or modify Power BI PBIP reports with a native box-and-whisker plot built from a line and stacked-column combo chart, DAX quartile measures, marker-only average/minimum/maximum series, and explicit min-to-max error bars. Use for non-negative numeric distributions when a custom visual is unavailable and categories must be compared by median, interquartile range, range, and average.
---

# PBIP Native Box Plot

Build the verified native `lineStackedColumnComboChart` pattern: stack an invisible Q1 base plus Q1-to-median and median-to-Q3 segments, then overlay marker-only average, minimum, and maximum series with an explicit minimum-to-maximum error range.

## Discover before editing

1. Resolve the `.pbip` pointer and confirm its referenced `.Report` folder and sibling `.SemanticModel` folder both exist.
2. Read `definition.pbir`, `report.json`, `pages/pages.json`, the destination page and relevant visuals, `model.tmdl`, `relationships.tmdl`, and the source and measure-table TMDL files.
3. Select one categorical column and one row-level, non-negative numeric column. Confirm the category filters the numeric table through an active relationship when they are in different tables.
4. Reuse a dedicated measure table. If none exists, create one and add it to `model.tmdl` before adding measures.
5. Inspect report-, page-, and visual-level filters that shape the distribution. Preserve only intentional destination filters; never copy a reference outlier cutoff or saved year.
6. Generate fresh page, visual, filter, lineage, and partition IDs. Never reuse template or reference IDs.

Do not use this stacked-base pattern for distributions that cross below zero. Use another box-plot implementation or redesign the baseline first.

## Reference templates

Read every template used for the implementation:

- `templates/box-plot.visual.json` contains the exact category, stacked-column, marker-only line, aligned-axis, transparent-base, and explicit error-range structure.
- `templates/year-slicer.visual.json` contains the optional context slicer from the finalized reference without a saved selection.
- `templates/model-pattern.tmdl` contains the nine statistical measures in required fenced TMDL form.

Replace every `<TOKEN>`, including schema URLs, IDs, entities, properties, query references, display names, colors, positions, titles, formats, and folder names. Keep each model `Property` consistent with its saved `queryRef`. Preserve the error-range selector's `Rows` and `Category` roles and `highlightMatching: 1` unless a saved destination visual proves a newer equivalent.

Omit the year-slicer template when no context slicer is requested. If included, keep the verified native `slicer` with `data.mode: Basic`, ascending year sort, orientation `0D`, default multi-select behavior, and no saved selection. Bind a destination year column; set single-select explicitly only when requested, and add a saved `general.filter` only when a valid default is explicitly required. Test no selection, one year, and multiple years.

## DAX and TMDL rules

Format all DAX according to the SQLBI DAX Style Guide. Use multi-line expressions, spaces around operators, four-space indentation, and aligned closing parentheses. Use the SQLBI formatter when available.

Create these measures in a `displayFolder` named exactly after the visual:

- average, minimum, maximum, Q1, median, and Q3;
- lower box height = median minus Q1;
- upper box height = Q3 minus median;
- Y-axis maximum = maximum times a padding factor such as `1.1`.

Write every measure in this fenced TMDL form. Preserve the blank line containing three tabs immediately after the opening fence.

```tmdl
	measure '<Name>' = ```
			
			<DAX body>
			```
		formatString: <format>
		lineageTag: <fresh GUID>
		displayFolder: <Visual Name>
```

## Report pattern

1. Add the Q1 base, lower box height, and upper box height to `Y` in that exact order. Give the Q1 base an invisible display name and `dataPoint.transparency: 100D`; do not assume a theme color matches the canvas.
2. Add average, minimum, and maximum to `Y2`. Set the global line stroke width to zero and enable markers. Use a circle for average and horizontal-dash markers for minimum and maximum.
3. Enable `objects.error` on the maximum series. Bind explicit, non-relative lower and upper bounds to the minimum and maximum measures using the category wildcard selector from the template.
4. Set both primary and secondary axes to start at zero and end at the same dynamic Y-axis maximum. Hide the secondary axis so columns and markers share one scale.
5. Use two related shades for the lower and upper box halves. Their boundary is the median; do not add a redundant median line unless requested.
6. Sort by Q1, median, or category according to the analytical goal. Keep every visual inside the page canvas and add the page ID to `pages.json`.
7. Remove formatting selectors that target missing measures or measures not projected by the visual. Do not copy stale authoring residue.

## Validate

- Parse all changed JSON and every JSON template.
- Confirm no `<TOKEN>` remains in the destination PBIP.
- Confirm all measure and column references resolve and each new measure has fenced TMDL, a fresh lineage tag, and the visual display folder.
- Confirm Q1 is the first `Y` projection and is explicitly 100% transparent; confirm the two box-height measures follow it.
- Confirm average, minimum, and maximum are the only `Y2` projections and every formatting selector targets a projected query reference.
- Confirm the maximum series owns the explicit error range, lower bound is minimum, upper bound is maximum, and the selector keeps `Rows`, `Category`, and `highlightMatching: 1`.
- Confirm both axes use the same zero start and dynamic maximum and the secondary axis is hidden.
- Test categories with repeated values, filters, a single row, blanks, and no data. Reopen in Power BI Desktop and verify the box halves, median boundary, average marker, whiskers, slicer behavior when included, and canvas layout.
