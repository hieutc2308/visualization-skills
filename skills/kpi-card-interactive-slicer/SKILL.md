---
name: kpi-card-interactive-slicer
description: Build or modify Power BI PBIP reports with a row of native KPI cards that behaves as a single-select metric slicer by layering a transparent advanced slicer over a new-card visual, then drives a dependent chart through a disconnected field parameter and dynamic DAX. Use for clickable KPI or metric cards that switch another visual without bookmarks or custom visuals.
---

# KPI Card Interactive Slicer

Build the verified native dependency chain as one feature: four current/prior KPI pairs -> disconnected field parameter -> transparent single-select `advancedSlicerVisual` over a `cardVisual` -> parameter-driven detail chart.

## Discover before editing

1. Resolve the `.pbip` pointer and confirm its same-named `.Report` and sibling `.SemanticModel` folders.
2. Read `definition.pbir`, `report.json`, `pages/pages.json`, the destination page, `model.tmdl`, `relationships.tmdl`, the fact/date tables, and the dedicated measure table.
3. Select two to four current KPI measures plus matching prior-period measures. Confirm every pair returns data under the intended year/date filters; do not copy `HASONEVALUE` gates that blank the default page.
4. Identify a categorical time field and numeric sort field for the detail chart. Add or repair `sortByColumn` when month labels would otherwise sort alphabetically.
5. Reuse the existing measure table. Put every newly created visual measure in `displayFolder: KPI Card Interactive Slicer`.
6. Generate fresh page, visual, reference-label field, lineage, partition, and model-object IDs. Never reuse reference or template IDs.

## Reference templates

- Read `templates/model-pattern.tmdl` before creating the field parameter or dynamic measures. Replace table, column, metric, title, format, and fresh-ID tokens. Keep the parameter table disconnected.
- Read `templates/kpi-card.visual.json` before creating the visible card layer. Replace measure entities/properties, query references, labels, reference-label IDs, colors, fonts, and positions.
- Read `templates/invisible-card-slicer.visual.json` before creating the click-capture layer. Replace parameter fields, the persisted default selection, IDs, and position. Keep its geometry identical to the card.
- Read `templates/metric-line-chart.visual.json` before creating the dependent chart. Replace the time category, parameter placeholder, dynamic measures, selectors, IDs, title, and position.

Treat templates as structural references. Parse rendered JSON, confirm no `<TOKEN>` remains, and verify every selector `metadata` equals an active projection `queryRef`.

## Build the model

1. Create a field-parameter table with one row per card. Keep the display column sorted by its hidden order column and grouped by the hidden fields column.
2. Add `ParameterMetadata` version 3, kind 2 to the hidden fields column. Use `NAMEOF` for every parameter target.
3. Do not add relationships from the parameter table.
4. Reuse or create current and prior-period KPI measures. Handle blank and zero prior values explicitly in percentage-change measures.
5. Create one conditional-color measure per change using business polarity: favorable `#6A994E`, neutral/blank `#808080`, and unfavorable `#BC4749`. Reverse the sign mapping for inverse KPIs such as cost, defects, or churn.
6. Create selected-current and selected-prior `SWITCH` measures keyed by the parameter order, a maximum-point measure at the chart grain, an axis-maximum measure, a zero baseline, and a dynamic title.
7. Choose KPIs with a common numeric format when the destination compatibility level is below 1601. At 1601 or later, a `FormatStringDefinition` can switch currency/count formats by parameter order; do not upgrade compatibility without explicit approval. The saved reference uses one currency format for its dynamic helper measures even though one selectable KPI is a quantity.
8. Format every new or modified DAX expression to the SQLBI DAX Style Guide. Use fenced multi-line TMDL for every measure, including constants, with the required blank three-tab line immediately after `= ````.

## Build the report page

1. Add a page using the destination report's schema and canvas size. Keep every visual within bounds.
2. Add the visible `cardVisual` with one tile per current KPI. Give each tile a `Last Year` reference label and a `% Change` reference label whose value color uses the matching conditional-color measure.
   - Size the card from rendered content, not by proportional canvas scaling alone. Four tiles with a callout, category label, and two tabular reference labels need enough height to show both reference rows; start near 210 pixels on a 1280-by-720 page and adjust after rendering.
   - Set the current callout's `labelDisplayUnits` and the default reference value's `valueDisplayUnits` to `0D` so large current and prior values automatically render as K, M, or B. Override each `% Change` reference-label selector with `valueDisplayUnits: -1D` so percentage values are never magnitude-scaled.
3. Add the `advancedSlicerVisual` at exactly the same x, y, width, and height as the card, with a higher z-order:
   - bind the parameter display column;
   - set one row and one column per KPI;
   - hide tile fill, values, selection icons, title, and container background;
   - enable `strictSingleSelect`;
   - show only the selected outline in `#024AB2` at weight 3;
   - keep unselected rest outlines hidden and preserve hover/pressed outlines.
   - calibrate `visualContainerObjects.padding` against the rendered card tile boundary. The destination Demo needs 18 pixels on all sides; retaining the source's small container padding makes the blue outline wrap outside the white card tile even when the two visual containers have identical geometry.
4. Persist an optional opening choice with `general.filter` against the hidden parameter fields column, not the display label. Omit the filter when no default is wanted.
5. Add the detail `lineChart`. Bind the categorical time field, selected-prior measure, one field-parameter projection, and the maximum-point measure.
6. Style the current series as a smooth blue line, the prior series as a light 80%-transparent area, and the maximum point as a 10-pixel blue marker with a blue-background label. Duplicate current-series formatting selectors for every field-parameter target; a selector saved only for the opening metric will not follow a different selected measure.
7. Bind the value-axis end to the dynamic axis maximum. When matching the saved reference peak guide, preserve its serialized explicit order (`lowerBound` = maximum point, `upperBound` = zero baseline) and hide error markers. Duplicate the enabled/error-range selector pair for every parameter target. The property names are counterintuitive, so only normalize the order after a Power BI Desktop render proves the destination requires it.
8. Put any rounded chart background shape below the chart. In shape JSON, place `fill.fillColor` in an entry with `selector.id: default` and keep `fill.show` in a separate entry; combining them can make Power BI ignore the explicit color and render the theme accent blue. Apply the same selector pattern to `outline.lineColor`. Grouping is optional; z-order and identical card/slicer geometry are behavioral.

## Validate

- Parse every changed and template JSON file.
- Confirm the page is registered exactly once and all visuals fit the canvas.
- Confirm the card and slicer positions match exactly and the slicer has the higher z-order.
- Confirm the selected outline follows the white tile boundary on every card, not merely the outer slicer container.
- Confirm every tile shows both `Last Year` and `% Change` without clipping or ellipsis at the destination canvas size.
- Confirm the advanced slicer is strict single-select, visually transparent, and uses the hidden field-parameter identity for saved selection.
- Confirm every model projection, field-parameter target, formatting selector, conditional-color expression, and error bound resolves.
- Confirm the parameter table has no relationship and test no selection, each single selection, and attempted multi-selection.
- Confirm current/prior values under the default page, explicit year filters, and other date filters.
- Open the PBIP in Power BI Desktop when available. Verify every card remains readable, clicking each card moves the blue outline and switches the chart, prior values remain visible, and month labels sort chronologically.
