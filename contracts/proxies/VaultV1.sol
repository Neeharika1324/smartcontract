// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/**
 * @title VaultV1
 * @notice Initial implementation contract for the upgradeable vault.
 * @dev Storage slots 0 to 4 are established here.
 */
contract VaultV1 {
    // Storage slot 0
    bool public initialized;
    // Storage slot 1
    address public oracle;
    // Storage slot 2
    uint256 public version;
    // Storage slot 3
    mapping(address => uint256) public deposits;
    // Storage slot 4
    uint256 public totalDeposits;

    event Initialized(address oracle, uint256 version);
    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    error AlreadyInitialized();
    error NotInitialized();
    error ZeroDeposit();
    error InsufficientBalance();
    error TransferFailed();

    modifier whenInitialized() {
        if (!initialized) revert NotInitialized();
        _;
    }

    function initialize(address _oracle) external {
        if (initialized) revert AlreadyInitialized();
        require(_oracle != address(0), "Invalid oracle address");
        initialized = true;
        oracle = _oracle;
        version = 1;
        emit Initialized(_oracle, 1);
    }

    function deposit() external payable whenInitialized {
        if (msg.value == 0) revert ZeroDeposit();
        deposits[msg.sender] += msg.value;
        totalDeposits += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function withdraw(uint256 amount) external whenInitialized {
        if (deposits[msg.sender] < amount) revert InsufficientBalance();
        deposits[msg.sender] -= amount;
        totalDeposits -= amount;

        (bool ok, ) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();

        emit Withdrawn(msg.sender, amount);
    }

    function getVersion() external pure virtual returns (uint256) {
        return 1;
    }
}
