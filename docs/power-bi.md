# Power BI model

![Model diagram showing the six relationships](../images/model.webp)

The three fact tables share a household dimension. Use single-direction filtering from each dimension to its fact tables.

| Dimension | Key | Fact tables |
|---|---|---|
| Dim Product | product_id | Fact Sales |
| Dim Date | transaction_day | Fact Sales |
| Dim Household | household_id | Fact Sales, Fact Customer Performance, Fact Campaign |
| Dim Campaign | campaign_id | Fact Campaign |

Sales has one row per recorded transaction line. Customer performance has one row per active household in the 52-week window. Campaign has one row per household and eligible campaign. The disconnected Sales Growth Drivers table supplies the waterfall categories. The measures table holds DAX measures.

A date selection on Dim Date reaches sales directly. Household and campaign views use the fixed SQL reporting windows. To change the period across all pages, update the windows, campaign eligibility, as-of date, report headings and validation baselines together.

## Selected measures

These are excerpts from the report discussion and equivalent formulas for rebuilding core KPIs. They are not a complete model export. Create each measure separately. Format ratios as percentages.

```dax
Previous Active Households =
CALCULATE(
    COUNTROWS('Fact Customer Performance'),
    'Fact Customer Performance'[previous_frequency] > 0
)

Retained Households =
CALCULATE(
    COUNTROWS('Fact Customer Performance'),
    'Fact Customer Performance'[participation_status] = "Retained"
)

Household Retention % =
DIVIDE([Retained Households], [Previous Active Households])

Campaign Assignments = COUNTROWS('Fact Campaign')

Redeemed Assignments = SUM('Fact Campaign'[redemption_flag])

Redemption Rate % = DIVIDE([Redeemed Assignments], [Campaign Assignments])

Overall Redemption Rate % =
CALCULATE(
    [Redemption Rate %],
    REMOVEFILTERS('Dim Household'[customer_segment])
)
```

## Customer Intelligence · RFM Segment Performance

Each row of Fact Customer Performance represents one household with an eligible purchase during weeks 50–101. The matrix uses the same purchase rules as the SQL segmentation. Use the following measures in the matrix, leaving executive measures unchanged.

```dax
RFM Purchase Frequency =
AVERAGE('Fact Customer Performance'[frequency])

RFM Sales per Household =
AVERAGE('Fact Customer Performance'[monetary_value])

RFM Average Basket Value =
DIVIDE(
    SUM('Fact Customer Performance'[monetary_value]),
    SUM('Fact Customer Performance'[frequency])
)
```

Use the display names Purchase Frequency, Sales per Household and Average Basket Value. Show two decimals and format monetary values in US dollars. Sort by Sales per Household descending.

The first two measures give each household equal weight. Average Basket Value divides total eligible sales by total eligible baskets, so every basket has equal weight. The total row recalculates each measure across all eligible households.

[Compare the six segment results with the saved SQL output](validation.md#rfm-matrix).

## Interaction tests

| Selection | Expected result |
|---|---|
| Type A | 3,286 assignments and a segment benchmark of 17.29% |
| Champions | 3,165 assignments and 532 redeemed, or 16.81% |
| Campaign 18 | 1,133 assignments, 214 redeemed, 653 coupon events and 18.89% redemption |
| Mailer Only | About $502.8K and 10.85% of all recorded sales |

Keep campaign selection separate from promotion sales. A household filter may affect both. Clear all selections before saving the default view.
