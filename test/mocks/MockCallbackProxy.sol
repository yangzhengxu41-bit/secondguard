// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";

/// @notice Local stand-in for the destination-chain callback proxy.
/// @dev The vault only checks `msg.sender == proxy` (via AbstractPayer) and
///      `debt()` when covering debt, so the mock is intentionally tiny.
///      Tests deliver callbacks with `vm.prank(address(proxy))`.
contract MockCallbackProxy is IPayable {
    mapping(address => uint256) public debts;

    function debt(address contract_) external view returns (uint256) {
        return debts[contract_];
    }

    receive() external payable {}
}
