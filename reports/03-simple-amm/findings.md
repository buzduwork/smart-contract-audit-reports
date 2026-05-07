# Findings Summary: SimpleAMM

| ID | Title | Severity | Category |
|---|---|---|---|
| C-01 | First depositor inflation attack due to missing minimum liquidity lock | Critical | Economic / Design |
| M-01 | No slippage protection on swaps | Medium | MEV / Front-running |
| L-01 | No deadline parameter on swap allows stale transaction execution | Low | MEV / Front-running |
| L-02 | Missing zero-amount validation on `addLiquidity()` | Low | Input Validation |
| L-03 | No reentrancy protection -- vulnerable if paired with ERC-777 tokens | Low | Reentrancy |
| I-01 | Token addresses should be declared immutable | Informational | Gas Optimization |
