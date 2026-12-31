# R02-05 | Investing in Mystaria

30 December 2026 · Requested design expansion. Proposed rules and fictional trials for the wider game. No canon, implementation or slice changes. See [banking](R02_04_BANKING.md), [district study](R02_03_STATUS.md) and [master plan](ECONOMY_MASTER_PLAN.md).

## The first investment decision

A workshop offers you a tenth of its profits. Its order book shows 800 clocks. The foreman proudly shows you eight busy benches. Ask what the buyers agreed to pay. At the contract price below, those orders still leave a loss. A merchant willing to sign for another 122 clocks is worth finding before you invest.

Give players a choice between financing work, doing it themselves and simply saving. A trip to inspect a warehouse can reveal unsold goods. A contract can secure a buyer. An escort can save a consignment. Every benefit enters the business accounts once. Pay the escort even if the player is a shareholder. Only actual deliveries and payments count toward returns.

| Instrument | Who gets the initial money | What ends the position | Principal risk |
|---|---|---|---|
| Term deposit | Bank | Maturity | Bank failure and locked funds |
| Single shipment | Merchant venture | Sale and final reckoning | Damage, delay, weak demand |
| Workshop stake | Business on issue, seller on transfer | Negotiated sale or liquidation | Fixed costs and no ready buyer |
| Imperial ordinary shares | Issuer on subscription, selling owner thereafter | Matched sale or liquidation | Trading losses, insolvency and thin markets |

### One shipment, playable at a trade counter

An organizer subscribes 600 and the player 400. Buy 900 of cargo and pay 100 for carriage. The 1,000 is fully spent. Sell for 1,200 after selling charges. Repay contributed capital pro rata and split the remaining 200 on the same basis. The player receives 480. At 750 net receipts the player receives 300. With total loss and no insurance the player receives zero and owes nothing further. Show days outstanding and realized gain separately. Never promise a repeatable annual rate.

On partial delivery keep missing lots open until recovered, written off or settled by insurance. Deduct actual claims costs and outstanding liabilities before payouts. Replace a quoted expected loss with the realized result. Never charge both. Self-funded cargo incurs no bank interest payment. Remove embedded financing from the quote before adding actual debt service. Limit subscriptions to the actual lot. Further funding needs fresh consent.

### Buying a workshop stake

Use the December LivingEconomy24 study, 09_orders.py and out/09_clock.csv, center at wage 27, load 0.8, lot 12. This is a manufacturing example outside the Imperial listing sample. Keep the original agreed factory price when orders fall. Requoting each sale at cost plus margin hides business failure.

- Eight employees × 250 days × 27 = 54,000. Add 3,116.72 lease and 4,200 annual plant allowance. Treat the latter as restricted replacement funding for this trial. Do not deduct a second plant charge.
- Capacity is 1,152. Net receipts per sold clock are 79.5975640515 × 0.98. Variable cost is 69.6478685451 less 61,316.7167947 / 921.6, about 3.115. Assume production to order, immediate collection, buyer-paid onward freight and no debt. The retail quote of 113.40 is not factory revenue.
- Illustrative opening capital buys 28,000 of plant and leaves 10,000 free cash. A 3,800 founding contribution buys 10%. No automatic repurchase at cost. Separately round annual receipts and variable expense to cents. Deduct 61,316.72. Restore the cash floor first, then pay at most half of positive current earnings rounded down to cents. Allocate residual cents by largest remainder, stable owner ID for ties.
- [Seven independent years](R02_05_WORKSHOP.csv) each start at the same reserve. At 818 sales lose 56.18. At 819 earn 18.72. At 922 the investor gets 386.62 against 152 on a one-year term at 4%. At 690 the firm has only 357.82 left. Another identical year would need 9,284.36 extra just to meet annual costs. Actual payroll may fail earlier. No guarantee of an exit at 3,800.

The owner can keep earnings for orders, propose new equity with disclosed dilution, or seek a bank facility. Expansion consumes quoted tools, premises and qualified labor before capacity changes. An insolvent firm stops distributions. Pay recognized claims from realized sale proceeds in the locally approved order, then divide any residual by ownership. Until priority is approved, leave contested funds in escrow.

## The Imperial stock exchange

Propose an Imperial chartered exchange where a clerk can show the registered owners, last settled auction and published accounts of each listed enterprise. Branches accept sealed instructions. Connected Imperial cities can relay them faster where Orbcraft service exists. A remote town may receive a printed price after the next auction. Timestamp quotes and orders. Never backdate a late instruction.

Grounding from MyStalker/new-mystaria-codex main, Corpus/01-current-rules/teaching/regions.md and Corpus/03-economy/39_Canopy_Kingdoms_and_Mana_Economy.md. Imperial infrastructure, specialized manufacture and unequal access inform the design. The exchange, names, rights and prices are inventions pending approval. Use silver-equivalent study accounts. A live Scale listing needs a defined settlement unit, eligible owners, registrar, redemption rules and jurisdiction. Keep currencies separate. Do not presume an exchange in every kingdom.

