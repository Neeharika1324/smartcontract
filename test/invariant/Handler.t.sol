// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import "../../contracts/reference/EconomicVault.sol";

contract MockOracleHandler is IChainlinkAggregator {
    int256 private price;

    constructor(int256 _price) {
        price = _price;
    }

    function setPrice(int256 _price) external {
        require(_price > 0, "Price must be positive");
        price = _price;
    }

    function latestAnswer() external view override returns (int256) {
        return price;
    }
}

contract Handler is Test {
    EconomicVault public vault;
    MockOracleHandler public oracle;

    address[] public actors;
    address internal currentActor;

    // Ghost accounting tracking
    uint256 public ghost_totalCollateral;
    mapping(address => uint256) public ghost_actorCollateral;
    mapping(address => uint256) public ghost_actorDebt;

    uint256 public ghost_depositCount;
    uint256 public ghost_mintCount;
    uint256 public ghost_liquidationCount;
    uint256 public ghost_priceUpdateCount;

    constructor(EconomicVault _vault, MockOracleHandler _oracle) {
        vault = _vault;
        oracle = _oracle;

        actors.push(address(0x101));
        actors.push(address(0x102));
        actors.push(address(0x103));

        for (uint256 i = 0; i < actors.length; i++) {
            vm.deal(actors[i], 100 ether);
        }
    }

    modifier useActor(uint256 actorIndex) {
        currentActor = actors[actorIndex % actors.length];
        _;
    }

    function depositCollateral(uint256 actorIndex, uint256 amount) public useActor(actorIndex) {
        amount = bound(amount, 0.05 ether, 5 ether);

        vm.prank(currentActor);
        vault.depositCollateral{value: amount}();

        ghost_totalCollateral += amount;
        ghost_actorCollateral[currentActor] += amount;
        ghost_depositCount++;
    }

    function mintDebt(uint256 actorIndex, uint256 usdAmount) public useActor(actorIndex) {
        uint256 collateral = vault.collateralETH(currentActor);
        if (collateral == 0) return;

        int256 price = oracle.latestAnswer();
        if (price <= 0) return;

        uint256 maxDebtAllowed =
            (collateral * uint256(price) * 100) / (vault.MIN_COLLATERAL_RATIO() * vault.PRECISION());
        uint256 currentDebt = vault.debtUSD(currentActor);

        if (maxDebtAllowed <= currentDebt) return;

        uint256 borrowable = maxDebtAllowed - currentDebt;
        if (borrowable < 1e18) return;

        usdAmount = bound(usdAmount, 1e18, borrowable);

        vm.prank(currentActor);
        vault.mintDebt(usdAmount);

        ghost_actorDebt[currentActor] += usdAmount;
        ghost_mintCount++;
    }

    function updatePrice(uint256 priceSeed) public {
        uint256 newPrice = bound(priceSeed, 800e18, 4000e18);
        oracle.setPrice(int256(newPrice));
        ghost_priceUpdateCount++;
    }

    function liquidate(uint256 liquidatorIndex, uint256 borrowerIndex) public {
        address borrower = actors[borrowerIndex % actors.length];
        address liquidator = actors[liquidatorIndex % actors.length];

        if (borrower == liquidator) return;
        if (vault.debtUSD(borrower) == 0) return;

        uint256 ratio = vault.getCollateralRatio(borrower);
        if (ratio >= vault.MIN_COLLATERAL_RATIO()) return;

        uint256 borrowerCollateral = vault.collateralETH(borrower);

        vm.prank(liquidator);
        vault.liquidate(borrower);

        ghost_totalCollateral -= borrowerCollateral;
        ghost_actorCollateral[borrower] = 0;
        ghost_actorDebt[borrower] = 0;
        ghost_liquidationCount++;
    }

    function getActors() external view returns (address[] memory) {
        return actors;
    }
}
