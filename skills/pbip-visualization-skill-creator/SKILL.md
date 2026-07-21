---
name: pbip-visualization-skill-creator
description: Reverse-engineer a finalized Power BI PBIP visualization into a reusable Codex skill. Use when creating a new visualization skill from a saved PBIP report, extracting report JSON and TMDL patterns, or documenting reusable Power BI visual-authoring workflows.
---

# PBIP Visualization Skill Creator

Create reusable visualization skills from a saved, working PBIP artifact. Treat the PBIP as the behavioral specification; do not generalize from an unsaved canvas state.

## DAX formatting rule

Require every generated visualization skill to format all new or modified DAX according to the [SQLBI DAX Style Guide](https://docs.sqlbi.com/dax-style/dax-format). Require multi-line DAX, never compact one-line expressions; use the SQLBI DAX Formatter `format_dax` tool to format and validate expressions whenever it is available, otherwise specify the guide's spacing, one-argument-per-line, four-space-indentation, and aligned-closing-parenthesis rules.

Read [references/dax-reserved-words.md](references/dax-reserved-words.md) when creating or reviewing any visualization skill that authors DAX. Validate every DAX variable identifier case-insensitively against that list before saving a template. Keep the full list in this meta-skill rather than copying it or linking to it from generated visualization skills; add a concise skill-local warning only for a known collision in that skill's hard-coded DAX.

Require every generated skill to use this exact, fenced TMDL form for **every** measure, including simple expressions. The declaration must end with `= ````, the immediately following line must be a blank line containing three tabs, the first DAX token must be on the next line, and the closing fence must precede metadata. Never use `measure '<Name>' = <DAX>` or omit the blank DAX line.

```tmdl
	measure '<Name>' = ```
			
			<DAX body>
			```
		formatString: <format>
		lineageTag: <fresh GUID>
		displayFolder: <Visual Name>
```

Require every generated skill to create or reuse a dedicated measure table. When a skill creates measures for a visual, assign every one of those measures to a `displayFolder` named exactly after that visual. Preserve other visuals' folders; do not leave new visual measures in a fact or parameter table.

Validate the blank line and fence pairing before opening the PBIP. DAX lines must remain more deeply indented than `formatString`, `lineageTag`, and `displayFolder`.

## Inspect the final artifact

1. Resolve the `.pbip` project pointer first. Treat its referenced `.Report` folder and its sibling `.SemanticModel` folder as one required artifact pair; confirm both directories are present before creating a skill. Read the target page, its `visuals/*/visual.json` files, `report.json`, `model.tmdl`, and referenced table TMDL files. If either folder is absent, stop and request the missing artifact; do not derive the skill from a tutorial, summary, or a different PBIP.
2. Record exact internal visual types, query roles, field bindings, filters, object properties, page dimensions, layout, and dependencies. For conditional formatting, record the exact visual object, property, expression, wildcard selector, and metadata target; `labels.color` and `dataPoint.fill` are not interchangeable. Reuse a verified internal `visualType`; never infer it from the Power BI display name.
3. Treat every slicer as a first-class dependency. Record its visual type, source field, sort, single-/multi-select behavior, selector style (tile, list, dropdown, or Between), and the saved `general.filter` initial selection when present.
3. Compare against the pre-change PBIP or a minimal report when available. Keep only intentional additions and settings.
4. Identify what is reusable versus report-specific:
   - Reusable: disconnected-slicer behavior, DAX shape, reference-line settings, visual layering, and validation.
   - Report-specific: table names, field names, visual IDs, filter IDs, lineage tags, positions, selected date values, colors, and titles.
5. Derive the feature as one dependency chain: selection table/slicer → DAX measure condition → chart binding/formatting. Preserve all three parts or document why a part is intentionally excluded.

## Derive a robust workflow

1. Start every generated visualization skill with model discovery.
2. Require discovery of existing date/calendar tables and measure tables before creating tables or measures.
3. Prefer existing date and measure objects. If none are suitable, create a calendar table or measure table with explicit criteria and add the required model references.
4. Instruct users to generate fresh IDs for each project; never reuse IDs from the reference PBIP.
5. Express report work as an ordered file map: model TMDL changes first, then report visual files.
6. State explicit exclusions learned from the final artifact, such as avoiding helper visual calculations or hiding axis titles.
7. When the reference supports distinct selector modes, write explicit branches. For example, distinguish a disconnected period-toggle table from a disconnected selected-date table; do not collapse them into one vague slicer instruction.
8. Include a tokenized visual template whenever its JSON has non-obvious saved state, such as conditional-format selectors, `listSlicer`, a sort definition, multi-select behavior, or a categorical `general.filter`. Store these files under `templates/` with descriptive `*.visual.json` names.
9. Treat saved selection values as optional initial state: preserve the filter structure but replace reference dates/values with tokens or omit the selection unless the behavior requires a default.
10. Include validation that checks TMDL references, JSON parsing, canvas bounds, slicer behavior, and visual rendering in Power BI Desktop.
11. Before handoff, confirm the generated skill is based on the same-named `.Report` and `.SemanticModel` folders resolved from its `.pbip` pointer.
12. Inspect theme-dependent colors when a helper or placeholder series must be invisible. Encode explicit `transparency: 100D` for a transparent series instead of assuming a `ThemeDataColor` ID will render like the reference theme.
13. Compare each projection's model `Property` with its saved `queryRef`. Formatting selectors target query-reference metadata, which can differ from the property name in older or renamed artifacts; preserve the verified query reference or normalize both consistently in the destination.
14. Validate the DAX returned by every referenced measure, especially when an artifact contains similarly named experimental measures. Do not treat a calculated variable as the result when the actual `RETURN` expression exposes a different value.
15. Record line geometry separately from stroke pattern: `lineStyles.lineChartType` controls smooth versus straight paths, while `lineStyles.lineStyle` controls solid versus dashed strokes. Record container effects such as `visualContainerObjects.dropShadow` independently and remove the whole object when the finalized visual has no shadow.
16. When one threshold drives both label visibility and a symmetric error band, preserve the shared dependency explicitly. Record the distinct wildcard selectors: the verified native line-chart pattern uses `labels.color` with `matchingOption: 1`, while `error.errorRange` uses `matchingOption: 0` and `highlightMatching: 1`; do not normalize these into one selector shape.
17. Validate every DAX variable identifier case-insensitively against [the reserved-word reference](references/dax-reserved-words.md). Do not generate `VAR Variance`; use a descriptive identifier such as `DifferenceAmount` or `VarianceAmount`. Do not generate `VAR PreviousYear`, because `PREVIOUSYEAR` is a DAX function; use `PrevYear`.
18. Size numeric parameter ranges from the destination metric, not the reference artifact. Evaluate the target measure at the visual's category grain, round the observed maximum to a usable increment, and require the parameter maximum to cover it. Prefer a refresh-time calculated maximum when the destination model supports it; document that calculated tables do not react to report filters.
19. When a reference expects a forecast series, branch explicitly: bind an existing forecast measure when available; otherwise create and clearly identify a simulated forecast such as `[Actual] * 1.2`. Do not silently substitute a prior-period measure for forecast data.
20. Validate saved TMDL `formatString` text independently from the DAX fence. Reuse a known-valid destination-model format convention and reject doubled or shell-escaped quote artifacts such as `"$""#,##0.00`, which can survive JSON-only and reference checks.
20. Cross-check every formatting selector's `metadata` against the visual's active projections and the destination model. Saved visuals can retain selectors for deleted or unbound measures; omit this authoring residue from generated templates.
21. Treat distribution-shaping filters as separate dependencies for statistical visuals. Record report-, page-, and visual-level outlier cutoffs, but never copy a reference threshold into a destination unless the target metric and analytical intent justify it.
22. For directional arrow charts built from error bars, preserve the asymmetric series split: the positive previous-period series binds only an explicit current-period `upperBound`, while the negative series binds only a `lowerBound`. Keep the midpoint as a separate hidden-marker series and bind the custom growth label only to that series; do not duplicate it on the directional marker series.
23. Do not assume ordinary or non-breaking spaces will offset native custom data labels; Power BI can collapse or trim leading whitespace. When a saved reference uses bidi controls to preserve horizontal padding, record the exact Unicode code-point sequence and repetition count. For the verified arrow-chart reference, the unit is `U+200F`, `U+200F`, `U+200E`, `U+0020`, `U+200E`, repeated 14 times. Record error-label settings separately from data-label settings: `error.labelShow` must be enabled on each directional series.
23. For native ribbon flow charts built from ordered measure projections, record projection order as behavior: leaf measures must remain contiguous by parent, spacing measures must be exposed to visual calculations, and each transparent anchor's `labels.dynamicLabelValue` metadata must match that anchor's saved query reference. Distinguish the active saved implementation from unused helper-table experiments in the same model.
24. For native progress bars whose callout uses equality against a disconnected generated series, require the progress measure and helper axis to share the same granularity. When the destination has no defensible completion measure, use an explicitly labeled disconnected input for the demonstration instead of presenting an unrelated business ratio as progress. Preserve the finalized artifact's error-range values when they differ from tutorial prose.
25. For right-margin period-variance callouts, treat the terminal blank axis category, disconnected range slicer, selected-column conditional fill, paired horizontal line measures, mutually exclusive positive/negative endpoint series, explicit lower error bounds, and dynamic multi-line label selectors as one inseparable dependency chain. Prefer an isolated disconnected axis plus `TREATAS` when extending a shared related calendar could change existing visuals. Validate cleared, one-value, multi-value, equal, positive, and negative selections.
26. Treat public AppSource custom visuals separately from private `.pbiviz` packages. Verify the public visual's unique GUID and exact case-sensitive data roles from the publisher's current `pbiviz.json` and `capabilities.json`, add the GUID once to `report.json.publicCustomVisuals`, and use the same GUID as `visual.visualType`. Do not create a `CustomVisuals` folder for a public visual; Power BI Desktop loads AppSource and organizational visuals automatically. When no saved reference PBIP exists, label the result as source-authored and require a Power BI Desktop open-and-save pass before treating its visual JSON as a finalized reverse-engineering reference.
27. Audit current/prior KPI measures under filters from the related calendar, not only direct filters on a fact-period column. A prior-year predicate on the fact table can intersect an unremoved current-period calendar filter and return blank. When the visual promises filter-aware comparisons, capture the selected date set, shift it to the comparison period, remove the original calendar and fact-period filters, and reapply the shifted dates with `TREATAS`; test both calendar and fact-period slicers.
28. Treat HTML Content flip-card height as a dependency chain. A `min-height` on the outer card does not create a definite containing block for an inner `height: 100%`, so absolutely positioned faces can collapse to a short header. Set a compatible explicit height on `#htmlContent`, `.htmlViewerEntry`, the outer card, inner wrapper, and both faces, then size the Power BI visual container to leave only the intended padding. Validate the full front face, not just JSON and DAX structure.
29. Distinguish source CSS from screenshot texture when deriving HTML visuals. Inspect the published style declarations before attributing dots, grids, or noise to the implementation; scaled screenshots can introduce visible dithering or moiré. When the screenshot texture is still part of the desired target, implement it explicitly with low-contrast CSS gradients, keep it behind text, avoid remote image assets, and document it as an intentional adaptation.
30. Treat a KPI-card-as-slicer overlay as one z-order dependency. Preserve identical card and advanced-slicer geometry, place the slicer above the card, hide slicer fill/value/icon/background, and keep strict single select plus the selected outline. For a field-parameter slicer, persist the opening selection against the hidden fields column identity rather than the visible label; otherwise the saved filter can look correct but fail to select the parameter target.
31. Do not proportionally scale a multi-reference-label card's height from a larger source canvas without rendering it. Native card tiles reserve minimum vertical space for the callout, category label, and each tabular reference row; a geometrically correct reduction can clip the second row. Size the visible card from its content, then give the transparent slicer overlay the exact same adjusted height and move dependent visuals as one layout change.
32. For native shape backgrounds, preserve selector placement as behavior. Put `fill.fillColor` and `outline.lineColor` in entries with `selector.id: default`, while keeping their `show` properties in separate entries when that is how the saved PBIP serializes them. Combining color and visibility into one selector-less entry can cause Power BI to ignore the literal color and fall back to the theme accent.
33. Matching the outer geometry of an overlaid card and advanced slicer does not guarantee that the selected outline matches the rendered tile. Native visuals can reserve different internal insets. Calibrate the slicer's `visualContainerObjects.padding` against the visible card tile on the destination canvas, keep all four sides symmetric unless evidence requires otherwise, and verify every selectable tile after rendering.
34. Treat native-card display units as selector-sensitive formatting. Use `labelDisplayUnits: 0D` for auto-scaled callouts and `referenceLabelValue.valueDisplayUnits: 0D` for large comparison values, then override percentage reference-label selectors with `valueDisplayUnits: -1D`. A default-only unit setting can otherwise make K/M/B scaling leak into values that must remain percentages.

## Write the generated skill

1. Name the skill with the chart name first and its distinguishing chart-specific attributes second: `<chart-name>-<chart-specific-attributes>`. Use concise lowercase hyphen-case, omit an empty attribute segment when the chart name alone is sufficient (for example, `box-plot-chart`), and do not prefix the name with `pbip-`.
2. Write `SKILL.md` with frontmatter containing only `name` and `description`.
3. Describe triggers in the `description`; use imperative instructions in the body.
4. Keep project-specific values as tokens with explanations, not embedded defaults, unless the behavior requires a default.
5. Add `agents/openai.yaml` with quoted `display_name`, `short_description`, and a default prompt that explicitly names the skill.
6. Include templates when the JSON/TMDL pattern is too fragile to reconstruct safely from the workflow—especially selector JSON and conditional-format selectors. Store reusable artifacts in `templates/` with format-specific names such as `*.visual.json` or `*.tmdl`; do not bury full artifacts in `SKILL.md`, and keep only short illustrative snippets inline.
7. Add a `Reference templates` section to `SKILL.md` that names every template, states when to read it, lists the token categories to replace, and requires fresh IDs plus destination-schema compatibility.
8. Keep the generated skill concise, but require it to name the model object, measure, chart, and slicer files that must change together.

## Validate

- Confirm the skill describes the saved PBIP, not an earlier draft.
- Confirm required discovery of calendar and measure tables is present.
- Confirm no report-specific IDs are presented as reusable.
- Confirm slicer visual type, multi-select mode, sort, and filter-state handling are captured when a slicer participates in the visual behavior.
- Confirm every disconnected selection table is explicitly kept out of relationships and is tested with no selection, one selection, and multiple selections.
- Confirm each conditional-format measure is bound to the same object property and selector shape as the finalized PBIP; explicitly reject look-alike bindings on a different object such as `dataPoint.fill` instead of `labels.color`.
- Parse every `templates/*.json` file, confirm all project-specific values are tokenized, and confirm `SKILL.md` routes the agent to each template.
- Validate frontmatter, YAML, and referenced paths.
