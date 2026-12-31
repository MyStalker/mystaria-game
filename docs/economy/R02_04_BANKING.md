# R02-04 | Who can afford to lend?

30 December 2026 · Design study for [money and credit](ECONOMY_MASTER_PLAN.md), following [the missing medicine cart](R02_03_STATUS.md). Banking, investments and an Imperial stock market are requested scope. All institutions, eligibility rules, prices and rates below are proposals. No runtime or shared canon changes. Preserve [slice commerce](../../COMMERCE_DESIGN.md).

## At the counter

The clerk quotes what you can withdraw today, the date locked funds return, the total due on each loan and the specific property at risk. The player can leave silver for travel, save toward a workshop or underwrite a shipment. A merchant who needs cash before a fair can sell an invoice or pledge it for a loan, never both. Prototype the pledge first.

| Contract | Customer receives | Bank obligation |
|---|---|---|
| Custody | Sealed goods or restricted funds on agreed release terms, no yield | Segregated inventory. Never lend it or count it in reserves. Quote storage separately. |
| Current | Spendable balance, 0% | Pay on demand. A distant draft locks its face value immediately. |
| Savings | 2% nominal yearly, withdrawable | Interest on settled daily closing principal, credited monthly. |
| Term | 4% nominal yearly, 90 or 365 days | Simple interest at maturity. No automatic renewal. Early release only by agreement, principal back with accrued yield forfeited. |
| Secured trade note | Invoice advance up to 70% of independently collectible face | 9% simple yearly plus 1% once per draw. Disclose cash received and payoff before signing. |
| Clinic revolver | Repeated draws against approved limit | Preserve the separate R02 monthly convention below. |

Use world days and a trial 365-day financial year. For each settled day accumulate principal × annual fraction / 365. Carry sub-cent remainder, post half-up to hundredths once per account per settlement and carry the signed difference. Aggregate split lots with identical owner, terms and dates. Close once with final rounding. Only posted savings interest compounds. A 1,000 deposit for 90 days at term returns 1,009.86. A 1,000 note over those days costs 1,032.19 including principal. A 30-day savings period on 1,000 earns 1.64. No wall-clock income, reset on travel or interest on intraday transfers. Advance all business costs, maturities and deliveries together during rest. Keep rates fixed for existing term contracts. Reprice new ones only after notice.

A draft names the payee, issuer, currency, destination and expiry. Quote the actual courier, verification and clearing charge. Reserve destination cash before promising a payout. A unique claim moves from locked to paid or cancelled exactly once after confirmation. Network interruption leaves it pending. On expiry require reconciliation before unlocking. Local ledger transfers move a liability, cash withdrawals consume liquidity. No instant global vault. Track currency and branch separately.

For overdue notes freeze further draws, notify the borrower, offer one negotiated extension or collect pledged proceeds. Apply documented sale costs, interest and principal in that order, return surplus, write down unrecoverable debt and reduce future limits. Do not seize quest items. A receivable has one pledge ID. Exclude disputed, already paid, restricted and self-issued bills. Never lend against a quoted share price in this version.

## An ordinary bank under stress

Opening balance in silver, illustrative. Owners put in 4,000. Customers hold 4,000 current, 6,000 savings and 10,000 one-year term. Assets are 16,000 cash and 8,000 performing notes. The latter are illiquid until paid. Custody assets sit outside both totals. Keep 2,000 cash for operations. Before new lending subtract scheduled outflows and undrawn commitments. The following isolated tests assume other cash movements net to zero through the peak.

| Immediate withdrawals | Cash available for clinic after floor | Cases whose full peak fits before borrower limit |
|---:|---:|---:|
| 0 | 14,000 | 6 of 8 |
| 5,000 | 9,000 | 6 of 8 |
| 6,000 | 8,000 | 2 of 8 |
| 8,000 | 6,000 | 0 of 8 |

A 9,000 facility withstands 5,000 withdrawn. To promise that facility even if all 10,000 demand balances leave, secure another 5,000 in callable funding or reduce other lending by that much before opening. A full 10,000 term maturity is a separate scheduled outflow. Require a dated repayment ladder before accepting it. No assumed rollover. For an existing commitment seek actual interbranch cash, owner capital or sale of performing notes at a disclosed haircut. If unavailable show arrears and settlement delays. Solvency and cash availability are separate. Losses reduce equity first. At nonpositive equity halt new business and enter resolution. Deposit guarantees and legal priority remain open.

Annual viability check in the full-payment monthly case, without withdrawals. Assume the other notes earn 9% for a year and no fees. The bank takes 720 plus 968.08 in clinic charges. With 12 equal savings periods and reinvestment, savings cost about 121.11 and term costs 400. Allow 800 operations. Roughly 366.97 remains before losses, taxes and distributions. A 10% principal loss on the other book alone wipes out that margin. The 800 is a shared counter allocation, not a staffed branch budget. Reprice or reject if actual staffing and losses exceed capacity. The older credit.csv 4% funding allowance is an alternative costing method. Never deduct it again here.

## Reproduce the underwriting test

Use months.csv and joint.csv from Mystaria-R02-03.zip, indexed in the preceding checkpoint. [Results for all eight cases](R02_04_CREDIT.csv). All 96 monthly cash identities and charges reconciled. Start each case with zero clinic cash and debt. For each month in order:

1. Draw the positive shortfall between clinic cost and opening cash. Add it to opening debt to get peak exposure before receipts.
2. Charge 0.75% of that exposure plus 1% of the new draw, rounded together to cents. This replaces daily trade-note terms.
3. Verify closing cash less closing debt equals opening net cash less cost plus receipts less tax and finance. Record the first month exposure exceeds each tested limit. Zero means no breach.
4. The CSV retains the original unconstrained outcomes. On a real breach stop before procurement and replan deliveries. Later rows are counterfactual needs, never funded results.

March monthly exposure is 3,258.80 outstanding plus 4,601.34 purchases. At 8,000 available only 139.86 remains. Every-two-month deliveries instead need 8,322.04 even without theft. With late dues a 9,000 line still works, but only 358.47 survives the year. Without the mutual, March breaches 9,000 and December ends 11,994.73 in debt. Seek replacement payers or reduce commitments before extending more credit. The estate's separate 30,963.81 seasonal float cannot come from the same 16,000 till.

## Boundaries

Use the current new-mystaria-codex main, Corpus/03-economy chapters 09 and 39 and companion 01, 02 and 04. Silver is a comparison unit. Keep House Scrip issuer restrictions, Imperial Scale redemption and Vitae assay unresolved where undocumented. Never turn Gems, Glints, Favor, restricted church balances or quest allocations into lending capital. No automatic credit rights by citizenship. No new obligations for the starting player.

Next test a private investment and Imperial exchange, then bind lender limits to actual workplace cash flows. Confirm operating costs, bank access, calendar, default law and redemption before adoption.