// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/**
 * @title VestingToken
 * @notice ERC-20 token with linear vesting schedule for team/investor allocations.
 * @dev Owner can mint tokens. Beneficiary receives tokens linearly over a vesting duration.
 */
contract VestingToken is ERC20 {
    address public owner;
    address public beneficiary;

    uint256 public vestingStart;
    uint256 public vestingDuration;
    uint256 public totalVested;
    uint256 public claimed;

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    constructor(
        string memory name_,
        string memory symbol_,
        address _beneficiary,
        uint256 _vestingDuration
    ) ERC20(name_, symbol_) {
        owner = msg.sender;
        beneficiary = _beneficiary;
        vestingDuration = _vestingDuration;
    }

    /**
     * @notice Mint new tokens to a specified address.
     * @param to Recipient of minted tokens.
     * @param amount Number of tokens to mint (in wei).
     */
    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }

    /**
     * @notice Start the vesting schedule and lock tokens for the beneficiary.
     * @param amount Total number of tokens to vest.
     */
    function startVesting(uint256 amount) external onlyOwner {
        require(balanceOf(msg.sender) >= amount, "Insufficient balance");
        vestingStart = block.timestamp;
        totalVested = amount;
        _transfer(msg.sender, address(this), amount);
    }

    /**
     * @notice Update the beneficiary address.
     * @param _beneficiary New beneficiary address.
     */
    function setBeneficiary(address _beneficiary) external onlyOwner {
        beneficiary = _beneficiary;
    }

    /**
     * @notice Calculate the amount of tokens that have vested up to now.
     * @return The number of vested tokens.
     */
    function vestedAmount() public view returns (uint256) {
        if (vestingStart == 0) {
            return 0;
        }

        uint256 elapsed = block.timestamp - vestingStart;

        if (elapsed >= vestingDuration) {
            return totalVested;
        }

        return (totalVested * elapsed) / vestingDuration;
    }

    /**
     * @notice Returns the amount of tokens available for the beneficiary to claim.
     * @return Claimable token amount.
     */
    function claimable() public view returns (uint256) {
        return vestedAmount() - claimed;
    }

    /**
     * @notice Claim vested tokens. Only callable by the beneficiary.
     */
    function claim() external {
        require(msg.sender == beneficiary, "Not beneficiary");

        uint256 amount = claimable();
        require(amount > 0, "Nothing to claim");

        // Transfer tokens to beneficiary
        _transfer(address(this), beneficiary, amount);

        // Update claimed amount after transfer
        claimed += amount;
    }

    /**
     * @notice Transfer ownership of the contract.
     * @param newOwner Address of the new owner.
     */
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Zero address");
        owner = newOwner;
    }
}
