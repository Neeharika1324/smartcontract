// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "./VaultV1.sol";

/**
 * @title VaultV2
 * @notice Compatible upgrade of VaultV1 preserving slots 0 to 4 and safely adding slots 5 & 6.
 */
contract VaultV2 is VaultV1 {
    // Storage slot 5 (NEW in V2)
    mapping(address => uint256) public yieldBoost;
    // Storage slot 6 (NEW in V2)
    uint256 public protocolFee;

    event YieldBoostUpdated(address indexed user, uint256 boost);
    event ProtocolFeeUpdated(uint256 newFee);
    event BoostedDeposit(address indexed user, uint256 amount, uint256 effectiveBoost);

    function setYieldBoost(address user, uint256 boost) external whenInitialized {
        yieldBoost[user] = boost;
        emit YieldBoostUpdated(user, boost);
    }

    function setProtocolFee(uint256 fee) external whenInitialized {
        protocolFee = fee;
        emit ProtocolFeeUpdated(fee);
    }

    function depositWithBoost() external payable whenInitialized {
        if (msg.value == 0) revert ZeroDeposit();
        deposits[msg.sender] += msg.value;
        totalDeposits += msg.value;

        uint256 boost = yieldBoost[msg.sender];
        emit BoostedDeposit(msg.sender, msg.value, boost);
    }

    function getVersion() external pure override returns (uint256) {
        return 2;
    }
}
