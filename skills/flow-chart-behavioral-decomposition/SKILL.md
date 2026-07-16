---
name: flow-chart-behavioral-decomposition
description: Build a native Power BI three-step flow or behavioral decomposition chart in PBIP using a column chart with ribbon bands, transparent spacing and label anchors, and dynamic total-parent-leaf labels. Use when a report must show one metric flowing from Total to a small parent hierarchy and then to leaf categories without a custom Sankey visual.
---

# Flow Chart Behavioral Decomposition

Build the verified `columnChart` pattern as one dependency chain: disconnected step axis -> leaf, parent, total, and spacing measures -> ordered chart projections -> transparent label anchors -> ribbon bands and dynamic labels.

## Discover the destination

1. Resolve the `.pbip` pointer and confirm its sibling `.Report` and `.SemanticModel` folders.
2. Read `definition.pbir`, `report.json`, `pages/pages.json`, `model.tmdl`, the fact-table TMDL, the measure-table TMDL, and a current page/visual JSON.
3. Select one additive metric, one parent category, and leaves with exactly one parent each. If the source dimensions are many-to-many, create and document a deterministic leaf-to-parent mapping.
4. Keep the visual readable: prefer two to five parents and four to twelve leaves. Aggregate or exclude long tails only when the analytical intent permits it.
5. Reuse the existing dedicated measure table. Put every new measure in `displayFolder: Flow Chart Behavioral Decomposition`.

## Author the model first

1. Create a disconnected three-row step table containing `Step1`, `Step2`, and `Step3`; add a numeric sort column and sort `Step` by it. Do not add a relationship from this table.
2. Create one fenced measure per leaf, one measure per parent, and one total measure. Keep leaf order contiguous by parent.
3. Create three space measures: Step 1 is total divided by `2`; Step 2 is total divided by parent count plus `1`; Step 3 is total divided by leaf count.
4. Format every measure according to the SQLBI DAX Style Guide. Use this exact TMDL form for every measure:

```tmdl
	measure '<MEASURE_NAME>' = ```
			
			<DAX_BODY>
			```
		formatString: <FORMAT_STRING>
		displayFolder: Flow Chart Behavioral Decomposition
		lineageTag: <FRESH_GUID>
```

5. Add the step table to `model.tmdl`. Preserve existing table references and relationships.

## Build the chart

1. Start from [templates/flow-decomposition.visual.json](templates/flow-decomposition.visual.json). Read it before authoring the destination visual.
2. Bind the disconnected `Step` column to `Category`.
3. Place leaf measures in `Y`, ordered by parent. After each leaf, add a visual calculation restricted to `Step3` that returns the Step 3 space measure; use it as the leaf label anchor.
4. After each parent's leaves, add a visual calculation restricted to `Step2` that returns the Step 2 space measure; use it as the parent label anchor.
5. Add the Step 1 leading spacer first and the Step 2 leading spacer second. Add the total label anchor restricted to `Step1` last. Together, Step 1 uses two half-total helpers, Step 2 uses one leading helper plus one helper per parent, and Step 3 uses one helper per leaf; these counts make every column's helper height equal one total. Expose the three spacing measures in `Tooltips` so the visual calculations can reference them.
6. Set every spacer and label anchor to `fillTransparency: 100D`. Never depend on white or a theme color to hide a helper series.
7. Color leaf measures with related shades by parent. Enable `ribbonBands.show`; hide category/value axes, legend, totals, and tooltip.
8. Enable labels only for anchors. Bind each anchor's `labels.dynamicLabelValue` to the corresponding leaf, parent, or total measure using the anchor's exact `queryRef` metadata.
9. Generate fresh 20-character hexadecimal page/visual IDs, fresh filter IDs when used, and fresh model lineage GUIDs.

## Reference templates

- `templates/flow-decomposition.visual.json`: read when creating the native chart. Replace schema, visual/page IDs, step table/column, measure table, measure names, visual-calculation expressions, query references, titles, colors, and layout tokens. The two-parent/four-leaf example is structural. For every added leaf, duplicate its measure projection, Step 3 anchor, transparent `dataPoint` selector, label object, and visible color selector. For every added parent, also duplicate its Step 2 anchor, transparent selector, label object, and color family. Remove the same linked objects when reducing cardinality.
- `templates/model-pattern.tmdl`: read when adding the disconnected axis and model measures. Replace table/column/measure tokens, parent and leaf filters, divisors, format strings, and every GUID. Merge the measure declarations into the destination measure table; do not create a second measure table.

Require destination-schema compatibility and fresh identifiers. Do not copy reference-only `Budget`, `Metrics`, `Steps`, helper-table experiments, blank measures, relationships, or hidden projections.

## Validate

- Parse all changed JSON and confirm the page is registered exactly once.
- Confirm every active projection property and `queryRef` resolves to the destination model.
- Confirm projection order is leaf-contiguous by parent and every anchor's selector metadata matches its query reference.
- Confirm all anchors have explicit `100D` transparency and only real leaf measures receive visible colors.
- Confirm the step axis is disconnected, sorted Step1 -> Step2 -> Step3, and the space measures use destination parent/leaf counts.
- Confirm all new measures use fenced TMDL, SQLBI-style DAX, fresh GUIDs, and `displayFolder: Flow Chart Behavioral Decomposition`.
- Open the PBIP in Power BI Desktop and verify three proportional columns, flowing ribbons, total/parent/leaf labels, no visible spacer bars, no clipped labels, and no model or visual errors.
