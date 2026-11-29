// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import "../../contracts/reference/EconomicVault.sol";
import "./Handler.t.sol";

contract EconomicInvariantTest is Test {
    EconomicVault public vault;
    MockOracleHandler public oracle;
    Handler public handler;

    function setUp() public {
        oracle = new MockOracleHandler(2000e18);
        vault = new EconomicVault(address(oracle));
        handler = new Handler(vault, oracle);

        // Instruct Foundry to only call functions on the handler during invariant runs
        targetContract(address(handler));
    }

    /// @notice Invariant 1: Vault ETH balance must strictly match sum of active collateral
    function invariant_VaultBalanceMatchesTotalCollateral() public view {
        assertEq(
            address(vault).balance,
            handler.ghost_totalCollateral(),
            "Vault ETH balance drifted from tracked total collateral"
        );
    }

    /// @notice Invariant 2: Individual actor collateral in contract matches handler ghost state
    function invariant_ActorCollateralIntegrity() public view {
        address[] memory actors = handler.getActors();
        for (uint256 i = 0; i < actors.length; i++) {
            address user = actors[i];
            assertEq(
                vault.collateralETH(user),
                handler.ghost_actorCollateral(user),
                "Individual collateral accounting mismatch"
            );
        }
    }

    /// @notice Invariant 3: Individual actor debt in contract matches handler ghost state
    function invariant_ActorDebtIntegrity() public view {
        address[] memory actors = handler.getActors();
        for (uint256 i = 0; i < actors.length; i++) {
            address user = actors[i];
            assertEq(vault.debtUSD(user), handler.ghost_actorDebt(user), "Individual debt accounting mismatch");
        }
    }

    /// @notice Invariant 4: Liquidated positions with zero debt must have zero collateral remaining
    function invariant_LiquidatedPositionConsistency() public view {
        address[] memory actors = handler.getActors();
        for (uint256 i = 0; i < actors.length; i++) {
            address user = actors[i];
            if (handler.ghost_actorDebt(user) == 0 && handler.ghost_actorCollateral(user) == 0) {
                assertEq(vault.debtUSD(user), 0, "Liquidated user has lingering debt");
                assertEq(vault.collateralETH(user), 0, "Liquidated user has lingering collateral");
            }
        }
    }

    /// @notice Invariant 5: Vault balance always sufficient to cover individual actor claim
    function invariant_SolvencyCapacity() public view {
        address[] memory actors = handler.getActors();
        for (uint256 i = 0; i < actors.length; i++) {
            address user = actors[i];
            assertTrue(
                address(vault).balance >= vault.collateralETH(user),
                "Vault balance insufficient to cover individual position"
            );
        }
    }
}
