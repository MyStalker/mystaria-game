# Imperial exchange | First clearing checks

30 December 2026. Arithmetic checks for [R02-05](R02_05_INVESTMENTS.md), not engine tests. The [bank stress study](R02_04_BANKING.md) is independent.

| Orders | Result |
|---|---|
| Bids 20 at 11 and 40 at 10. Asks 15 at 9 and 30 at 10 | Volume 15, 45, 20 at ascending candidate prices. 45 clear at 10. Cash reconciles to 447.75 + 4.50 = 452.25. |
| Same bids. Asks 15 at 12 and 30 at 13 | No trade at any candidate. Release all locks and age the prior price. |

## What happens after everyone buys what they wanted?

Use 1,000 shares, net assets of 10,000, no earnings history, issue price 10. The 0.9 seller owns 500 and wants 400. The neutral holder owns and wants 300. The 1.1 buyer owns 200, wants 300 and has 1,110 spendable silver above buffer. Keep targets unchanged for four auctions.

Both submitted prices, 9 and 11, clear 100 with zero imbalance. The issue price is equally distant so the lower price wins. The buyer locks 1,105.50, spends 904.50 and retains 205.50 including released cash. Seller gets 895.50. Exchange gets 9. Closing holdings are 400, 300 and 300. Weekly volumes are 100, 0, 0, 0. In week two even a player offering shares at 8 finds no buyer among these three accounts.

**Design finding.** Fixed target holdings exhaust demand. Changing valuations alone cannot restart this market. Keep the static case as a regression test. For the playable trial let owners revisit allocations when real obligations or investable savings change. Recalculate desired shares as floor of target portfolio fraction times investable wealth divided by positive assessed value per share. Exclude pledged assets, emergency cash and committed payments. Cap new bids by settled cash after fees. Freeze targets within a session. Log the reason for each revision. Do not refill NPC wallets or force a trade.

Example follow-up fixture. A clerk saves 101 from posted wages and allocates it to the carrier at assessed value 10. Ten shares at a limit of 10 require 100.50. A player offers ten at 8. With last trade 9, the lower tie price is 8. Buyer pays 80.40, seller gets 79.60, fees total 0.80. Deduct the wages from the employer exactly once. Test this dynamic rule against actual workplace budgets before adoption.