---
name: line-chart-continuous-actual-forecast
description: Create or modify Power BI PBIP line charts that show Actuals and Forecast as one visually continuous, shadow-free line with straight segments by layering an Actuals measure over a combined Actuals-or-Forecast measure. Use when a line chart has a gap at the actual/forecast boundary, needs solid-versus-dashed series styling, or must transition seamlessly from historical results to projections.
---

# PBIP Continuous Actual Forecast Line

Build the verified native `lineChart` overlap pattern: draw a combined Actuals-or-Forecast measure first as the dashed background series, then draw Actuals second as the solid foreground series. The combined series supplies the boundary segment and remains visible only where Actuals no longer covers it.

## Discover before editing

1. Resolve the `.pbip` pointer and confirm its referenced `.Report` folder and sibling `.SemanticModel` folder both exist.
2. Read `definition/model.tmdl`, `relationships.tmdl`, the date, actual, forecast, and measure-table TMDL files, `Report/definition/report.json`, `pages/pages.json`, the destination `page.json`, and relevant `visual.json` files.
3. Identify the shared calendar axis, Actuals measure, Forecast measure, last-actual-date rule, measure table, date relationships, report schema versions, and destination page dimensions.
4. Require the calendar to cover both the actual and forecast horizons. Prefer one calendar related to both fact tables. If forecast dates are absent from the axis table, extend or create the calendar before authoring the chart.
5. Generate fresh page, visual, filter, lineage, and relationship IDs. Never copy reference IDs or saved year filters.

## Reference template

Read `templates/continuous-line-chart.visual.json` whenever creating or rebuilding the chart. Replace every `<TOKEN>`, including schema URL, IDs, entity and property names, query references, colors, title, and optional filter fields. Adapt the numeric position to the destination canvas and preserve the destination report's schema version and conventions.

The template intentionally keeps the combined projection first and Actuals second. Keep selectors aligned to each projection's exact `queryRef` metadata. A measure `Property` and its `queryRef` can differ in older PBIP artifacts; do not derive selector metadata from the property name when the saved query reference says otherwise.

## DAX formatting

Format every new or modified DAX expression according to the [SQLBI DAX Style Guide](https://docs.sqlbi.com/dax-style/dax-format). Use the SQLBI DAX Formatter when available. Otherwise, use multi-line expressions, spaces around operators, one argument per line for multi-argument functions, four-space indentation, and aligned closing parentheses.

Write every measure in this exact fenced TMDL form. Keep the mandatory three-tab blank line after the opening fence, indent DAX more deeply than metadata, and assign every visual measure to a dedicated measure table and a `displayFolder` named exactly after the visual.

```tmdl
	measure '<Name>' = ```
			
			<DAX body>
			```
		formatString: <format>
		lineageTag: <fresh GUID>
		displayFolder: <Visual Name>
```

## Model pattern

Use the shared date table to find the boundary while retaining non-date dimension filters:

```dax
Last Actuals Date =

CALCULATE (
    MAX ( '<Actual Fact>'[<Actual Date>] ),
    REMOVEFILTERS ( '<Date Table>' )
)

Actuals and Forecast =

VAR LastActualDate = [Last Actuals Date]
RETURN
    IF (
        MAX ( '<Date Table>'[<Date>] ) > LastActualDate,
        [Forecast],
        [Actuals]
    )
```

Use `MAX` at month or date grain as verified by the reference. If the axis can group periods that straddle the boundary, define and test the desired bucket rule explicitly rather than switching silently at an arbitrary point.

Use `REMOVEFILTERS ( '<Date Table>' )` when the boundary should respond to product, region, or other dimension selections. Use broader filter removal only when the business definition requires one global cutoff. Do not copy the reference artifact's similarly named experimental measure that calculates a combined result but returns the maximum sales date.

## Report pattern

1. Use the native `lineChart` visual type and bind the shared calendar date or month field to `Category`.
2. Bind `[Actuals and Forecast]` first in `Y`, followed by `[Actuals]`. Treat this order as required layering, not legend ordering.
3. Keep straight point-to-point geometry by omitting `lineStyles.lineChartType: 'smooth'`. Use `lineStyle` for stroke patterns: solid for Actuals and dashed for the combined Forecast background.
4. Style the combined series as a neutral dashed line and Actuals as a solid brand-color line. Use explicit literal colors when theme portability matters.
5. Remove `visualContainerObjects.dropShadow`; keep the visual shadow-free unless the user explicitly requests otherwise.
6. Keep both series on the same value axis. Hide the legend when the title or surrounding explanation already makes the transition clear; otherwise give both projections clear display names.
7. Avoid binding `[Forecast]` as a separate visible series in the final chart. That recreates the missing boundary segment the overlap pattern is meant to solve.
8. Keep any saved date filter optional and destination-specific. Do not carry the reference years into another report.

## Validate

- Parse every changed JSON file and confirm schema-version compatibility.
- Confirm all TMDL references resolve and the date table covers the forecast horizon.
- Confirm the combined series is first, Actuals is second, and selector metadata exactly matches each projection `queryRef`.
- Confirm the combined line is dashed and visible beneath Actuals; confirm Actuals is solid and foregrounded.
- Confirm `lineChartType: 'smooth'` is absent, Actuals uses a solid stroke, the combined series uses a dashed stroke, and `visualContainerObjects.dropShadow` is absent.
- Test the last actual period, first forecast period, filters that move the last actual date, and views containing only actual or only forecast periods.
- Confirm the line has no gap at the transition and that no standalone Forecast series is visible.
- Reopen the PBIP in Power BI Desktop and visually verify the transition, colors, tooltips, axes, and saved page order.
