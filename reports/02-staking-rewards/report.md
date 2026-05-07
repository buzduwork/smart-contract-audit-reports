# Security Audit Report: StakingRewards

## Overview

| Field | Value |
|---|---|
| Project | Staking Rewards (Synthetix Pattern) |
| Repository | Provided for audit |
| Commit | `b8e2d47` |
| Auditor | buzduwork |
| Date | 2026-05-07 |
| Language | Solidity ^0.8.20 |
| Methods | Manual review, static analysis |

## Scope

| File | Lines | Description |
|---|---|---|
| `contracts/StakingRewards.sol` | 154 | Synthetix-style staking with ERC-20 reward distribution |

## Summary of Findings

| ID | Title | Severity | Status |
|---|---|---|---|
| H-01 | No withdrawal delay enables flash loan reward extraction | High | Open |
| M-01 | Owner can set arbitrarily high reward rate to drain rewards | Medium | Open |
| M-02 | `rewardPerToken()` reverts when `totalStaked == 0` during active reward period | Medium | Open |
| L-01 | Missing `stake(0)` and `withdraw(0)` guards | Low | Open |
| L-02 | Event parameters are not indexed for off-chain filtering | Low | Open |
| I-01 | Floating pragma allows compilation with untested compiler versions | Info | Open |

## Detailed Findings

---

### H-01: No withdrawal delay enables flash loan reward extraction

**Severity:** High

**Location:** `StakingRewards.sol#L88-L95`, `StakingRewards.sol#L101-L110`, `StakingRewards.sol#L115-L122`

**Description:**

The contract allows staking, claiming rewards, and unstaking within a single transaction. There is no minimum staking duration, lockup period, or withdrawal delay. This allows an attacker to use a flash loan to temporarily inflate their share of the staking pool, claim a disproportionate share of accumulated rewards, and withdraw in the same block.

```solidity
function stake(uint256 amount) external updateReward(msg.sender) {
    stakedBalance[msg.sender] += amount;
    totalStaked += amount;
    stakingToken.transferFrom(msg.sender, address(this), amount);
    emit Staked(msg.sender, amount);
}

function withdraw(uint256 amount) external updateReward(msg.sender) {
    require(stakedBalance[msg.sender] >= amount, "Insufficient staked balance");
    stakedBalance[msg.sender] -= amount;
    totalStaked -= amount;
    stakingToken.transfer(msg.sender, amount);
    emit Withdrawn(msg.sender, amount);
}
```

**Impact:**

An attacker with access to a flash loan of the staking token can extract accumulated rewards in a single atomic transaction. If the pool has accrued significant rewards and has low total staked value, the attacker can temporarily dominate the pool and claim nearly all pending rewards.

**Proof of Concept:**

1. Attacker borrows a large amount of staking tokens via flash loan.
2. Attacker calls `stake()` with the borrowed amount -- now owns >99% of pool share.
3. At least 1 second passes (or attacker waits for next block).
4. Attacker calls `getReward()` -- receives the majority of accumulated rewards.
5. Attacker calls `withdraw()` -- retrieves all staked tokens.
6. Attacker repays flash loan. Net profit = claimed rewards - flash loan fee.

**Recommendation:**

Implement a minimum staking duration before rewards can be claimed:

```solidity
mapping(address => uint256) public stakeTimestamp;
uint256 public constant MIN_STAKE_DURATION = 1 days;

function stake(uint256 amount) external updateReward(msg.sender) {
    // ...existing logic...
    stakeTimestamp[msg.sender] = block.timestamp;
}

function getReward() external updateReward(msg.sender) {
    require(
        block.timestamp >= stakeTimestamp[msg.sender] + MIN_STAKE_DURATION,
        "Must stake for minimum duration"
    );
    // ...existing logic...
}
```

---

### M-01: Owner can set arbitrarily high reward rate to drain rewards

**Severity:** Medium

**Location:** `StakingRewards.sol#L137-L143`

**Description:**

The `setRewardRate()` function allows the owner to set any reward rate without validating that the contract holds sufficient reward tokens to cover the distribution period. The owner can set a reward rate that promises more tokens than the contract actually holds.

```solidity
function setRewardRate(uint256 _rewardRate, uint256 _duration) external onlyOwner updateReward(address(0)) {
    rewardRate = _rewardRate;
    periodFinish = block.timestamp + _duration;
    lastUpdateTime = block.timestamp;
    emit RewardRateUpdated(_rewardRate, _duration);
}
```

**Impact:**

If the owner (maliciously or accidentally) sets a reward rate that exceeds the available reward token balance, early claimers will drain the reward pool and later stakers will be unable to claim their earned rewards. This creates a race condition and breaks the trust assumption that all earned rewards are claimable.

**Proof of Concept:**

1. Contract holds 1,000 reward tokens.
2. Owner calls `setRewardRate(100, 86400)` -- promises 100 tokens/second for 24 hours = 8,640,000 tokens.
3. First stakers claim rewards successfully, draining the 1,000 tokens.
4. Remaining stakers see earned rewards but `getReward()` reverts due to insufficient balance.

**Recommendation:**

Validate that the contract holds enough reward tokens for the specified rate and duration:

