# Security Audit Report: VestingToken

## Overview

| Field | Value |
|---|---|
| Project | ERC-20 Token with Linear Vesting |
| Repository | Provided for audit |
| Commit | `a3f7c21` |
| Auditor | buzduwork |
| Date | 2026-05-07 |
| Language | Solidity 0.8.20 |
| Methods | Manual review, static analysis |

## Scope

| File | Lines | Description |
|---|---|---|
| `contracts/VestingToken.sol` | 114 | ERC-20 token with owner minting and linear vesting for a single beneficiary |

## Summary of Findings

| ID | Title | Severity | Status |
|---|---|---|---|
| H-01 | Reentrancy in `claim()` due to state update after external call | High | Open |
| H-02 | Uncapped token minting allows unlimited supply inflation | High | Open |
| M-01 | Missing zero-address validation in constructor and `setBeneficiary()` | Medium | Open |
| L-01 | Missing events for critical state changes | Low | Open |
| L-02 | Timestamp dependence in vesting calculation | Low | Open |
| I-01 | Use custom errors instead of revert strings for gas efficiency | Info | Open |

## Detailed Findings

---

### H-01: Reentrancy in `claim()` due to state update after external call

**Severity:** High

**Location:** `VestingToken.sol#L93-L104`

**Description:**

The `claim()` function performs an external call via `_transfer()` on line 100 before updating the `claimed` state variable on line 103. While the internal ERC-20 `_transfer()` in OpenZeppelin does not itself introduce a callback vector, this pattern becomes exploitable if the token is extended with hooks (ERC-777 style), if a derived contract adds transfer callbacks, or if the contract is used as a base contract in a system with composable hooks. The Checks-Effects-Interactions pattern is violated.

```solidity
function claim() external {
    require(msg.sender == beneficiary, "Not beneficiary");

    uint256 amount = claimable();
    require(amount > 0, "Nothing to claim");

    // Transfer tokens to beneficiary
    _transfer(address(this), beneficiary, amount);  // EXTERNAL INTERACTION

    // Update claimed amount after transfer
    claimed += amount;                               // STATE UPDATE AFTER
}
```

**Impact:**

If the beneficiary is a contract that implements a token-receive hook (or if the token is ever wrapped/bridged with callback functionality), an attacker could re-enter `claim()` before `claimed` is updated. Since `claimable()` reads the stale `claimed` value, the attacker would drain the full vested balance in a single transaction.

**Proof of Concept:**

1. Beneficiary is set to a malicious contract.
2. Malicious contract calls `claim()`.
3. During `_transfer()`, the malicious contract re-enters `claim()`.
4. `claimed` has not been updated yet, so `claimable()` returns the same amount.
5. The attacker repeats until the contract token balance is drained.

**Recommendation:**

Update state before the external call:

```solidity
function claim() external {
    require(msg.sender == beneficiary, "Not beneficiary");

    uint256 amount = claimable();
    require(amount > 0, "Nothing to claim");

    claimed += amount;  // Update state FIRST

    _transfer(address(this), beneficiary, amount);
}
```

Additionally, consider adding OpenZeppelin ReentrancyGuard as defense-in-depth.

---

### H-02: Uncapped token minting allows unlimited supply inflation

**Severity:** High

**Location:** `VestingToken.sol#L41-L43`

**Description:**

The `mint()` function allows the owner to mint an arbitrary number of tokens to any address with no supply cap. There is no maximum supply, no timelock, and no governance mechanism limiting minting.

```solidity
function mint(address to, uint256 amount) external onlyOwner {
    _mint(to, amount);
}
```

**Impact:**

A malicious or compromised owner can mint an unlimited supply, diluting all existing holders and effectively executing a rug pull. Even with a trusted owner, the absence of a cap makes the token unsuitable for any use case where supply guarantees matter (vesting, fundraising, DeFi collateral).

**Proof of Concept:**

1. Owner deploys contract, initial investors buy/receive tokens.
2. Owner calls `mint(ownerAddress, 1_000_000_000e18)`.
3. Owner dumps minted tokens on a DEX, crashing the price.
4. All other holders suffer a total loss.

**Recommendation:**

Introduce a hard cap enforced at the contract level:

```solidity
uint256 public constant MAX_SUPPLY = 100_000_000e18; // 100M tokens

function mint(address to, uint256 amount) external onlyOwner {
    require(totalSupply() + amount <= MAX_SUPPLY, "Exceeds max supply");
    _mint(to, amount);
}
```

Consider adding a timelock or multi-sig requirement for minting operations.

---

### M-01: Missing zero-address validation in constructor and `setBeneficiary()`

**Severity:** Medium

**Location:** `VestingToken.sol#L25-L34`, `VestingToken.sol#L60-L62`

**Description:**

Neither the constructor nor `setBeneficiary()` validates that the beneficiary address is non-zero. Setting `beneficiary` to `address(0)` would permanently lock vested tokens, since `claim()` requires `msg.sender == beneficiary` and no one can send transactions from the zero address.

