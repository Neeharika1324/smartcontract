// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import "../../contracts/reference/EconomicVault.sol";

contract MockOracle is IChainlinkAggregator {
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

contract EconomicTest is Test {
    EconomicVault public vault;
    MockOracle public oracle;

    address public alice = address(0x1);
    address public bob = address(0x2);

    function setUp() public {
        oracle = new MockOracle(2000e18);
        vault = new EconomicVault(address(oracle));
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
    }

    function test_DepositAndMintSolvent() public {
        vm.startPrank(alice);
        vault.depositCollateral{value: 1 ether}();
        vault.mintDebt(1000e18);
        assertEq(vault.getCollateralRatio(alice), 200);
        vm.stopPrank();
    }

    function test_LiquidationOnPriceCrash() public {
        vm.prank(alice);
        vault.depositCollateral{value: 1 ether}();

        vm.prank(alice);
        vault.mintDebt(1200e18);

        oracle.setPrice(1500e18);

        vm.prank(bob);
        vault.liquidate(alice);

        assertEq(vault.debtUSD(alice), 0);
    }
}