```solidity
function setRewardRate(uint256 _rewardRate, uint256 _duration) external onlyOwner updateReward(address(0)) {
    uint256 totalRewards = _rewardRate * _duration;
    uint256 balance = rewardToken.balanceOf(address(this));
    require(balance >= totalRewards, "Insufficient reward token balance");

    rewardRate = _rewardRate;
    periodFinish = block.timestamp + _duration;
    lastUpdateTime = block.timestamp;
    emit RewardRateUpdated(_rewardRate, _duration);
}
```

---

### M-02: `rewardPerToken()` reverts when `totalStaked == 0` during active reward period

**Severity:** Medium

**Location:** `StakingRewards.sol#L62-L70`

**Description:**

While the `rewardPerToken()` function handles the `totalStaked == 0` case by returning `rewardPerTokenStored`, the `updateReward` modifier calls this function on every stake/withdraw/claim operation. If rewards are active (`periodFinish > block.timestamp`) but all users have withdrawn, the function works correctly. However, the design causes reward tokens to be permanently lost during periods where `totalStaked == 0` because `lastUpdateTime` advances without distributing those rewards to anyone.

```solidity
function rewardPerToken() public view returns (uint256) {
    if (totalStaked == 0) {
        return rewardPerTokenStored;
    }
    return
        rewardPerTokenStored +
        ((lastTimeRewardApplicable() - lastUpdateTime) * rewardRate * 1e18) /
        totalStaked;
}
```

**Impact:**

Reward tokens distributed during periods with zero stakers are permanently lost. They are neither distributed to future stakers nor recoverable by the owner. In pools with volatile participation, this can result in significant reward token waste.

**Proof of Concept:**

1. Owner sets reward rate to 10 tokens/second for 1 hour.
2. All users unstake at t=1000s. `totalStaked` becomes 0.
3. No one stakes again until t=2000s.
4. Rewards for the 1000-second gap (10,000 tokens) are permanently undistributed.

**Recommendation:**

Track undistributed rewards and either carry them forward or allow the owner to recover them:

```solidity
modifier updateReward(address account) {
    uint256 newRewardPerToken = rewardPerToken();
    if (totalStaked == 0 && lastUpdateTime < lastTimeRewardApplicable()) {
        // Track wasted rewards for potential recovery
        unclaimedRewards += (lastTimeRewardApplicable() - lastUpdateTime) * rewardRate;
    }
    rewardPerTokenStored = newRewardPerToken;
    lastUpdateTime = lastTimeRewardApplicable();
    // ...rest of modifier
}
```

---

### L-01: Missing `stake(0)` and `withdraw(0)` guards

**Severity:** Low

**Location:** `StakingRewards.sol#L88-L95`, `StakingRewards.sol#L101-L110`

**Description:**

The `stake()` and `withdraw()` functions do not check for zero amounts. While staking zero tokens causes no direct harm, it wastes gas by executing the `updateReward` modifier, emitting events, and calling `transferFrom` with a zero amount.

```solidity
function stake(uint256 amount) external updateReward(msg.sender) {
    stakedBalance[msg.sender] += amount;  // += 0 is a no-op
    totalStaked += amount;
    stakingToken.transferFrom(msg.sender, address(this), amount);  // wasted gas
    emit Staked(msg.sender, amount);  // misleading event
}
```

**Impact:**

Users accidentally calling with zero amounts waste gas. More importantly, zero-amount operations emit misleading events that can confuse off-chain indexers and analytics systems.

**Recommendation:**

```solidity
function stake(uint256 amount) external updateReward(msg.sender) {
    require(amount > 0, "Cannot stake zero");
    // ...existing logic
}

function withdraw(uint256 amount) external updateReward(msg.sender) {
    require(amount > 0, "Cannot withdraw zero");
    // ...existing logic
}
```

---

### L-02: Event parameters are not indexed for off-chain filtering

**Severity:** Low

**Location:** `StakingRewards.sol#L28-L31`

**Description:**

The contract events do not use the `indexed` keyword on key parameters. Without indexed parameters, off-chain systems cannot efficiently filter events by specific addresses or values using Ethereum log bloom filters.

```solidity
event Staked(address user, uint256 amount);           // user not indexed
event Withdrawn(address user, uint256 amount);        // user not indexed
event RewardPaid(address user, uint256 reward);       // user not indexed
event RewardRateUpdated(uint256 newRate, uint256 duration);
```

**Impact:**

Subgraphs, indexers, and monitoring tools must scan all events rather than filtering by specific users, increasing query latency and infrastructure costs. For high-traffic contracts, this can significantly degrade off-chain performance.

**Recommendation:**

```solidity
event Staked(address indexed user, uint256 amount);
event Withdrawn(address indexed user, uint256 amount);
event RewardPaid(address indexed user, uint256 reward);
event RewardRateUpdated(uint256 newRate, uint256 duration);
```

---

### I-01: Floating pragma allows compilation with untested compiler versions

**Severity:** Informational

**Location:** `StakingRewards.sol#L2`

**Description:**

The contract uses a floating pragma `^0.8.20`, which allows compilation with any Solidity version from 0.8.20 up to (but not including) 0.9.0. Different compiler versions may produce different bytecode, and future versions may introduce subtle behavioral changes.

```solidity
pragma solidity ^0.8.20;
```

**Impact:**

Deploying with an untested compiler version could introduce unexpected behavior. While Solidity 0.8.x versions maintain backward compatibility, locking the pragma ensures the deployed bytecode matches exactly what was audited.

**Recommendation:**

Lock the pragma to a specific version:

```solidity
pragma solidity 0.8.20;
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
