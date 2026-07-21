# Power BI PBIP Visualization Skills

Reusable agent skills and PBIP examples for building Power BI chart visuals.

## Contents

| Path | Purpose |
| --- | --- |
| [`skills/line-chart-highlight-multi-period`](skills/line-chart-highlight-multi-period/SKILL.md) | Highlight multiple discrete periods or individually selected dates behind a line or column chart. |
| [`skills/line-chart-highlight-slider-range`](skills/line-chart-highlight-slider-range/SKILL.md) | Highlight one continuous date range selected with a Between slider. |
| [`skills/bar-chart-label-info-and-pagination`](skills/bar-chart-label-info-and-pagination/SKILL.md) | Add a transparent information-label lane with conditionally colored rank changes and rank-based pagination, backed by tokenized chart and slicer templates. |
| [`skills/bar-chart-period-variance-label`](skills/bar-chart-period-variance-label/SKILL.md) | Compare slicer-selected periods with highlighted columns, right-margin connector error bars, and dynamic absolute and percentage variance labels. |
| [`skills/line-chart-continuous-actual-forecast`](skills/line-chart-continuous-actual-forecast/SKILL.md) | Draw Actuals and Forecast as one straight, shadow-free line by layering solid Actuals over a dashed combined series. |
| [`skills/line-chart-dynamic-labels-and-error-band`](skills/line-chart-dynamic-labels-and-error-band/SKILL.md) | Show only material-variance data labels with transparent conditional colors and resize a matching forecast error band from one threshold slicer. |
| [`skills/box-plot-chart`](skills/box-plot-chart/SKILL.md) | Compare non-negative distributions with a native split-IQR box, average marker, and min-to-max whiskers. |
| [`skills/arrow-chart`](skills/arrow-chart/SKILL.md) | Compare current and previous periods with direction-colored native error-bar arrows and midpoint growth labels. |
| [`skills/flow-chart-behavioral-decomposition`](skills/flow-chart-behavioral-decomposition/SKILL.md) | Build a native three-step total-to-parent-to-leaf flow chart with ribbon bands and dynamic labels. |
| [`skills/progress-bar-callout`](skills/progress-bar-callout/SKILL.md) | Build native continuous or stepped progress bars with dynamic percentage badges and triangle pointers. |
| [`skills/kpi-card-html-flip`](skills/kpi-card-html-flip/SKILL.md) | Build compact one-to-four-card KPI strips with reserved-word-safe DAX, subtle CSS dot textures, filter-aware insight text, and definite-height flip behavior. |
| [`skills/kpi-card-interactive-slicer`](skills/kpi-card-interactive-slicer/SKILL.md) | Turn a height-safe native KPI-card strip into a strict single-select metric control with auto-scaled K/M/B values, aligned selection borders, and a neutral chart background. |
| [`skills/pbip-visualization-skill-creator`](skills/pbip-visualization-skill-creator/SKILL.md) | Reverse-engineer a finalized PBIP visual into a reusable skill. |
| [`pbip/Demo.pbip`](pbip/Demo.pbip) | Editable demo report containing the implemented highlight patterns. |
| [`example/powerbi_highlighting_periods.pbip`](example/powerbi_highlighting_periods.pbip) | Reference PBIP used to derive the multiple-period pattern. |
| [`example/barchart_info_placeholder.pbip`](example/barchart_info_placeholder.pbip) | Complete reference project for the bar-chart information-placeholder pattern, with sibling report and semantic-model folders. |
| [`example/actuals_forecast_line.pbip`](example/actuals_forecast_line.pbip) | Reference PBIP for the seamless Actuals-and-Forecast overlap pattern. |
| [`example/dynamic_labels_and_error_band.pbip`](example/dynamic_labels_and_error_band.pbip) | Reference PBIP for threshold-driven label visibility and the matching symmetric error-band pattern. |
| [`example/boxplots_chart.pbip`](example/boxplots_chart.pbip) | Reference PBIP for the native line-and-stacked-column box-plot pattern. |
| [`example/arrow_chart.pbip`](example/arrow_chart.pbip) | Reference PBIP for the native period-over-period arrow/trend chart pattern. |
| [`example/flow_chart.pbip`](example/flow_chart.pbip) | Reference PBIP for the native ribbon flow-decomposition pattern. |
| [`example/bar_chart_with_variance_label.pbip`](example/bar_chart_with_variance_label.pbip) | Reference PBIP for the slicer-selected period variance bar-chart pattern. |
| [`example/progress_bar.pbip`](example/progress_bar.pbip) | Reference PBIP for native continuous and stepped progress bars with dynamic callouts. |
| [`example/kpi_card_as_interactive_slicer.pbip`](example/kpi_card_as_interactive_slicer.pbip) | Reference PBIP for native KPI cards that act as a transparent, single-select field-parameter slicer. |
| [`example/power-bi-html-flip-card-guide.md`](example/power-bi-html-flip-card-guide.md) | Original implementation guide for compact, accessible HTML flip-card KPI strips, adapted from the linked Medium technique. |

## Highlight patterns

### Multiple period highlight

Use a disconnected selector to highlight multiple predefined periods (for example, weekends or holidays) or a disconnected date-list slicer to highlight exact selected dates. The selector does not filter the foreground metric.

### Slider range highlight

Use a disconnected Between date slicer with start and end measures. X-axis reference-line shading highlights the continuous selected window while preserving the full chart context.

## Use

Open the relevant `SKILL.md` before modifying a PBIP. Each skill starts with model discovery, requires fresh PBIP IDs, and includes validation requirements for TMDL and visual JSON.

Open [`pbip/Demo.pbip`](pbip/Demo.pbip) in Power BI Desktop to explore the working implementations.

## Skill maintenance

Codex uses the project-local hook in [`.codex/hooks.json`](.codex/hooks.json) to remind agents after skill edits and to validate the README skill index before a turn ends. The durable review process is also recorded in [`AGENTS.md`](AGENTS.md), so other coding agents can follow it.
