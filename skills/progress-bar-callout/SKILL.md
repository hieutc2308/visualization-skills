---
name: progress-bar-callout
description: Build native Power BI continuous-line or stepped-dot progress bars with a floating percentage badge and triangle pointer, using a disconnected helper axis, native visual calculations, dynamic data labels, and error bars. Use when Codex needs to add a 0–100% progress, completion, status, KPI, or milestone visual to a PBIP report without a custom visual.
---

# Native Progress Bar Callout

Build the visual from a native `lineChart`. Use a disconnected numeric series for the horizontal axis, one fixed baseline measure, two native visual calculations, a dynamic label, and a percentage error bar for the pointer.

## Discover before editing

1. Resolve the `.pbip` pointer and its same-named `.Report` and `.SemanticModel` folders.
2. Read `definition.pbir`, `report.json`, `pages/pages.json`, the destination page files, `model.tmdl`, `relationships.tmdl`, the intended progress source, and the dedicated measure-table TMDL.
3. Identify a decimal progress measure whose result is bounded from 0 through 1. Reuse it when it already represents completion honestly.
4. Identify or create a dedicated measure table. Keep the helper axis and optional input table disconnected.
5. Generate fresh page, visual, lineage, filter, and model-object IDs. Never copy IDs from a reference PBIP or these templates.

## Choose the progress source

- **Real measure:** Reuse or create a destination-specific decimal completion measure. Round or quantize it to the same increment as the helper axis because the callout visual calculation uses exact equality.
- **Demonstration/control:** When the model has no defensible completion metric, add a disconnected single-select input table with the same series as the helper axis. Create the progress measure with `SELECTEDVALUE` and a saved default. Do not mislabel an unrelated financial ratio as progress.

The saved reference uses 0.1 through 1.0 for ten visible steps. Start at 0 only when a 0% callout is required. Use 0.01 in both the helper and input series for whole-percentage precision, recognizing that the stepped variant will then show roughly 100 markers. When one page needs a fine-grained continuous bar and a ten-dot stepped bar, use separate disconnected helper axes and quantize each bound progress measure to its own increment. Never change an axis increment without changing its bound progress/input granularity.

## Reference templates

- Read `templates/model-pattern.tmdl` before adding the disconnected helper table, optional input table, baseline measure, or demonstration progress measure. Replace table, column, measure, series, default, folder, format, and ID tokens. Add measures to the destination's existing dedicated measure table when possible.
- Read `templates/continuous-progress-bar.visual.json` before creating the solid-line variant. Replace the visual ID, layout, helper-axis entity/query reference, measure entity/query references, titles, colors, and format tokens.
- Read `templates/stepped-progress-bar.visual.json` before creating the marker-only variant. Replace the same tokens and keep the saved series-specific marker settings.
- Read `templates/progress-input-slicer.visual.json` only when using the disconnected demonstration/control branch. Replace its input table, column, query reference, saved default, title, layout, and visual ID. Omit `general.filter` when the page should open without a saved selection.

Treat templates as structural references. Keep internal native-calculation query references `select` and `select1` synchronized with their formatting selectors. Render each template into valid JSON, parse it, and confirm no `<TOKEN>` remains.

## Build the model

1. Add the disconnected helper series from `templates/model-pattern.tmdl`; do not add a relationship.
2. Reuse a valid decimal progress measure or add the optional disconnected input table and demonstration measure.
3. Add a dedicated fixed baseline measure that returns `1`; do not reuse a report measure merely because it is named `Dummy`.
4. Put every new visual measure in the dedicated measure table and set `displayFolder` exactly to the chosen visual-family name. Measures shared by both variants may use one folder such as `Native Progress Bar Callout`; preserve that exact name consistently.
5. Format every new or modified DAX expression according to the SQLBI DAX Style Guide. Use fenced TMDL for every measure, including the constant baseline, with the required blank indented line immediately after the declaration fence.
6. Add new table files to `model.tmdl`; leave both helper tables out of `relationships.tmdl`.

## Build the report page

1. Add a fresh page and register it once in `pages/pages.json`.
2. Create the chosen chart from its template and bind:
   - helper value column to `Category`;
   - progress measure to `Tooltips` and `labels.dynamicLabelValue`;
   - fixed baseline measure to the first `Y` projection;
   - `Highlight Progress` to the second `Y` projection as `IF( [Progress Status] >= [Value], 1 )`;
   - `Placeholder Data Label` to the third `Y` projection as `IF( [Progress Status] = [Value], 1.3 )`.
3. Preserve projection order and the `select`/`select1` query references. Rename the bracketed visual-calculation references only when the bound native names change.
4. Hide the legend, both axes, axis titles, chart title, background, and tooltip. Fix the Y range at 0 through 2.
5. Keep the baseline at 85% stroke transparency and the highlight at the accent color. Hide the placeholder line.
6. Show labels only for `select1`. Position the label above, enable an opaque accent-color background, use contrasting text, and bind its displayed value to the progress measure.
7. Enable the error bar only for `select1`. Preserve the verified wildcard selector with `matchingOption: 0`, triangle marker, zero border, accent color, 0.05 lower percentage delta, and zero upper delta. The saved reference uses 0.05; do not substitute the tutorial's unsaved 0.3 value.
8. For the stepped variant, hide baseline and highlight strokes, show circle markers at size 8, set baseline marker transparency to 80%, and keep highlight markers opaque.
9. Add the optional input slicer as single-select when using the demonstration/control branch. Its source values must match the helper-axis series exactly.

## Validate

- Parse every changed report JSON file and every rendered JSON template.
- Confirm the page ID appears once, page order is intentional, and all visuals stay within the canvas.
- Confirm every projection, selector metadata value, dynamic-label measure, slicer field, and query reference resolves to the destination model.
- Confirm `select` formats the progress series and `select1` formats both the callout label and pointer.
- Confirm the helper and optional input tables have no relationships.
- Test progress at the minimum, an interior value, the maximum, no input selection, and multiple selections. Confirm the fallback is intentional and the callout appears at every supported value.
- Confirm every new measure uses fenced, multi-line DAX, a fresh lineage tag, and the exact visual display folder.
- Open the PBIP in Power BI Desktop when available. Verify line/marker opacity, percentage text, pointer placement, fixed vertical layout, and slicer interaction.
