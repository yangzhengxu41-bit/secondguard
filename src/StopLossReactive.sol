// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { ISystemContract } from "@reactive/src/interfaces/ISystemContract.sol";
import { IReactive } from "@reactive/src/interfaces/IReactive.sol";
import { AbstractReactive } from "@reactive/src/base/AbstractReactive.sol";

/// @title StopLossReactive
/// @notice Reactive contract on Lasna. Subscribes to `PriceUpdated` events
///         from the price feed on Base Sepolia; when the price falls to or
///         below a registered user's stop price, it requests a callback to
///         the vault on Base Sepolia to close that user's position.
/// @dev Built on Reactive Omni (reactive-lib-omni): subscriptions and
///      callbacks go through the system contract at 0x8888...8888, and
///      `react()` is guarded by `onlySystem`. The contract pays for its own
///      reactive transactions, so it must be funded with lREACT.
contract StopLossReactive is AbstractReactive {
    uint256 public constant BASE_SEPOLIA_CHAIN_ID = 84532;
    uint256 public constant PRICE_UPDATED_TOPIC_0 =
        uint256(keccak256("PriceUpdated(uint256,uint256)"));
    uint64 public constant CALLBACK_GAS_LIMIT = 1_000_000;
    /// @notice Bounds the react() loop so one price event stays cheap.
    uint256 public constant MAX_GUARDS = 64;

    address public immutable owner;
    address public immutable priceFeed;
    /// @notice Vault on Base Sepolia; set after deployment (see docs).
    address public vault;

    struct Guard {
        address user;
        uint256 stopPrice; // 8 decimals, same scale as the feed
        bool active;
    }

    Guard[] public guards;
    mapping(address => uint256) public guardIndex; // user -> index + 1

    /// @notice Last price seen and the Lasna block that reacted to it.
    uint256 public lastPrice;
    uint256 public lastReactBlock;
    uint256 public reactions;

    event GuardRegistered(address indexed user, uint256 stopPrice);
    event GuardTriggered(address indexed user, uint256 price, uint256 stopPrice);
    event VaultSet(address vault);

    constructor(address priceFeed_) payable {
        owner = msg.sender;
        priceFeed = priceFeed_;
        SYSTEM.subscribe(
            BASE_SEPOLIA_CHAIN_ID,
            priceFeed_,
            PRICE_UPDATED_TOPIC_0,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    /// @notice Point the reactive contract at the deployed vault.
    function setVault(address vault_) external {
        require(msg.sender == owner, "only owner");
        vault = vault_;
        emit VaultSet(vault_);
    }

    /// @notice Register (or update) your own stop-loss guard.
    function registerGuard(uint256 stopPrice) external {
        require(stopPrice > 0, "stop=0");
        uint256 idx = guardIndex[msg.sender];
        if (idx == 0) {
            require(guards.length < MAX_GUARDS, "guards full");
            guards.push(Guard({ user: msg.sender, stopPrice: stopPrice, active: true }));
            guardIndex[msg.sender] = guards.length;
        } else {
            guards[idx - 1].stopPrice = stopPrice;
            guards[idx - 1].active = true;
        }
        emit GuardRegistered(msg.sender, stopPrice);
    }

    /// @notice Deactivate your guard.
    function cancelGuard() external {
        uint256 idx = guardIndex[msg.sender];
        require(idx != 0, "no guard");
        guards[idx - 1].active = false;
    }

    /// @inheritdoc IReactive
    function react(LogRecord calldata log_) external onlySystem {
        if (log_.topic0 != PRICE_UPDATED_TOPIC_0 || log_.opCode != 1) {
            return; // not our event shape; fall through without reverting
        }
        (uint256 price,) = abi.decode(log_.data, (uint256, uint256));
        lastPrice = price;
        lastReactBlock = block.number;
        reactions += 1;

        if (vault == address(0)) {
            return; // vault not wired yet; observe only
        }
        for (uint256 i = 0; i < guards.length; i++) {
            Guard storage g = guards[i];
            if (g.active && price <= g.stopPrice) {
                g.active = false; // one-shot: never double-fire a guard
                emit GuardTriggered(g.user, price, g.stopPrice);
                bytes memory payload = abi.encodeWithSignature(
                    "executeStopLoss(address,address)",
                    address(0), // placeholder: proxy injects this contract's address
                    g.user
                );
                SYSTEM.requestCallbackV_1_0(
                    ISystemContract.CallbackConfiguration_V_1_0({
                        chainId: BASE_SEPOLIA_CHAIN_ID,
                        recipient: vault,
                        gasLimit: CALLBACK_GAS_LIMIT,
                        payload: payload
                    })
                );
            }
        }
    }

    /// @notice Settles outstanding reactive-transaction debt from balance.
    function coverDebt() external {
        _coverDebt();
    }

    function guardCount() external view returns (uint256) {
        return guards.length;
    }
}
