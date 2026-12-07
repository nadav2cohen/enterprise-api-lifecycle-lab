# 19 — Cost Estimation

- **Pricing date:** 2026-12-07 · **Currency:** USD · **Source:** Azure Retail Prices API (`https://prices.azure.com/api/retail/prices`),
  pay-as-you-go list prices, `priceType eq 'Consumption'`. Monthly = hourly × 730.
- **Exclusions:** taxes, enterprise agreement/CSP discounts, data egress beyond free allowances, Defender plans, support plans.
- Your actual bill depends on your agreement. Re-run the query for your region before deploying:

```bash
curl -s "https://prices.azure.com/api/retail/prices?currencyCode='USD'&\$filter=serviceName%20eq%20'API%20Management'%20and%20armRegionName%20eq%20'westeurope'%20and%20priceType%20eq%20'Consumption'" \
  | jq -r '.Items[] | [.skuName, .meterName, .retailPrice, .unitOfMeasure] | @tsv'
```

## 19.1 Unit prices (list)

| Service / SKU | West Europe | Israel Central | Notes |
|---|---|---|---|
| APIM Developer | $0.0658/h → **$48.03/mo** | $0.0658/h → $48.03/mo | No SLA; billed while idle; cannot be stopped |
| APIM Basic | $147.17/mo | $162.06/mo | |
| APIM Basic v2 | $150.00/mo (10M calls incl.) | **not available** | |
| APIM Standard | $686.71/mo | $755.55/mo | |
| APIM Standard v2 | $700.00/mo (50M calls incl.) | **not available** | |
| APIM Consumption | 1M calls free, then $0.035/10K | $0.0385/10K | No developer portal, no rate-limit-by-key → not suitable |
| API Center Free | $0 | **service not available** | 200 APIs, 1 linked source |
| API Center Standard | $698.98/mo | not available | Free if linked APIM is Standard/Standard v2/Premium/Premium v2 |
| App Service Linux B1 | $0.018/h → **$13.14/mo** | (not queried) | |
| App Service Linux S1 | $69.35/mo | | |
| Log Analytics ingestion | first 5 GB $0, then $2.99/GB | | 31 days retention included |
| Storage (TF state, LRS hot) | < $1/mo | | KB-sized state files |
| Key Vault Standard | ~$0.03 per 10K operations | | Only if deployed |

## 19.2 Lab options (West Europe)

| Component | Option 1 — **Minimum-cost lab (proposed)** | Option 2 — Recommended lab (production-like tiers) |
|---|---|---|
| APIM DEV | Developer — $48.03 | Developer — $48.03 |
| APIM PROD | Developer — $48.03 | Basic v2 — $150.00 |
| App Service | 1 × Linux B1 (2 apps) — $13.14 | 2 × Linux B1 — $26.28 |
| API Center | Free — $0 | Free — $0 |
| Log Analytics / App Insights | ~$0–5 (lab traffic < 5 GB) | ~$0–5 |
| Storage + Key Vault | ~$1 | ~$1 |
| GitHub Actions | $0 within included usage (see 19.4) | $0 |
| **Estimated total / month** | **≈ $110–115** | **≈ $225–230** |
| Approx. per day | ≈ $3.7 | ≈ $7.5 |

The enterprise reference (Standard v2 ×2 + API Center Standard included + S1 plans) is ≈ $1,540/month and is **not** proposed for this lab.

## 19.3 What costs money while idle
- **APIM Developer/Basic/Standard (classic) and v2 units:** billed per hour whether or not traffic flows. Deleting the instance is the only way to stop charges (soft-deleted APIM must also be purged to reuse the name).
- **App Service plan B1:** billed per hour even with zero requests (stopping the web apps does not stop plan billing).
- Log Analytics, Storage, Key Vault, API Center Free: usage-based, negligible when idle.

## 19.4 GitHub
- GitHub Free: $12 of included Actions compute per month for private repos (≈ 2,000 Linux minutes); public repos use standard runners for free.
- Estimated lab usage: ~300–600 Linux minutes over the project (APIM extract/publish and Terraform jobs are 2–10 min each).
- GitHub Pro (if chosen, see ADR-010): $4/user/month (verify current price at github.com/pricing).

## 19.5 Cost controls applied
- Tags `cost-class=lab` on every resource; optional budget alert on the lab resource groups (`az consumption budget`, approval required).
- Cleanup script (`scripts/cleanup/`) deletes only the three lab resource groups after explicit confirmation.
- Developer-tier APIM takes 30–40 minutes to create — tear down only when the lab is finished, not between demos.
