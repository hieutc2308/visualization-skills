# Interactive HTML Flip-Card KPIs in Power BI

This is an original, implementation-focused adaptation inspired by Ankann Bandyopadhyay's article, [Building Interactive Flip-Card KPIs in Power BI](https://medium.com/microsoft-power-bi/building-interactive-flip-card-kpis-in-power-bi-the-html-dax-technique-that-makes-static-cards-2905d65a1666). It summarizes and corrects the technique rather than reproducing the article verbatim.

## What the pattern builds

An HTML-rendering Power BI custom visual displays a DAX measure that returns a self-contained HTML fragment:

- The front face shows a KPI name, formatted value, period, and compact comparisons.
- The back face shows an explanation and supporting values.
- CSS applies `perspective`, `transform-style: preserve-3d`, and `rotateY(180deg)`.
- Hover or keyboard focus reveals the back face without JavaScript.
- Every value and message is recalculated in the current filter context.

The technique requires an HTML custom visual. It is not a native Power BI card. The certified HTML Content (lite) visual is the safer default; use the regular edition only when the required markup or CSS is rejected by the lite sanitizer and the tenant permits uncertified visuals.

## Dependency chain

```text
Base KPI
|- Prior-period KPI
|- Growth rate
|- Optional endpoint-year CAGR
|- Optional secondary business rate
`- HTML flip-card measure
```

## Model prerequisites

- Use a contiguous, marked date table with an active relationship to the fact table.
- Define exactly what the current and comparison periods mean.
- Prefer explicit measures over implicit aggregations.
- Put all new measures in a dedicated measure table and one display folder.
- Treat insight thresholds as business rules, not universal standards.

## Blank-safe comparisons

Missing comparison data should remain blank instead of being presented as 0% growth.

```dax
Revenue Prior Year =
CALCULATE (
    [Total Revenue],
    SAMEPERIODLASTYEAR ( DimDate[Date] )
)

Revenue YoY % =
VAR PriorValue = [Revenue Prior Year]
RETURN
    IF (
        NOT ISBLANK ( PriorValue ) && PriorValue <> 0,
        DIVIDE ( [Total Revenue] - PriorValue, PriorValue )
    )
```

Only label a comparison “MoM” when the context contains one month. For arbitrary selected ranges, implement an equal-length prior range and call it “previous-period growth.”

```dax
Revenue MoM % =
VAR IsSingleMonth =
    COUNTROWS ( VALUES ( DimDate[YearMonth] ) ) = 1
VAR PreviousMonthValue =
    CALCULATE (
        [Total Revenue],
        DATEADD ( DimDate[Date], -1, MONTH )
    )
RETURN
    IF (
        IsSingleMonth
            && NOT ISBLANK ( PreviousMonthValue )
            && PreviousMonthValue <> 0,
        DIVIDE ( [Total Revenue] - PreviousMonthValue, PreviousMonthValue )
    )
```

## Correct endpoint-year CAGR

Do not compare first-year revenue with revenue aggregated across the entire selected range. Compare the first and last data-bearing years.

```dax
Revenue CAGR =
VAR SelectedYears =
    FILTER (
        ALLSELECTED ( DimDate[Year] ),
        NOT ISBLANK ( CALCULATE ( [Total Revenue] ) )
    )
VAR FirstYear =
    MINX ( SelectedYears, DimDate[Year] )
VAR LastYear =
    MAXX ( SelectedYears, DimDate[Year] )
VAR YearIntervals = LastYear - FirstYear
VAR StartValue =
    CALCULATE (
        [Total Revenue],
        REMOVEFILTERS ( DimDate ),
        TREATAS ( { FirstYear }, DimDate[Year] )
    )
VAR EndValue =
    CALCULATE (
        [Total Revenue],
        REMOVEFILTERS ( DimDate ),
        TREATAS ( { LastYear }, DimDate[Year] )
    )
RETURN
    IF (
        YearIntervals > 0
            && StartValue > 0
            && EndValue > 0,
        POWER (
            DIVIDE ( EndValue, StartValue ),
            DIVIDE ( 1, YearIntervals )
        ) - 1
    )
```

This version represents full-calendar-year CAGR. Use a fiscal-year column when appropriate. Keep the result blank for one year or nonpositive endpoints.

## Build the HTML measure

Organize the measure into predictable blocks:

1. Read numeric measures into variables.
2. Produce display strings, using an em dash for unavailable comparisons.
3. Choose positive, negative, and neutral CSS classes.
4. Generate a short insight with `SWITCH ( TRUE (), ... )`.
5. Return one `<style>` block and one card container.

Use single quotes inside HTML attributes so the surrounding DAX strings can use double quotes. Escape dynamic text originating in data before placing it in markup; at minimum replace `&`, `<`, `>`, and quote characters.

```dax
VAR GrowthText =
    IF (
        ISBLANK ( [Revenue YoY %] ),
        "—",
        FORMAT ( [Revenue YoY %], "+0.0%;-0.0%;0.0%" )
    )