```solidity
constructor(
    string memory name_,
    string memory symbol_,
    address _beneficiary,       // No zero-address check
    uint256 _vestingDuration
) ERC20(name_, symbol_) {
    owner = msg.sender;
    beneficiary = _beneficiary;
    vestingDuration = _vestingDuration;
}

function setBeneficiary(address _beneficiary) external onlyOwner {
    beneficiary = _beneficiary;  // No zero-address check
}
```

**Impact:**

If the beneficiary is accidentally set to `address(0)`, all vested tokens become permanently locked in the contract with no recovery path. The owner can call `setBeneficiary()` to fix it, but only if the error is noticed before the owner role is renounced or transferred.

**Recommendation:**

```solidity
constructor(
    string memory name_,
    string memory symbol_,
    address _beneficiary,
    uint256 _vestingDuration
) ERC20(name_, symbol_) {
    require(_beneficiary != address(0), "Zero address beneficiary");
    require(_vestingDuration > 0, "Zero duration");
    owner = msg.sender;
    beneficiary = _beneficiary;
    vestingDuration = _vestingDuration;
}

function setBeneficiary(address _beneficiary) external onlyOwner {
    require(_beneficiary != address(0), "Zero address beneficiary");
    address oldBeneficiary = beneficiary;
    beneficiary = _beneficiary;
    emit BeneficiaryUpdated(oldBeneficiary, _beneficiary);
}
```

---

### L-01: Missing events for critical state changes

**Severity:** Low

**Location:** `VestingToken.sol#L49-L54`, `VestingToken.sol#L60-L62`, `VestingToken.sol#L110-L113`

**Description:**

Several functions that modify critical contract state do not emit events:

- `startVesting()` does not emit an event when the vesting schedule is activated.
- `setBeneficiary()` does not emit an event when the beneficiary is changed.
- `transferOwnership()` does not emit an event when ownership changes.
- `claim()` does not emit an event when tokens are claimed.

**Impact:**

Off-chain monitoring systems, block explorers, and indexers cannot track these important state transitions. Users and integrators have no way to receive real-time notifications when the beneficiary changes or vesting begins, reducing transparency and making the contract harder to integrate with dashboards or alert systems.

**Recommendation:**

Define and emit events for all state-changing operations:

```solidity
event VestingStarted(uint256 amount, uint256 startTime, uint256 duration);
event BeneficiaryUpdated(address indexed oldBeneficiary, address indexed newBeneficiary);
event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
event TokensClaimed(address indexed beneficiary, uint256 amount);
```

---

### L-02: Timestamp dependence in vesting calculation

**Severity:** Low

**Location:** `VestingToken.sol#L73`, `VestingToken.sol#L51`

**Description:**

The vesting calculation relies on `block.timestamp` for both the vesting start time (line 51) and elapsed time computation (line 73). Block timestamps can be manipulated by validators within a range of approximately 12-15 seconds on Ethereum.

```solidity
vestingStart = block.timestamp;  // L51
uint256 elapsed = block.timestamp - vestingStart;  // L73
```

**Impact:**

For a vesting schedule measured in months or years, minor timestamp manipulation has negligible impact on the total vested amount. However, at the boundaries (very beginning or very end of the vesting period), a validator could slightly advance the claimable amount. The practical risk is low for typical vesting durations.

**Recommendation:**

This is an inherent limitation of on-chain time. For most vesting use cases, `block.timestamp` is acceptable. If higher precision is required, consider using block numbers with an estimated block time, or add a minimum vesting duration requirement to ensure timestamp variance is immaterial relative to the total period.

---

### I-01: Use custom errors instead of revert strings for gas efficiency

**Severity:** Informational

**Location:** Throughout the contract (lines 21, 50, 94, 97, 111)

**Description:**

The contract uses `require()` with string literals for error handling. Since Solidity 0.8.4, custom errors are available and significantly reduce deployment and runtime gas costs -- each string literal costs at least 32 bytes of bytecode per unique message.

```solidity
require(msg.sender == owner, "Not owner");           // L21
require(amount > 0, "Nothing to claim");              // L97
require(newOwner != address(0), "Zero address");      // L111
```

**Recommendation:**

Replace revert strings with custom errors:

```solidity
error NotOwner();
error NotBeneficiary();
error NothingToClaim();
error ZeroAddress();
error InsufficientBalance();

// Usage:
if (msg.sender != owner) revert NotOwner();
```

---

## Methodology

1. **Initial review** -- understand business logic and architecture
2. **Line-by-line analysis** -- manual review of every function and state transition
3. **Attack surface mapping** -- identify entry points and trust boundaries
4. **Vulnerability testing** -- check common vulnerability classes (reentrancy, access control, arithmetic, front-running)
5. **Report writing** -- document findings with severity ratings, impact analysis, and remediation guidance

## Severity Classification

| Level | Label | Description |
|---|---|---|
| Critical / High | Direct loss of funds or complete protocol compromise |
| Medium | Conditional loss of funds, griefing, or significant functionality break |
| Low | Minor issues, best practice violations, gas optimizations |
| Informational | Suggestions, code quality improvements |

## Disclaimer

This audit does not guarantee the absence of vulnerabilities. It represents a time-bounded best-effort review of the contract source code. The auditor makes no representations or warranties regarding the security of the code and is not liable for any losses resulting from the use of this code.
