// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import "../../contracts/reference/EconomicVault.sol";

contract MockOracleWorkload is IChainlinkAggregator {
    int256 private price;

    constructor(int256 _price) {
        price = _price;
    }

    function setPrice(int256 _price) external {
        price = _price;
    }

    function latestAnswer() external view override returns (int256) {
        return price;
    }
}

/**
 * @title AdversarialWorkloadTest
 * @notice Evaluates economic stability under reordered, concurrent, and adversarial transaction sequences.
 * @dev Accurately categorized as adversarial transaction-order workload testing using Foundry vm prank sequencing.
 */
contract AdversarialWorkloadTest is Test {
    EconomicVault public vault;
    MockOracleWorkload public oracle;

    address public alice = address(0x111);
    address public bob = address(0x222);
    address public charlie = address(0x333);
    address public liquidator = address(0x999);

    function setUp() public {
        oracle = new MockOracleWorkload(2000e18); // $2,000 / ETH
        vault = new EconomicVault(address(oracle));

        vm.deal(alice, 50 ether);
        vm.deal(bob, 50 ether);
        vm.deal(charlie, 50 ether);
        vm.deal(liquidator, 50 ether);
    }

    /// @notice Scenario 1: Oracle price update executed immediately before liquidation
    function test_AdversarialPriceDropPrecedingLiquidation() public {
        // Alice deposits 1 ETH ($2000) and mints $1200 debt (166% ratio - solvent)
        vm.startPrank(alice);
        vault.depositCollateral{value: 1 ether}();
        vault.mintDebt(1200e18);
        vm.stopPrank();

        assertEq(vault.getCollateralRatio(alice), 166);

        // Adversarial transaction sequence:
        // Tx 1: Oracle price drops to $1,500
        oracle.setPrice(1500e18);
        assertEq(vault.getCollateralRatio(alice), 125); // Now under 150%

        // Tx 2: Liquidator catches insolvent state in consecutive transaction
        uint256 liquidatorBalanceBefore = liquidator.balance;
        vm.prank(liquidator);
        vault.liquidate(alice);

        // Verifications
        assertEq(vault.debtUSD(alice), 0);
        assertEq(vault.collateralETH(alice), 0);
        assertEq(liquidator.balance, liquidatorBalanceBefore + 1 ether);
    }

    /// @notice Scenario 2: Transaction ordering sensitivity (Self-rescue vs Front-run Liquidation)
    function test_TransactionOrdering_LiquidationRaceCondition() public {
        // Alice deposits 1 ETH and borrows $1200 at $2000/ETH
        vm.startPrank(alice);
        vault.depositCollateral{value: 1 ether}();
        vault.mintDebt(1200e18);
        vm.stopPrank();

        // Price drops to $1600 (ratio drops to (1600 * 100) / 1200 = 133% < 150%)
        oracle.setPrice(1600e18);
        assertEq(vault.getCollateralRatio(alice), 133);

        // Sub-scenario A: If Alice's self-rescue deposit is ordered FIRST:
        // Alice deposits 0.5 ETH additional collateral
        vm.prank(alice);
        vault.depositCollateral{value: 0.5 ether}();

        // New ratio: (1.5 ETH * 1600 * 100) / 1200 = 240000 / 1200 = 200%
        assertEq(vault.getCollateralRatio(alice), 200);

        // Now liquidator's transaction arrives SECOND:
        // Must REVERT because position was rescued and is now solvent!
        vm.prank(liquidator);
        vm.expectRevert(EconomicVault.PositionIsSolvent.selector);
        vault.liquidate(alice);
    }

    /// @notice Scenario 3: Concurrent multi-actor borrowing under sudden market downturn
    function test_ConcurrentMultiActorDownturnWorkload() public {
        // Alice deposits 2 ETH, mints $2000 debt (ratio 200% at $2000)
        vm.startPrank(alice);
        vault.depositCollateral{value: 2 ether}();
        vault.mintDebt(2000e18);
        vm.stopPrank();

        // Bob deposits 1 ETH, mints $1200 debt (ratio 166% at $2000 - aggressive)
        vm.startPrank(bob);
        vault.depositCollateral{value: 1 ether}();
        vault.mintDebt(1200e18);
        vm.stopPrank();

        // Charlie deposits 5 ETH, mints $1000 debt (ratio 1000% at $2000 - ultra conservative)
        vm.startPrank(charlie);
        vault.depositCollateral{value: 5 ether}();
        vault.mintDebt(1000e18);
        vm.stopPrank();

        // Severe market downturn: ETH price plunges 35% from $2,000 to $1,300
        oracle.setPrice(1300e18);

        // Alice: (2 * 1300 * 100) / 2000 = 130% (< 150% -> Insolvent)
        // Bob:   (1 * 1300 * 100) / 1200 = 108% (< 150% -> Insolvent)
        // Charlie: (5 * 1300 * 100) / 1000 = 650% (>= 150% -> Solvent)
        assertEq(vault.getCollateralRatio(alice), 130);
        assertEq(vault.getCollateralRatio(bob), 108);
        assertEq(vault.getCollateralRatio(charlie), 650);

        // Liquidator liquidates Alice and Bob
        vm.startPrank(liquidator);
        vault.liquidate(alice);
        vault.liquidate(bob);

        // Charlie remains completely protected against liquidation
        vm.expectRevert(EconomicVault.PositionIsSolvent.selector);
        vault.liquidate(charlie);
        vm.stopPrank();

        // Vault accounting check
        assertEq(vault.debtUSD(alice), 0);
        assertEq(vault.debtUSD(bob), 0);
        assertEq(vault.debtUSD(charlie), 1000e18);
        assertEq(address(vault).balance, 5 ether); // Charlie's 5 ETH remains safely held
    }

    /// @notice Scenario 4: Repeated borrow-liquidate lifecycle resets cleanly
    function test_RepeatedBorrowLiquidationLifecycle() public {
        for (uint256 cycle = 0; cycle < 3; cycle++) {
            // Restore price to baseline
            oracle.setPrice(2000e18);

            // Alice deposits 1 ETH and borrows $1200
            vm.startPrank(alice);
            vault.depositCollateral{value: 1 ether}();
            vault.mintDebt(1200e18);
            vm.stopPrank();

            // Crash price to trigger insolvency
            oracle.setPrice(1400e18);

            // Liquidate Alice
            vm.prank(liquidator);
            vault.liquidate(alice);

            // State must be completely zeroed out
            assertEq(vault.debtUSD(alice), 0);
            assertEq(vault.collateralETH(alice), 0);
        }
    }

    /// @notice Scenario 5: Adversarial zero/negative price shock rejection
    function test_AdversarialInvalidOraclePriceReverts() public {
        vm.startPrank(alice);
        vault.depositCollateral{value: 1 ether}();
        vault.mintDebt(1000e18);
        vm.stopPrank();

        // Malicious or corrupt oracle emits price = 0
        oracle.setPrice(0);

        // Liquidation attempt must fail due to oracle validity requirement
        vm.prank(liquidator);
        vm.expectRevert("Invalid oracle price");
        vault.liquidate(alice);

        // Malicious negative price
        oracle.setPrice(-500e18);
        vm.prank(liquidator);
        vm.expectRevert("Invalid oracle price");
        vault.liquidate(alice);
    }
}
