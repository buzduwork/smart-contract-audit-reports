// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title StakingRewards
 * @notice Synthetix-style staking contract. Users deposit staking tokens and earn
 *         reward tokens proportional to their share of the pool over time.
 * @dev Reward distribution follows the "reward per token stored" accumulator pattern.
 */
contract StakingRewards {
    IERC20 public stakingToken;
    IERC20 public rewardToken;
    address public owner;

    uint256 public rewardRate;          // reward tokens per second
    uint256 public lastUpdateTime;
    uint256 public rewardPerTokenStored;
    uint256 public periodFinish;

    uint256 public totalStaked;

    mapping(address => uint256) public stakedBalance;
    mapping(address => uint256) public userRewardPerTokenPaid;
    mapping(address => uint256) public rewards;

    event Staked(address user, uint256 amount);
    event Withdrawn(address user, uint256 amount);
    event RewardPaid(address user, uint256 reward);
    event RewardRateUpdated(uint256 newRate, uint256 duration);

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    modifier updateReward(address account) {
        rewardPerTokenStored = rewardPerToken();
        lastUpdateTime = lastTimeRewardApplicable();
        if (account != address(0)) {
            rewards[account] = earned(account);
            userRewardPerTokenPaid[account] = rewardPerTokenStored;
        }
        _;
    }

    constructor(address _stakingToken, address _rewardToken) {
        stakingToken = IERC20(_stakingToken);
        rewardToken = IERC20(_rewardToken);
        owner = msg.sender;
    }

    function lastTimeRewardApplicable() public view returns (uint256) {
        return block.timestamp < periodFinish ? block.timestamp : periodFinish;
    }

    /**
     * @notice Calculates the accumulated reward per staked token.
     * @return Current reward per token value.
     */
    function rewardPerToken() public view returns (uint256) {
        if (totalStaked == 0) {
            return rewardPerTokenStored;
        }
        return
            rewardPerTokenStored +
            ((lastTimeRewardApplicable() - lastUpdateTime) * rewardRate * 1e18) /
            totalStaked;
    }

    /**
     * @notice Returns the total rewards earned by an account.
     * @param account User address.
     * @return Total earned reward tokens.
     */
    function earned(address account) public view returns (uint256) {
        return
            (stakedBalance[account] * (rewardPerToken() - userRewardPerTokenPaid[account])) /
            1e18 +
            rewards[account];
    }

    /**
     * @notice Stake tokens into the pool.
     * @param amount Number of tokens to stake.
     */
    function stake(uint256 amount) external updateReward(msg.sender) {
        stakedBalance[msg.sender] += amount;
        totalStaked += amount;

        stakingToken.transferFrom(msg.sender, address(this), amount);

        emit Staked(msg.sender, amount);
    }

    /**
     * @notice Withdraw staked tokens from the pool.
     * @param amount Number of tokens to withdraw.
     */
    function withdraw(uint256 amount) external updateReward(msg.sender) {
        require(stakedBalance[msg.sender] >= amount, "Insufficient staked balance");

        stakedBalance[msg.sender] -= amount;
        totalStaked -= amount;

        stakingToken.transfer(msg.sender, amount);

        emit Withdrawn(msg.sender, amount);
    }

    /**
     * @notice Claim accumulated rewards.
     */
    function getReward() external updateReward(msg.sender) {
        uint256 reward = rewards[msg.sender];
        if (reward > 0) {
            rewards[msg.sender] = 0;
            rewardToken.transfer(msg.sender, reward);
            emit RewardPaid(msg.sender, reward);
        }
    }

    /**
     * @notice Convenience function: withdraw all staked tokens and claim rewards.
     */
    function exit() external {
        withdraw(stakedBalance[msg.sender]);
        getReward();
    }

    /**
     * @notice Set the reward distribution parameters. Only callable by owner.
     * @param _rewardRate Reward tokens distributed per second.
     * @param _duration Duration of the reward period in seconds.
     */
    function setRewardRate(uint256 _rewardRate, uint256 _duration) external onlyOwner updateReward(address(0)) {
        rewardRate = _rewardRate;
        periodFinish = block.timestamp + _duration;
        lastUpdateTime = block.timestamp;

        emit RewardRateUpdated(_rewardRate, _duration);
    }

    /**
     * @notice Recover accidentally sent ERC-20 tokens (not staking or reward tokens).
     * @param token Address of the token to recover.
     * @param amount Amount to recover.
     */
    function recoverERC20(address token, uint256 amount) external onlyOwner {
        require(token != address(stakingToken), "Cannot recover staking token");
        IERC20(token).transfer(owner, amount);
    }
}