```

## Compact and accessible card structure

```html
<div class='flip-card' tabindex='0' role='group' aria-label='KPI card'>
  <div class='flip-card__inner'>
    <section class='flip-card__face flip-card__front'>Front content</section>
    <section class='flip-card__face flip-card__back'>Back content</section>
  </div>
</div>
```

```css
* { box-sizing: border-box; }

#htmlContent,
.htmlViewerEntry {
  width: 100%;
  height: 170px;
  min-height: 170px;
  margin: 0;
  padding: 2px;
  overflow: hidden;
}

.flip-card {
  width: 100%;
  height: 166px;
  min-height: 166px;
  perspective: 1000px;
}

.flip-card__inner {
  position: relative;
  width: 100%;
  height: 166px;
  min-height: 166px;
  transition: transform 0.55s ease;
  transform-style: preserve-3d;
}

.flip-card:hover .flip-card__inner,
.flip-card:focus .flip-card__inner,
.flip-card:focus-within .flip-card__inner {
  transform: rotateY(180deg);
}

.flip-card__face {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 166px;
  min-height: 166px;
  overflow: hidden;
  backface-visibility: hidden;
  border: 1px solid #E5E7EB;
  border-left: 4px solid #0F9D8D;
  border-radius: 8px;
  background: #FFFFFF;
}

.flip-card__front {
  background-image:
    radial-gradient(circle at 1px 1px, rgba(15, 118, 110, 0.15) 0.7px, transparent 0.8px),
    radial-gradient(circle at 1px 1px, rgba(245, 158, 11, 0.08) 0.6px, transparent 0.7px),
    linear-gradient(135deg, rgba(240, 253, 250, 0.45) 0%, #FFFFFF 70%);
  background-position: 0 0, 4px 4px, 0 0;
  background-size: 8px 8px, 8px 8px, 100% 100%;
}

.flip-card__back {
  background-color: #F0FDFA;
  background-image:
    radial-gradient(circle at 1px 1px, rgba(15, 118, 110, 0.18) 0.7px, transparent 0.8px),
    linear-gradient(135deg, #F0FDFA 0%, #CCFBF1 100%);
  background-size: 8px 8px, 100% 100%;
  transform: rotateY(180deg);
}

@media (prefers-reduced-motion: reduce) {
  .flip-card__inner { transition: none; }
}
```

HTML Content does not always give a percentage-height chain a definite containing block. A `min-height` on the card is insufficient: the absolutely positioned faces can collapse to a short title strip. Use one compatible explicit height on the custom visual wrappers, card, inner wrapper, and faces. Keep width fluid and use responsive horizontal spacing and typography. The compact reference uses a 190-pixel Power BI visual container with a 166-pixel card.

The article's published revenue-card CSS uses teal linear gradients and does not contain a separate dot or grid declaration. The layered radial gradients above intentionally reproduce the subtle micro-pattern visible in the scaled card screenshot while keeping the implementation self-contained.

For the four-KPI reference strip, create four independent 280-by-190 visuals. Each visual binds one HTML measure, which keeps each card's focus, flip state, and query binding independent.

## Configure Power BI

1. Install an approved HTML Content edition from AppSource.
2. Bind only the HTML measure to the visual's **Values** role.
3. Use the HTML renderer.
4. Disable the visual container title and background.
5. For a 1280-pixel page, place four 280-by-190 containers with consistent horizontal gaps.
6. Validate the report in both Power BI Desktop and the Power BI Service.

For PBIR source authoring with current HTML Content (lite), use visual type `htmlContent443BE3AD55E043BF878BED274D3A6865` and data role `content`. AppSource public visuals are loaded automatically by Power BI Desktop; private `.pbiviz` packages follow a different resource workflow.

## Production caveats

- Tenant policy can block or restrict custom visuals.
- HTML Content (lite) is certified but sanitizes tags, attributes, URLs, and CSS.
- The regular edition is more permissive but uncertified.
- Power BI Desktop and Service can render complex HTML differently.
- Touch-only use cannot depend on hover; keep the front useful and support focus where possible.
- Provide the insight in an accessible tooltip or detail area when accessibility is critical.
- Keep generated HTML compact because every filter interaction recalculates the measure.
- Never inject untrusted data into HTML without escaping it.

## Validation checklist

- Test no date filter, one period, and multiple periods.
- Test missing and zero prior values.
- Test blank or negative KPI values.
- Test long labels and insight text.
- Test narrow and tall containers.
- Confirm every face renders at full height; a colored title strip with missing body content indicates a collapsed percentage-height chain.
- Test keyboard focus, touch, and reduced-motion settings.
- Compare Desktop and Service rendering.
- Confirm tenant approval and the expected HTML Content edition.
