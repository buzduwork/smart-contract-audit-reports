# Findings Summary: StakingRewards

| ID | Title | Severity | Category |
|---|---|---|---|
| H-01 | No withdrawal delay enables flash loan reward extraction | High | Flash Loan / Economic |
| M-01 | Owner can set arbitrarily high reward rate to drain rewards | Medium | Access Control |
| M-02 | Rewards lost when `totalStaked == 0` during active reward period | Medium | Logic Error |
| L-01 | Missing `stake(0)` and `withdraw(0)` guards | Low | Input Validation |
| L-02 | Event parameters are not indexed for off-chain filtering | Low | Best Practice |
| I-01 | Floating pragma allows compilation with untested compiler versions | Informational | Code Quality |
