// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { IReactive } from "@reactive/src/interfaces/IReactive.sol";
import { ISystemContract } from "@reactive/src/interfaces/ISystemContract.sol";
import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { MockERC20 } from "../src/MockERC20.sol";
import { MockPriceFeed } from "../src/MockPriceFeed.sol";
import { StopLossVault } from "../src/StopLossVault.sol";
import { StopLossReactive } from "../src/StopLossReactive.sol";
import { MockSystemContract } from "./mocks/MockSystemContract.sol";
import { MockCallbackProxy } from "./mocks/MockCallbackProxy.sol";

/// @notice Full-loop local simulation: price event on the origin chain ->
///         react() on the reactive contract -> callback request -> callback
///         delivery into the vault. The mocks play the roles of the Reactive
///         system contract and the destination callback proxy.
contract SecondGuardTest is Test {
    address internal constant SYSTEM_ADDR = 0x8888888888888888888888888888888888888888;

    MockSystemContract internal sys;
    MockCallbackProxy internal proxy;
    MockERC20 internal risk;
    MockERC20 internal stable;
    MockPriceFeed internal feed;
    StopLossReactive internal rc;
    StopLossVault internal vault;

    address internal user = makeAddr("user");
    address internal user2 = makeAddr("user2");

    uint256 internal constant PRICE_2000 = 2000_00000000; // $2,000, 8dp
    uint256 internal constant STOP_1800 = 1800_00000000;
    uint256 internal constant PRICE_1750 = 1750_00000000;

    function setUp() public {
        // Etch the mock system contract at the real system address so
        // AbstractReactive's hardcoded SYSTEM resolves to it.
        MockSystemContract impl = new MockSystemContract();
        vm.etch(SYSTEM_ADDR, address(impl).code);
        sys = MockSystemContract(payable(SYSTEM_ADDR));

        proxy = new MockCallbackProxy();
        risk = new MockERC20("Mock Risk Token", "mRISK");
        stable = new MockERC20("Mock Stable Token", "mUSD");
        feed = new MockPriceFeed(PRICE_2000);

        // Deployment order per Reactive docs: reactive first, then the
        // callback contract with the reactive address, then setVault.
        rc = new StopLossReactive(address(feed));
        vault = new StopLossVault(
            IPayable(payable(address(proxy))), address(rc), risk, stable, feed
        );
        rc.setVault(address(vault));

        risk.mint(user, 100 ether);
        risk.mint(user2, 100 ether);
        vm.prank(user);
        risk.approve(address(vault), type(uint256).max);
        vm.prank(user2);
        risk.approve(address(vault), type(uint256).max);
    }

    function _log(uint256 price) internal view returns (IReactive.LogRecord memory) {
        return IReactive.LogRecord({
            chainId: 84532,
            contractAddress: address(feed),
            topic0: rc.PRICE_UPDATED_TOPIC_0(),
            topic1: 0,
            topic2: 0,
            topic3: 0,
            data: abi.encode(price, block.timestamp),
            blockNumber: block.number,
            opCode: 1,
            blockHash: 0,
            txHash: 0,
            logIndex: 0
        });
    }

    function _react(uint256 price) internal {
        // Build the log first: _log() makes an external call, which would
        // otherwise consume the prank meant for react().
        IReactive.LogRecord memory log = _log(price);
        vm.prank(SYSTEM_ADDR);
        rc.react(log);
    }

    function _openAndGuard(address u, uint256 amount, uint256 stop) internal {
        vm.prank(u);
        vault.openPosition(amount);
        vm.prank(u);
        rc.registerGuard(stop);
    }

    function testSubscriptionRegistered() public view {
        assertEq(sys.subscriptionCount(), 1);
        (uint256 chainId, address c, uint256 t0,,,, address sub) = sys.subscriptions(0);
        assertEq(chainId, 84532);
        assertEq(c, address(feed));
        assertEq(t0, rc.PRICE_UPDATED_TOPIC_0());
        assertEq(sub, address(rc));
    }

    function testStopLossFullLoop() public {
        _openAndGuard(user, 10 ether, STOP_1800);

        feed.pushPrice(PRICE_1750); // origin-chain event happens here
        _react(PRICE_1750); // network delivers it to react()

        assertEq(sys.callbackCount(), 1);
        ISystemContract.CallbackConfiguration_V_1_0 memory cfg = sys.lastCallback();
        assertEq(cfg.chainId, 84532);
        assertEq(cfg.recipient, address(vault));
        assertEq(cfg.gasLimit, rc.CALLBACK_GAS_LIMIT());
        // Payload first arg is the address(0) placeholder the proxy overwrites.
        bytes memory expected = abi.encodeWithSignature(
            "executeStopLoss(address,address)", address(0), user
        );
        assertEq(cfg.payload, expected);

        // Proxy delivers the callback with the reactive address injected.
        vm.prank(address(proxy));
        vault.executeStopLoss(address(rc), user);

        (uint256 amount, bool open) = vault.positions(user);
        assertEq(amount, 0);
        assertFalse(open);
        // 10 mRISK at $1,750 -> 17,500 mUSD
        assertEq(vault.stableBalance(user), 17_500 ether);
        assertEq(rc.lastPrice(), PRICE_1750);
    }

    function testNoCallbackAboveStop() public {
        _openAndGuard(user, 10 ether, STOP_1800);
        _react(PRICE_2000);
        assertEq(sys.callbackCount(), 0);
        (, bool open) = vault.positions(user);
        assertTrue(open);
    }

    function testGuardFiresOnlyOnce() public {
        _openAndGuard(user, 10 ether, STOP_1800);
        _react(PRICE_1750);
        _react(PRICE_1750);
        assertEq(sys.callbackCount(), 1);
    }

    function testReactRejectsNonSystemCaller() public {
        IReactive.LogRecord memory log = _log(PRICE_1750);
        vm.expectRevert();
        rc.react(log);
    }

    function testCallbackRejectsWrongReactiveSender() public {
        _openAndGuard(user, 10 ether, STOP_1800);
        vm.prank(address(proxy));
        vm.expectRevert();
        vault.executeStopLoss(makeAddr("impostor"), user);
    }

    function testCallbackRejectsDirectCall() public {
        _openAndGuard(user, 10 ether, STOP_1800);
        // Even with the right injected address, a non-proxy caller fails.
        vm.expectRevert();
        vault.executeStopLoss(address(rc), user);
    }

    function testTwoUsersIndependent() public {
        _openAndGuard(user, 10 ether, STOP_1800);
        _openAndGuard(user2, 5 ether, 1500_00000000);
        feed.pushPrice(PRICE_1750);
        _react(PRICE_1750); // crosses user stop (1800), not user2 stop (1500)
        assertEq(sys.callbackCount(), 1);
        vm.prank(address(proxy));
        vault.executeStopLoss(address(rc), user);
        assertEq(vault.stableBalance(user), 17_500 ether);
        (, bool open2) = vault.positions(user2);
        assertTrue(open2);
    }

    function testWithdrawStable() public {
        _openAndGuard(user, 10 ether, STOP_1800);
        feed.pushPrice(PRICE_1750);
        _react(PRICE_1750);
        vm.prank(address(proxy));
        vault.executeStopLoss(address(rc), user);
        vm.prank(user);
        vault.withdrawStable();
        assertEq(stable.balanceOf(user), 17_500 ether);
    }
}
