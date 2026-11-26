// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @title MockPriceFeed
/// @notice Owner-pushed price feed on the origin chain (Base Sepolia).
/// @dev Emits `PriceUpdated` on every push; the reactive contract on Lasna
///      subscribes to this event. In production the same event shape can be
///      emitted by a Chainlink adapter or a DEX TWAP watcher.
contract MockPriceFeed {
    address public immutable owner;
    /// @notice Latest price, 8 decimals (e.g. 2000_00000000 = $2,000).
    uint256 public latestPrice;
    uint256 public latestTimestamp;

    event PriceUpdated(uint256 price, uint256 timestamp);

    constructor(uint256 initialPrice) {
        owner = msg.sender;
        latestPrice = initialPrice;
        latestTimestamp = block.timestamp;
    }

    function pushPrice(uint256 price) external {
        require(msg.sender == owner, "only owner");
        require(price > 0, "price=0");
        latestPrice = price;
        latestTimestamp = block.timestamp;
        emit PriceUpdated(price, block.timestamp);
    }
}
