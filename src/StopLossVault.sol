// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { AbstractCallback } from "@reactive/src/base/AbstractCallback.sol";
import { MockERC20 } from "./MockERC20.sol";
import { MockPriceFeed } from "./MockPriceFeed.sol";

/// @title StopLossVault
/// @notice Destination-chain vault (Base Sepolia). Users deposit the risk
///         asset and open a position; when the reactive contract on Lasna
///         sees the price cross the user's stop, it calls back into
///         `executeStopLoss`, which converts the position into the stable
///         asset at the feed price.
/// @dev Callback authentication uses both guards from the Reactive docs:
///      `onlyServiceProvider` (caller is the callback proxy) and
///      `onlyCallbackSender` (injected first argument is our reactive
///      contract). The vault must be funded with Base Sepolia ETH: callback
///      execution is billed to the recipient in the destination chain's
///      native currency.
contract StopLossVault is AbstractCallback {
    MockERC20 public immutable riskToken;
    MockERC20 public immutable stableToken;
    MockPriceFeed public immutable feed;

    struct Position {
        uint256 amount; // risk-token amount held for the user
        bool open;
    }

    mapping(address => Position) public positions;
    /// @notice Stable-token proceeds credited after a stop-loss exit.
    mapping(address => uint256) public stableBalance;

    event PositionOpened(address indexed user, uint256 amount);
    event StopLossExecuted(address indexed user, uint256 amountIn, uint256 amountOut, uint256 price);
    event Withdrawn(address indexed user, uint256 amount);

    /// @param callbackProxy_ Reactive callback proxy on Base Sepolia.
    /// @param callbackSender_ The StopLossReactive contract on Lasna.
    constructor(
        IPayable callbackProxy_,
        address callbackSender_,
        MockERC20 riskToken_,
        MockERC20 stableToken_,
        MockPriceFeed feed_
    ) payable AbstractCallback(callbackProxy_, callbackSender_) {
        riskToken = riskToken_;
        stableToken = stableToken_;
        feed = feed_;
    }

    /// @notice Deposit risk tokens and open (or top up) a position.
    function openPosition(uint256 amount) external {
        require(amount > 0, "amount=0");
        require(riskToken.transferFrom(msg.sender, address(this), amount), "transfer");
        Position storage p = positions[msg.sender];
        p.amount += amount;
        p.open = true;
        emit PositionOpened(msg.sender, amount);
    }

    /// @notice Reactive callback: close the user's position at the feed price.
    /// @dev First parameter is overwritten by the proxy with the reactive
    ///      contract's address; it is authenticated by `onlyCallbackSender`.
    function executeStopLoss(address reactive_, address user)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        Position storage p = positions[user];
        require(p.open && p.amount > 0, "no position");
        uint256 amountIn = p.amount;
        uint256 price = feed.latestPrice();
        // risk amount (18dp) * price (8dp) / 1e8 -> stable amount (18dp, $1 unit)
        uint256 amountOut = (amountIn * price) / 1e8;
        p.amount = 0;
        p.open = false;
        stableBalance[user] += amountOut;
        emit StopLossExecuted(user, amountIn, amountOut, price);
    }

    /// @notice Withdraw stable proceeds after a stop-loss exit.
    function withdrawStable() external {
        uint256 amount = stableBalance[msg.sender];
        require(amount > 0, "nothing");
        stableBalance[msg.sender] = 0;
        stableToken.mint(msg.sender, amount);
        emit Withdrawn(msg.sender, amount);
    }

    /// @notice Settles outstanding callback debt from this contract's balance.
    function coverDebt() external {
        _coverDebt();
    }
}
