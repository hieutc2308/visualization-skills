# Power BI PBIP Visualization Skills

Reusable agent skills and PBIP examples for building Power BI chart visuals.

## Contents

| Path | Purpose |
| --- | --- |
| [`skills/pbip-multiple-period-highlight`](skills/pbip-multiple-period-highlight/SKILL.md) | Highlight multiple discrete periods or individually selected dates behind a line or column chart. |
| [`skills/pbip-slider-range-highlight`](skills/pbip-slider-range-highlight/SKILL.md) | Highlight one continuous date range selected with a Between slider. |
| [`skills/pbip-bar-chart-info-and-pagination`](skills/pbip-bar-chart-info-and-pagination/SKILL.md) | Add a transparent information-label lane with conditionally colored rank changes and rank-based pagination, backed by tokenized chart and slicer templates. |
| [`skills/pbip-continuous-actual-forecast-line`](skills/pbip-continuous-actual-forecast-line/SKILL.md) | Draw Actuals and Forecast as one straight, shadow-free line by layering solid Actuals over a dashed combined series. |
| [`skills/pbip-visualization-skill-creator`](skills/pbip-visualization-skill-creator/SKILL.md) | Reverse-engineer a finalized PBIP visual into a reusable skill. |
| [`pbip/Demo.pbip`](pbip/Demo.pbip) | Editable demo report containing the implemented highlight patterns. |
| [`example/powerbi_highlighting_periods.pbip`](example/powerbi_highlighting_periods.pbip) | Reference PBIP used to derive the multiple-period pattern. |
| [`example/barchart_info_placeholder.pbip`](example/barchart_info_placeholder.pbip) | Complete reference project for the bar-chart information-placeholder pattern, with sibling report and semantic-model folders. |
| [`example/actuals_forecast_line.pbip`](example/actuals_forecast_line.pbip) | Reference PBIP for the seamless Actuals-and-Forecast overlap pattern. |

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
