# Smart Contract Security Audits

Independent security audit reports for Solidity smart contracts.

## Reports

| # | Project | Scope | Findings | Date |
|---|---|---|---|---|
| 01 | [ERC-20 Token with Vesting](reports/01-erc20-vesting/report.md) | Token, vesting | 2H, 1M, 2L, 1I | 2026-05 |
| 02 | [Staking Rewards](reports/02-staking-rewards/report.md) | Staking, rewards | 1H, 2M, 2L, 1I | 2026-05 |
| 03 | [Simple AMM Pool](reports/03-simple-amm/report.md) | DEX, liquidity | 1C, 1M, 3L, 1I | 2026-05 |

## Methodology

Each audit follows a structured approach:
1. **Architecture review** -- understand contract design and intended behavior
2. **Line-by-line analysis** -- manual review of every function and state transition
3. **Attack surface mapping** -- identify entry points, trust boundaries, and privilege levels
4. **Vulnerability testing** -- systematic check against known vulnerability classes (reentrancy, access control, arithmetic, etc.)
5. **Report writing** -- document all findings with severity ratings, impact analysis, and remediation guidance

## Severity Classification

| Level | Description |
|---|---|
| 🔴 Critical / High | Direct loss of funds or complete protocol compromise |
| 🟡 Medium | Conditional loss of funds, griefing, or significant functionality break |
| 🟢 Low | Minor issues, best practice violations, gas optimizations |
| ℹ️ Informational | Suggestions, code quality improvements |

## About

Smart contract security researcher with 13 years of financial markets experience. Focused on DeFi protocols, token contracts, and prediction market systems.

## Contact

Available for security audits -- reach out via Upwork or GitHub.
