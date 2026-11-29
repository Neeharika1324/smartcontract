// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import "../../contracts/proxies/Proxy.sol";
import "../../contracts/proxies/VaultV1.sol";
import "../../contracts/proxies/VaultV2.sol";
import "../../contracts/proxies/VaultV2Unsafe.sol";

contract ProxyUpgradeTest is Test {
    MinimalEducationalProxy public proxy;
    VaultV1 public v1Implementation;
    VaultV2 public v2Implementation;
    VaultV2Unsafe public v2UnsafeImplementation;

    address public admin = address(0xAA);
    address public alice = address(0x11);
    address public bob = address(0x22);
    address public mockOracle = address(0x99);

    event Upgraded(address indexed implementation);

    function setUp() public {
        vm.deal(admin, 10 ether);
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);

        // Deploy implementations
        v1Implementation = new VaultV1();
        v2Implementation = new VaultV2();
        v2UnsafeImplementation = new VaultV2Unsafe();

        // Encode initialization data for VaultV1
        bytes memory initData = abi.encodeWithSelector(VaultV1.initialize.selector, mockOracle);

        // Deploy proxy pointing to V1, managed by admin
        proxy = new MinimalEducationalProxy(address(v1Implementation), admin, initData);
    }

    function test_ProxyDelegatesToV1() public {
        VaultV1 proxiedV1 = VaultV1(address(proxy));

        // Alice deposits 2 ETH through proxy
        vm.prank(alice);
        proxiedV1.deposit{value: 2 ether}();

        assertEq(proxiedV1.deposits(alice), 2 ether);
        assertEq(proxiedV1.totalDeposits(), 2 ether);
        assertEq(proxiedV1.getVersion(), 1);
        assertEq(proxiedV1.oracle(), mockOracle);
        assertEq(address(proxy).balance, 2 ether);
    }

    function test_UnauthorizedUpgradeReverts() public {
        // Alice (non-admin) attempts to upgrade implementation
        vm.prank(alice);
        vm.expectRevert(MinimalEducationalProxy.OnlyAdmin.selector);
        proxy.upgradeTo(address(v2Implementation));

        // Verify implementation did not change
        assertEq(proxy.getImplementation(), address(v1Implementation));
    }

    function test_AuthorizedUpgradeSucceeds() public {
        // Admin calls upgradeTo
        vm.prank(admin);
        vm.expectEmit(true, false, false, false);
        emit Upgraded(address(v2Implementation));
        proxy.upgradeTo(address(v2Implementation));

        assertEq(proxy.getImplementation(), address(v2Implementation));
    }

    function test_StatePreservedAcrossUpgrade() public {
        VaultV1 proxiedV1 = VaultV1(address(proxy));

        // Alice deposits 3 ETH in V1
        vm.prank(alice);
        proxiedV1.deposit{value: 3 ether}();
        assertEq(proxiedV1.deposits(alice), 3 ether);

        // Admin performs authorized upgrade to V2
        vm.prank(admin);
        proxy.upgradeTo(address(v2Implementation));

        // Cast proxy to VaultV2
        VaultV2 proxiedV2 = VaultV2(address(proxy));

        // Verify state is completely preserved
        assertEq(proxiedV2.deposits(alice), 3 ether);
        assertEq(proxiedV2.totalDeposits(), 3 ether);
        assertEq(proxiedV2.oracle(), mockOracle);
        assertEq(address(proxy).balance, 3 ether);
        assertEq(proxiedV2.getVersion(), 2);
    }

    function test_V2LogicAccessibleThroughProxy() public {
        // Upgrade to V2
        vm.prank(admin);
        proxy.upgradeTo(address(v2Implementation));

        VaultV2 proxiedV2 = VaultV2(address(proxy));

        // Test new V2 functionality: setYieldBoost and depositWithBoost
        proxiedV2.setYieldBoost(alice, 15);
        assertEq(proxiedV2.yieldBoost(alice), 15);

        proxiedV2.setProtocolFee(250);
        assertEq(proxiedV2.protocolFee(), 250);

        vm.prank(alice);
        proxiedV2.depositWithBoost{value: 1 ether}();
        assertEq(proxiedV2.deposits(alice), 1 ether);
        assertEq(proxiedV2.totalDeposits(), 1 ether);
    }

    function test_RevertOnZeroAddressUpgrade() public {
        vm.prank(admin);
        vm.expectRevert(MinimalEducationalProxy.InvalidImplementation.selector);
        proxy.upgradeTo(address(0));
    }

    function test_RevertOnEmptyCodeUpgrade() public {
        address emptyEOA = address(0x1234567890123456789012345678901234567890);
        vm.prank(admin);
        vm.expectRevert(MinimalEducationalProxy.InvalidImplementation.selector);
        proxy.upgradeTo(emptyEOA);
    }

    function test_DemonstrateStorageCorruptionOnUnsafeUpgrade() public {
        VaultV1 proxiedV1 = VaultV1(address(proxy));

        // Alice deposits 5 ETH in V1
        vm.prank(alice);
        proxiedV1.deposit{value: 5 ether}();

        // Admin upgrades to the UNSAFE implementation
        vm.prank(admin);
        proxy.upgradeTo(address(v2UnsafeImplementation));

        VaultV2Unsafe proxiedUnsafe = VaultV2Unsafe(address(proxy));

        // In VaultV1, slot 0 packs `bool initialized` (1 byte, 0x01) and `address oracle` (20 bytes, 0x99).
        // In VaultV2Unsafe, slot 0 is declared as a 32-byte `uint256 protocolFee`.
        // Reading protocolFee returns 39169 (0x9901 = oracle shifted + initialized flag),
        // definitively proving storage layout corruption across the proxy!
        uint256 corruptedFee = proxiedUnsafe.getProtocolFee();
        assertEq(corruptedFee, 39169); // 0x9901
        assertTrue(corruptedFee != 0);
    }
}
