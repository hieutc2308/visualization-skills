---
name: bar-chart-period-variance-label
description: Build or modify Power BI PBIP reports with a native bar/column period-variance visual implemented as a line-and-clustered-column combo chart that compares two slicer-selected periods, highlights their columns, extends horizontal value lines into a right-side placeholder category, connects them with direction-aware error bars, and shows dynamic absolute and percentage variance labels. Use for year-over-year or period-over-period variance callouts without custom visuals.
---

# Bar Chart Period Variance Label

Build the verified native `lineClusteredColumnComboChart` pattern as one dependency chain: disconnected period selection -> terminal blank axis category -> selected-column color -> start/end horizontal lines -> mutually exclusive positive/negative error bars -> multi-line variance labels.

## Discover before editing

1. Resolve the `.pbip` pointer and confirm its referenced `.Report` folder and sibling `.SemanticModel` folder both exist.
2. Read `definition.pbir`, `report.json`, `pages/pages.json`, the destination page files, `model.tmdl`, `relationships.tmdl`, the fact/calendar TMDL, and the dedicated measure-table TMDL.
3. Identify a numeric period key, a related base metric, a dedicated measure table, the saved report schema versions, and the intended numeric format.
4. Choose the axis strategy:
   - Extend a dedicated related calendar through one extra period and blank only its terminal display label when that change cannot affect other visuals.
   - Otherwise create the isolated disconnected axis from `templates/model-pattern.tmdl` and evaluate the base metric with `TREATAS`. Prefer this branch in shared demo models.
5. Create or reuse a second disconnected selection table containing only real periods. Never relate the selection table to the model.
6. Generate fresh page, visual, filter, lineage, partition, and model-object IDs. Never reuse reference or template IDs.

## Reference templates

- Read `templates/model-pattern.tmdl` before creating the axis, selection table, or measures. Replace table, column, measure, format, folder, and fresh-ID tokens. Use its isolated-axis branch unless extending a calendar is explicitly safe.
- Read `templates/variance-combo-chart.visual.json` before creating the combo chart. Replace all ID, entity, property, query-reference, title, color, and layout tokens. Keep selector metadata equal to the final projection `queryRef`.
- Read `templates/period-slicer.visual.json` before creating the native Between slicer. Replace the selection field, query reference, optional saved bounds/filter, and layout tokens. Remove `general.filter` when the page should open without persisted bounds.

Treat templates as structural references, not files to copy verbatim. Parse rendered JSON and confirm no `<TOKEN>` remains.

## Build the model

1. Make the axis expose one row per real period plus exactly one terminal placeholder. Sort the display label by the numeric period key and render the placeholder label as `BLANK()`.
2. Keep the selection table disconnected and exclude the placeholder period from it.
3. Create all visual measures in the dedicated measure table with `displayFolder` exactly equal to the visual name.
4. Create selected-start and selected-end values from `MIN` and `MAX` of the disconnected selection. No selection therefore compares the full available range; one selection produces a zero-period comparison.
5. Return the base metric only for real axis periods. Extend the start line from the selected start through the placeholder and the end line from the selected end through the placeholder.
6. Return the positive error endpoint only at the placeholder when end value is greater than or equal to start value. Return the negative endpoint only when end value is lower. Bind both to the same explicit lower bound: the start-line measure.
7. Create separate absolute and percentage text-label measures. Handle blank or zero start values explicitly; never expose divide-by-zero text.
8. Format every new or modified DAX expression according to the SQLBI DAX Style Guide. Use fenced TMDL for every measure, including simple expressions, with the required blank three-tab line immediately after `= ````.

## Build the report page

1. Add a fresh 1280-by-720 page and register it once in `pages/pages.json`.
2. Add the native Between slicer from `templates/period-slicer.visual.json`. Keep it disconnected and allow range selection. Persist valid start/end values only when a deterministic opening state is required.
3. Add the chart from `templates/variance-combo-chart.visual.json`:
   - bind the blankable, sorted display label to `Category` and keep `showAll: true`;
   - bind the axis-period base measure to `Y`;
   - bind end line, start line, negative endpoint, and positive endpoint to `Y2` in that order.
4. Bind selected-column conditional fill to the chart's `dataPoint.fill` wildcard with `matchingOption: 1`; do not substitute label color or a series selector.
5. Hide both value axes and the legend. Keep reference lines thin, hide error-series strokes, and hide error markers.
6. Enable explicit error ranges on both endpoint series. Use the start-line measure as `lowerBound`, the `Rows`/`Category` selector from the template, and `highlightMatching: 1`.
7. Enable multi-line data labels only for the direction-active endpoint series. Bind the absolute text to `labels.dynamicLabelValue` and the percentage text to `labels.dynamicLabelDetail` with wildcard `matchingOption: 1`.
8. Keep the slicer above the chart in z-order and every visual within canvas bounds. Grouping is optional and not behavioral.

## Validate

- Parse every changed JSON file and every JSON template.
- Confirm the new page appears once in `pages/pages.json` and all visual positions stay within 1280 by 720.
- Confirm all projections, formatting-selector metadata, conditional-format measures, dynamic-label measures, and explicit error bounds resolve to model objects.
- Confirm the selection and isolated-axis tables have no relationships; the placeholder appears only on the axis.
- Confirm every new measure has fenced multi-line DAX, a fresh lineage tag, and the exact visual display folder.
- Test cleared selection, one period, two periods, equal endpoints, a positive change, a negative change, and a blank/zero start value.
- Open the PBIP in Power BI Desktop when available. Verify all bars remain visible, only selected endpoints highlight, reference lines reach the right margin, exactly one direction bar appears, and both variance labels update.
