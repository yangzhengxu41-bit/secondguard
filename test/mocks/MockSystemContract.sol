// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { ISystemContract } from "@reactive/src/interfaces/ISystemContract.sol";

/// @notice Local stand-in for the Reactive system contract (0x8888...8888).
/// @dev Etched at the system address in tests. Records subscriptions and
///      callback requests instead of delivering them; the test then plays
///      the network's role (calling react() and delivering callbacks).
contract MockSystemContract is ISystemContract {
    struct Subscription {
        uint256 chainId;
        address contractAddress;
        uint256 topic0;
        uint256 topic1;
        uint256 topic2;
        uint256 topic3;
        address subscriber;
    }

    Subscription[] public subscriptions;
    CallbackConfiguration_V_1_0[] public callbackRequests;
    mapping(address => uint256) public debts;

    function subscribe(
        uint256 chainId_,
        address contract_,
        uint256 topic0_,
        uint256 topic1_,
        uint256 topic2_,
        uint256 topic3_
    ) external {
        subscriptions.push(
            Subscription(chainId_, contract_, topic0_, topic1_, topic2_, topic3_, msg.sender)
        );
    }

    function unsubscribe(uint256, address, uint256, uint256, uint256, uint256) external {}

    function requestCallback(CallbackVersion, bytes memory) external {
        revert("use V_1_0");
    }

    function requestCallbackV_1_0(CallbackConfiguration_V_1_0 memory config_) external {
        callbackRequests.push(config_);
    }

    function debt(address contract_) external view returns (uint256) {
        return debts[contract_];
    }

    receive() external payable {}

    function subscriptionCount() external view returns (uint256) {
        return subscriptions.length;
    }

    function callbackCount() external view returns (uint256) {
        return callbackRequests.length;
    }

    function lastCallback() external view returns (CallbackConfiguration_V_1_0 memory) {
        return callbackRequests[callbackRequests.length - 1];
    }
}
