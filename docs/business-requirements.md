# Sales & Customer Analytics

## Business Requirements and KPI Definitions

**Author:** Rohit Mendhekar  
**Domain:** Retail & Consumer Analytics  
**Dataset:** dunnhumby – The Complete Journey  
**Technology:** Databricks SQL, Python and Power BI

---

## 1. Business Overview

A grocery retailer operates multiple stores and maintains
historical transaction records, household purchasing
information, product attributes and promotional campaign
data.

The retailer aims to improve commercial performance through
a better understanding of sales trends, customer purchasing
behaviour, product relationships and marketing performance.

## 2. Business Problem

Management requires a consolidated analytical view to
understand the factors associated with sales performance,
customer engagement and promotional activity.

The business needs to determine whether changes in sales
are associated with customer participation, shopping
frequency, basket value or product mix.

Management also needs to identify valuable customer
segments, cross-selling opportunities and promotional
strategies that warrant further investment or testing.

## 3. Project Objectives

- Evaluate sales performance and identify its key drivers.
- Analyse customer purchasing frequency and spending patterns.
- Segment households based on purchasing behaviour.
- Identify customer retention and re-engagement opportunities.
- Discover product associations and cross-selling opportunities.
- Evaluate marketing campaign participation and redemption.
- Investigate relationships between promotions and repeat purchases.
- Develop actionable, evidence-based business recommendations.

## 4. Key Stakeholders

| Stakeholder | Business Responsibility |
|---|---|
| Retail Director | Overall commercial performance |
| Sales Manager | Sales growth and purchasing trends |
| CRM Manager | Customer engagement and retention |
| Category Manager | Product performance and assortment |
| Marketing Manager | Campaign and promotional performance |
| Senior Management | Strategic planning and resource allocation |

## 5. Project Scope

### In Scope

- Sales and revenue analysis
- Customer segmentation
- Customer retention and purchase frequency
- Product and category analysis
- Market basket analysis
- Campaign redemption analysis
- Promotional performance analysis
- Interactive business intelligence dashboards

### Out of Scope

- Profitability analysis due to unavailable product costs
- Geographic analysis due to unavailable store locations
- Inventory optimization due to unavailable stock levels
- E-commerce channel analysis
- Causal measurement of promotional effectiveness


## 6. Stakeholder Business Questions

### 6.1 Sales Performance Analysis

**Stakeholder:** Sales Manager

**Business Objective:** Identify the underlying drivers
of sales performance and growth.

| ID | Business Question |
|---|---|
| SQ01 | How have weekly sales changed over time? |
| SQ02 | Is sales growth driven by more customers, higher purchase frequency or increased basket value? |
| SQ03 | Which departments and product categories contribute most to sales? |
| SQ04 | Which categories are experiencing declining sales? |
| SQ05 | How concentrated are sales among the highest-performing products? |
| SQ06 | How does purchasing behaviour vary across hours and days? |

### 6.2 Customer Segmentation and Retention

**Stakeholder:** CRM Manager

**Business Objective:** Identify valuable customer segments
and opportunities to improve customer engagement.

| ID | Business Question |
|---|---|
| CQ01 | How frequently do households purchase? |
| CQ02 | Which customer segments generate the highest sales? |
| CQ03 | How concentrated are sales among the top 20% of households? |
| CQ04 | Which previously valuable households show declining engagement? |
| CQ05 | How many households return within 30, 60 and 90 days of an observed purchase? |
| CQ06 | How does purchasing behaviour vary across demographic groups with available information? |
| CQ07 | Which households should be prioritized for re-engagement campaigns? |

### 6.3 Product and Market Basket Analysis

**Stakeholder:** Category Manager

**Business Objective:** Identify product relationships and
cross-selling opportunities.

| ID | Business Question |
|---|---|
| PQ01 | Which products have the highest household penetration? |
| PQ02 | Which product categories are frequently purchased together? |
| PQ03 | Which product combinations demonstrate strong purchasing associations? |
| PQ04 | Which categories contribute to larger basket values? |
| PQ05 | How does private-label performance compare with national brands? |
| PQ06 | Which product combinations should be considered for cross-selling experiments? |

### 6.4 Marketing Campaign Analysis

**Stakeholder:** Marketing Manager

**Business Objective:** Evaluate campaign participation,
coupon redemption and customer engagement.

| ID | Business Question |
|---|---|
| MQ01 | What percentage of targeted households redeem at least one coupon? |
| MQ02 | Which campaign types achieve the highest redemption rates? |
| MQ03 | Which campaigns generate the highest household participation? |
| MQ04 | How does purchasing behaviour differ between redeemers and non-redeemers? |
| MQ05 | Which customer segments demonstrate the highest campaign response? |
| MQ06 | How does customer spending change before, during and after campaigns? |

### 6.5 Discount and Promotional Analysis

**Stakeholder:** Retail Director and Marketing Manager

**Business Objective:** Assess purchasing behaviour associated
with discounts and promotional activity.

| ID | Business Question |
|---|---|
| DQ01 | What proportion of recorded sales comes from discounted purchases? |
| DQ02 | How does basket value differ between discounted and non-discounted purchases? |
| DQ03 | Are retail discounts associated with higher repeat purchase rates for the same household and product? |
| DQ04 | How does sales performance vary across display, mailer and combined promotional placements? |
| DQ05 | Are national-brand promotions associated with changes in private-label sales? |
| DQ06 | Do promotional sales increases coincide with lower sales in subsequent weeks? |

## 7. Business Decisions Supported

The analysis will support the following management decisions.

- Prioritization of underperforming product categories.
- Identification of high-value and disengaging households.
- Selection of customer segments for retention campaigns.
- Identification of product bundling opportunities.
- Selection of marketing campaigns for further testing.
- Evaluation of discount and promotional strategies.
- Prioritization of sales improvement initiatives.

## 8. Analytical Considerations

- Customer analysis is performed at household level.
- Historical purchases represent observed activity within
  the available dataset.
- Campaign comparisons exclude incomplete observation periods.
- Demographic analysis is restricted by partial data coverage.
- Unmatched promotional records are classified separately.
- Statistical associations do not establish causation.
- Recorded sales do not represent profit.