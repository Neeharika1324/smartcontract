// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface IChainlinkAggregator {
    function latestAnswer() external view returns (int256);
}

contract EconomicVault {
    IChainlinkAggregator public immutable priceOracle;
    uint256 public constant MIN_COLLATERAL_RATIO = 150; // 150% threshold
    uint256 public constant PRECISION = 1e18;

    mapping(address => uint256) public collateralETH;
    mapping(address => uint256) public debtUSD;

    event CollateralDeposited(address indexed user, uint256 amount);
    event DebtMinted(address indexed user, uint256 amount);
    event DebtRepaid(address indexed user, uint256 amount);
    event LiquidationExecuted(
        address indexed liquidator,
        address indexed borrower,
        uint256 debtCovered
    );

    error InsolventPosition(uint256 currentRatio, uint256 requiredRatio);
    error PositionIsSolvent();

    constructor(address _oracle) {
        require(_oracle != address(0), "Invalid oracle");
        priceOracle = IChainlinkAggregator(_oracle);
    }

    function depositCollateral() external payable {
        require(msg.value > 0, "Deposit > 0");
        collateralETH[msg.sender] += msg.value;
        emit CollateralDeposited(msg.sender, msg.value);
    }

    function mintDebt(uint256 usdAmount) external {
        require(usdAmount > 0, "Mint > 0");
        debtUSD[msg.sender] += usdAmount;

        uint256 ratio = getCollateralRatio(msg.sender);
        if (ratio < MIN_COLLATERAL_RATIO) {
            revert InsolventPosition(ratio, MIN_COLLATERAL_RATIO);
        }

        emit DebtMinted(msg.sender, usdAmount);
    }

    function liquidate(address borrower) external {
        uint256 ratio = getCollateralRatio(borrower);
        if (ratio >= MIN_COLLATERAL_RATIO) revert PositionIsSolvent();

        uint256 userDebt = debtUSD[borrower];
        uint256 userCollateral = collateralETH[borrower];

        debtUSD[borrower] = 0;
        collateralETH[borrower] = 0;

        (bool ok, ) = msg.sender.call{value: userCollateral}("");
        require(ok, "Transfer failed");

        emit LiquidationExecuted(msg.sender, borrower, userDebt);
    }

    function getCollateralRatio(address user)
        public
        view
        returns (uint256)
    {
        uint256 userDebt = debtUSD[user];
        if (userDebt == 0) return type(uint256).max;

        int256 ethPrice = priceOracle.latestAnswer();
        require(ethPrice > 0, "Invalid oracle price");

        uint256 collateralValueUSD =
            (collateralETH[user] * uint256(ethPrice)) / PRECISION;

        return (collateralValueUSD * 100) / userDebt;
    }
}
