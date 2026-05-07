# Findings Summary: VestingToken

| ID | Title | Severity | Category |
|---|---|---|---|
| H-01 | Reentrancy in `claim()` due to state update after external call | High | Reentrancy |
| H-02 | Uncapped token minting allows unlimited supply inflation | High | Access Control |
| M-01 | Missing zero-address validation in constructor and `setBeneficiary()` | Medium | Input Validation |
| L-01 | Missing events for critical state changes | Low | Best Practice |
| L-02 | Timestamp dependence in vesting calculation | Low | Timestamp Dependence |
| I-01 | Use custom errors instead of revert strings for gas efficiency | Informational | Gas Optimization |
