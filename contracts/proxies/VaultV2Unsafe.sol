// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/**
 * @title VaultV2Unsafe
 * @notice Intentionally incompatible implementation designed to demonstrate storage slot collision.
 * @dev Storage slot 0 is assigned to protocolFee instead of initialized,
 *      and slot 1 is assigned to a mapping instead of oracle address.
 */
contract VaultV2Unsafe {
    // Storage slot 0 (COLLIDES with initialized!)
    uint256 public protocolFee;
    // Storage slot 1 (COLLIDES with oracle address!)
    mapping(address => uint256) public deposits;
    // Storage slot 2 (COLLIDES with version!)
    address public oracle;
    // Storage slot 3 (COLLIDES with deposits mapping!)
    bool public initialized;
    // Storage slot 4 (COLLIDES with totalDeposits!)
    uint256 public version;

    function getVersion() external pure returns (uint256) {
        return 999;
    }

    function getProtocolFee() external view returns (uint256) {
        return protocolFee;
    }
}
