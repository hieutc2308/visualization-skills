---
name: kpi-card-html-flip
description: Build interactive filter-aware KPI flip cards and compact KPI strips in Power BI PBIP reports using DAX-generated HTML and the HTML Content custom visual. Use when a report needs one to four white front-and-back KPI cards with comparison metrics, conditional insight text, CSS flip behavior, keyboard focus support, and explicit custom-visual governance.
---

# KPI Card HTML Flip

Build the card as one dependency chain: current and comparison measures -> display and insight logic -> one HTML measure -> HTML Content visual -> report page registration.

## Discover the destination

1. Resolve the `.pbip` pointer and confirm its sibling `.Report` and `.SemanticModel` folders.
2. Read `definition.pbir`, `report.json`, `pages/pages.json`, `model.tmdl`, the fact/date/measure TMDL files, and a current page and visual JSON.
3. Identify the KPI, current-period semantics, comparison-period semantics, date table, existing measure table, format string, palette, insight thresholds, and target layout.
4. Reuse existing current and comparison measures when their filter behavior matches the requested card. Do not relabel an arbitrary shifted range as month-over-month.
5. Default to certified HTML Content (lite). Its public visual type is `htmlContent443BE3AD55E043BF878BED274D3A6865` and its single-value data role is lowercase `content`. If the lite sanitizer rejects required behavior, require tenant approval and a saved, verified visual definition before switching editions.

## Author the model first

1. Reuse the dedicated measure table. Put every new measure in `displayFolder: KPI Card HTML Flip` or the exact requested visual name.
2. Keep unavailable comparisons blank. Do not use a `DIVIDE` alternate result of zero for growth rates.
3. Calculate CAGR from first- and last-period endpoint values, not from an endpoint and the total over the selected range. Keep CAGR blank for one interval or nonpositive endpoints.
4. Validate related-calendar filters before reusing a prior-period measure. If the current value respects a selected date set, capture that set, shift it to the comparison period, remove the original calendar and fact-period filters, and apply the shifted set with `TREATAS`. Never combine a previous-year predicate on the fact table with an unremoved current-year calendar filter.
5. Use `PrevYear`, never `PreviousYear`, because `PREVIOUSYEAR` is a DAX function.
6. Keep insight text short and business-specific. Escape data-derived text before concatenating it into HTML.
7. Return an HTML fragment containing a `<style>` block and the card markup. Do not emit `<script>`, external resources, or event-handler attributes.
8. Format every measure according to the SQLBI DAX Style Guide and use this exact fenced TMDL form:

```tmdl
	measure '<MEASURE_NAME>' = ```
			
			<DAX_BODY>
			```
		formatString: <FORMAT_STRING>
		lineageTag: <FRESH_GUID>
		displayFolder: KPI Card HTML Flip
```

## Build the report page

1. Start from [templates/kpi-flip-card.visual.json](templates/kpi-flip-card.visual.json). Read it before creating the visual.
2. Add the lite visual type once to `report.json.publicCustomVisuals`. Do not create a `CustomVisuals` folder for an AppSource public visual.
3. Bind exactly one HTML measure to `query.queryState.content` and keep `contentFormatting.format` set to `html`.
4. Give the HTML Content container and every element in the flip chain a definite height. `min-height` does not establish the containing block needed by absolutely positioned faces, and a `height: 100%` chain can collapse inside this custom visual. For the compact reference layout, use a 190-pixel visual container and a shared 166-pixel CSS height on `#htmlContent`, `.htmlViewerEntry`, the card, inner wrapper, and both faces.
5. Keep width fluid, use compact typography, and size each Power BI container for the intended reading experience. For a four-card strip on a 1280-pixel canvas, use four separate 280-by-190 visuals with consistent gaps; do not concatenate all cards into one visual value.
6. When matching the compact screenshot reference, layer subtle CSS `radial-gradient` dots over a faint linear tint on both faces. Keep the pattern low-contrast, CSS-only, and behind the text; do not use remote texture images. The published article code itself uses linear gradients without a separate dot declaration, so treat the dots as an intentional screenshot-matching enhancement.
7. Disable the visual container title and background. Generate fresh 20-character page and visual IDs, and register the page exactly once in `pages/pages.json`.

## Preserve interaction and accessibility

1. Keep the complete headline KPI on the front; hover is unavailable on touch-only devices.
2. Make the card focusable with `tabindex='0'` and flip it on `:focus` and `:focus-within` as well as `:hover`.
3. Include a concise `aria-label` and semantic section elements where the selected visual edition permits them.
4. Add `@media (prefers-reduced-motion: reduce)` and remove the transition in that mode.
5. Avoid fixed page-width assumptions, external fonts, remote images, and JavaScript. A definite card height is required for this visual and is not the same as hard-coding the entire HTML body to one width and height.

## Reference templates

- `templates/model-pattern.tmdl`: read when adding the HTML measure and supporting comparison logic. Replace every angle-bracket token, format pattern, threshold, label, accent and texture color, query reference, and GUID. Preserve its definite-height chain and layered dot backgrounds unless the visual design and container height are changed together. Reuse destination measures when valid; do not duplicate them merely to match the template.
- `templates/kpi-flip-card.visual.json`: read when adding the HTML Content (lite) visual. Replace the visual ID, measure table, HTML measure, query references, and layout. Keep the verified visual type and lowercase `content` role unless using a separately verified edition.

Require destination-schema compatibility and fresh identifiers. The templates describe one card; duplicate the complete measure and visual dependency with unique names and IDs for additional KPIs. Build the expected four-card reference as four independent visuals so each KPI has its own filter context, focus target, and flip state.

## Validate

- Parse all changed JSON and confirm the page is registered exactly once.
- Confirm `publicCustomVisuals` contains the selected visual type exactly once.
- Confirm the `content` projection resolves to the HTML measure and all referenced measures resolve in the model.
- Confirm the visual container and CSS flip chain use compatible definite heights, and inspect the front face for the collapsed-header symptom.
- Confirm the front and back faces retain the subtle dot texture at normal report zoom without reducing text contrast.
- Confirm all new measures use fenced TMDL, SQLBI-style DAX, fresh GUIDs, and the correct display folder.
- Confirm no DAX variable name collides case-insensitively with a reserved word or function name; reject `PreviousYear` and use `PrevYear`.
- Check no comparison falsely displays 0% when its prior value is unavailable.
- Test a filter from the related calendar and confirm the prior-period measure shifts the selected dates instead of intersecting them with the original period.
- Check no untrusted data enters HTML without escaping.
- Open the PBIP in Power BI Desktop and verify front and back faces, hover, keyboard focus, reduced motion, narrow sizing, filters, and custom-visual loading. Then test the published Service report when deployment is in scope.