| Trial listing | Watch in the world | What changes in the books |
|---|---|---|
| Ninth Lock Carriage | Access to a navigable Serpentari segment | Completed paid loads, idle crews and detour costs |
| Blue Kiln Nullporcelain | Kiln fuel and rejected batches | Energy expense and saleable yield |
| Meridian Orb Works | Precision tool orders and specialist availability | Fulfilled orders, payroll and warranty repairs |

The same closure can cost Ninth Lock freight revenue and raise Blue Kiln's delivery expense. If the kiln pays a carrier, post that invoice to both parties. Never add a second generic price penalty for the headline. A reopening creates capacity. It does not sell a single load by itself.

### From subscription to dividend

1. Open a finite issue with price, share count, minimum funding, intended spending and close date. Lock cleared subscriptions. Refund a failed issue in full. On success exchange funds for registered shares atomically. Return oversubscription by the published allocation rule. Further issues disclose old and new ownership percentages. No routine share creation.
2. Each operating period record quantities, receipts, receivables, wages, materials, route bills, upkeep, interest, taxes, debt principal and committed cash. Principal repayments consume cash without reducing profit. Unsold output is inventory. Publish sales, profit, available cash, overdue debt and ownership count quarterly. Players may inspect shipment evidence earlier.
3. After quarter-end settlement, snapshot owners and reserve a dividend equal to the lower of half of positive profit after carried losses and unrestricted cash above the next operating floor after commitments. Zero on arrears. Round down to cents. Reserve once and pay those owners on the next settlement date even if they sell. Display the entitlement cutoff in advance.
4. Example issue of 1,000 shares at 10 raises 10,000. Spend 8,000 on equipment and keep 2,000. In a trial quarter bill 5,000, collect 4,200 and pay 4,200 total operating expenses. With no other charges, profit is 800 and cash stays 2,000. A 1,700 floor permits 300, or 0.30 per share. Twenty shares receive 6. The remaining 800 receivable cannot fund a second payout. If only 3,800 arrives, cash falls to 1,600 and the same profit pays zero.

### One weekly call auction

Use whole shares, good-for-one-auction limit orders and a 0.5% fee on each side of executed value. Aggregate per owner, side and listing before rounding fees half-up. Lock seller shares or buyer limit value plus fee. Reject opposite orders by the same beneficial owner, stale instructions, unavailable funds and pledged shares. Allow cancellation before cutoff. No margin, shorts, derivatives or guaranteed market maker.

NPCs need finite silver and shares. For a reproducible first trial give each a target holding, cash buffer and valuation multiple. Use published net assets per share at 60% weight and four times trailing four-quarter earnings per share at 40% weight, flooring each input at zero. Until four reports exist use net assets alone. Multiply by 0.9, 1.0 or 1.1 for three trial valuations. A buyer below target bids up to its valuation within available cash. A seller above target asks its valuation for the excess. Skip zero bids. Do not let valuation directly set the traded price. Test persistent illiquidity before tuning. Exclude unverified inventory markups and duplicate receivables.

At each submitted price count buys at or above it and sells at or below it. Maximize executable volume, then minimize imbalance, then distance to last settled trade or issue price, then choose lower price. Fill better limits first, then earlier accepted orders, then stable order ID. Exchange cash, shares and fees in one durable settlement. Release unused locks. A zero-volume week records no trade and ages the last quote. Show volume and executable bids beside paper wealth.

Worked auction with separate owners. Bids for 20 at 11 and 40 at 10 meet asks for 15 at 9 and 30 at 10. Volumes at 9, 10 and 11 are 15, 45 and 20. Clear 45 at 10. Buyers get 20 and 25. They pay 452.25 total, sellers receive 447.75 and the exchange receives 4.50. The issuer receives zero. The first buyer spends 201. After a 6 dividend and sale at 9 netting 179.10, the realized loss is 15.90.

## Smallest useful playtest

Start with the bank counter, one cargo partnership and one listed carrier. Script the auction above first. Then run with funded NPC orders and compare open, interrupted and restored routes. Keep the clock study as an independent underwriting test. Add the kiln and Orb Works after settlement reconciles.

Persist contract ID, owner, issuer, currency, amount, locks, basis including fees, due dates, interest residual, order sequence, record-date holdings, report version and settlement ID. Replay each event once. Preserve posted results through save and reload. Show a statement separating contributions, withdrawals, realized gain, unpaid claims and estimated resale value.

Acceptance checks beyond the examples above

- Duplicate settlement or a reload between cutoff and payout changes no totals. A sale after record date cannot duplicate a dividend.
- A failed issue, cancelled bid or no-trade auction releases exactly its locks. Outstanding shares equal all holdings including locked shares. Sum cash across buyers, sellers and exchange before and after.
- A merchant cannot pledge sold cargo or fund the same invoice twice. A player purchase from their own firm consumes real silver and stock. Wash trades cannot reset the last price.
- A branch without clearing access leaves transfers pending. A route closure can delay statements and settlement. A solvent but illiquid business can miss payroll. Suppress dividends and show the actual shortfall.
- No profitability or liquidity forecast is verified by the worked examples. Next measure workplace margins, repeat medicine losses, competing suppliers, pooled town liquidity and the frequency of unfilled orders. Confirm calendar pace and access law before production.