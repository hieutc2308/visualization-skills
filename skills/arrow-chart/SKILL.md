---
name: arrow-chart
description: Build a native Power BI period-over-period arrow or trend chart from a line chart, split positive and negative marker series, explicit error-bar bounds, midpoint custom labels, and an optional single-select period slicer. Use when Codex needs to add an arrow chart, dumbbell-like change chart, quarter-over-quarter trend chart, or direction-colored before/after comparison to a PBIP report without custom visuals.
---

# Native Arrow Trend Chart

Build the visual from a native `lineChart`. Use invisible line strokes, marker-only previous-period series, explicit error-bar bounds for the arrow shafts, and a hidden midpoint series for the growth labels.

## Discover before editing

1. Resolve the `.pbip` pointer and its same-named `.Report` and `.SemanticModel` folders.
2. Read `definition.pbir`, `report.json`, `pages/pages.json`, the destination page files, `model.tmdl`, `relationships.tmdl`, the fact/category table TMDL, the calendar TMDL, and the measure-table TMDL.
3. Identify:
   - a category column;
   - a numeric base measure;
   - a related, contiguous date table;
   - a quarter label and numeric quarter sort key, or permission to add them;
   - an existing dedicated measure table.
4. Reuse compatible calendar and measure objects. Do not create a disconnected period slicer for this pattern: the selected period must filter the related calendar.
5. Generate fresh page, visual, filter, lineage, and model-object IDs. Never copy IDs from a reference PBIP or these templates.

## Reference templates

- Read `templates/model-pattern.tmdl` before adding calendar columns or measures. Replace table, column, measure, format, padding, folder, and lineage tokens. Add the measures to the existing dedicated measure table when possible.
- Read `templates/arrow-trend-chart.visual.json` before creating the native line chart. Replace page-independent IDs, entity/property/query-reference tokens, titles, colors, and layout values. Keep selector `metadata` identical to the final projection `queryRef`.
- Read `templates/quarter-slicer.visual.json` when the page needs an explicit current-quarter selector. Replace the calendar, field, query-reference, filter, default-value, title, and layout tokens. Omit the saved `general.filter` block when the destination should open without a persisted selection.

Treat the templates as structural references, not files to copy verbatim. Parse each rendered JSON file and confirm no `<TOKEN>` remains.

## Build the model

1. Add a numeric quarter sort column and a human-readable quarter label to the related calendar only when equivalent columns do not exist. Sort the label by the numeric key.
2. Create all visual measures in the dedicated measure table and set `displayFolder` to the visual name exactly.
3. Use the destination base measure for current-period and previous-period values. Prefer the selected numeric quarter key pattern in `templates/model-pattern.tmdl`; it defaults to the latest available quarter when the slicer is cleared and avoids ambiguous multi-quarter comparisons.
4. Split the previous-period marker and current-period bound values into positive and negative measures with `IF`. Return `BLANK()` for the opposite direction and for ties.
5. Calculate the midpoint with `DIVIDE ( Current + Previous, 2 )`.
6. Build a text growth label from `( Current - Previous ) / Previous`. Return `BLANK()` when the previous value is blank or zero. Do not use ordinary spaces or `UNICHAR ( 160 )` for horizontal padding because the native label renderer can collapse or trim them. Use the verified five-character padding unit from `templates/model-pattern.tmdl`—`U+200F`, `U+200F`, `U+200E`, space, `U+200E`—and repeat it 14 times as the reference starting point. Tune only after rendering.
7. Format every new or modified DAX expression according to the SQLBI DAX Style Guide. Use fenced TMDL for every measure, including simple expressions, with the required blank indented line immediately after `= ````.

## Build the report page

1. Add a fresh 1280-by-720 page and register it in `pages/pages.json`.
2. Add the line chart from `templates/arrow-trend-chart.visual.json`:
   - bind the category column to `Category`;
   - bind previous-negative, previous-positive, and midpoint measures to `Y`;
   - bind the current-period measure to `Tooltips` so it is available for sorting;
   - sort by the current-period measure in the intended direction.
3. Set global `lineStyles.strokeWidth` to `0` and show markers. Color the negative previous marker red and the positive previous marker green. Hide the midpoint marker.
4. Enable error bars per directional series:
   - previous-positive uses the current-positive measure as `upperBound`;
   - previous-negative uses the current-negative measure as `lowerBound`;
   - use `error.errorRange` with `dataViewWildcard.matchingOption: 0` and `highlightMatching: 1`;
   - use matching red/green bar colors, zero border size, and the saved triangle marker shape;
   - set `labelShow` to `true` for both directional series, `labelFormat` to `absolute`, font size to `8D`, background to the series color, and background transparency to `95L`.
5. Enable labels only for the midpoint series. Bind `labels.dynamicLabelValue` to the text growth-label measure with `dataViewWildcard.matchingOption: 1` and `highlightMatching: 1`. Hide the value-axis title and axis; hide the legend.
6. Add the quarter slicer when the report lacks an equivalent page/filter context. Configure it as a basic single-select slicer sorted by the quarter sort key. Persist a default only when the page must open in a deterministic comparison state.
7. Keep all visuals within the page bounds and leave enough horizontal spacing for the custom labels.

## Validate

- Parse every changed report JSON file and every JSON template.
- Confirm the page ID appears once in `pages/pages.json` and the active page is intentional.
- Confirm all chart projections, selector metadata, error-bound measures, slicer fields, and sort fields resolve to destination model objects.
- Confirm positive and negative series are mutually exclusive, ties are blank, previous zero produces a blank label, and clearing the slicer falls back to the latest quarter.
- Confirm the positive error range has only an upper bound and the negative error range has only a lower bound.
- Confirm both directional error-series selectors have `labelShow: true`, `labelFormat: absolute`, and matching label-background colors.
- Confirm only the midpoint series receives the custom growth label.
- Confirm every new measure has fenced, multi-line DAX, a fresh lineage tag, and the exact visual display folder.
- Open the PBIP in Power BI Desktop when available. Verify arrow direction, marker colors, label placement, sorting, quarter selection, and that no connecting trendline is visible.
