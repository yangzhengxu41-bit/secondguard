// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Script, console } from "forge-std/Script.sol";
import { IPayable } from "@reactive/src/interfaces/IPayable.sol";
import { MockERC20 } from "../src/MockERC20.sol";
import { MockPriceFeed } from "../src/MockPriceFeed.sol";
import { StopLossVault } from "../src/StopLossVault.sol";
import { StopLossReactive } from "../src/StopLossReactive.sol";

/// @notice Step 1 (Base Sepolia): deploy tokens + price feed.
///   forge script script/Deploy.s.sol:DeployOrigin --rpc-url base_sepolia --broadcast
contract DeployOrigin is Script {
    function run() external {
        vm.startBroadcast();
        MockERC20 risk = new MockERC20("Mock Risk Token", "mRISK");
        MockERC20 stable = new MockERC20("Mock Stable Token", "mUSD");
        MockPriceFeed feed = new MockPriceFeed(2000_00000000);
        vm.stopBroadcast();
        console.log("RISK_TOKEN", address(risk));
        console.log("STABLE_TOKEN", address(stable));
        console.log("PRICE_FEED", address(feed));
    }
}

/// @notice Step 2 (Lasna): deploy the reactive contract.
///   PRICE_FEED=0x... forge script script/Deploy.s.sol:DeployReactive --rpc-url lasna --broadcast
contract DeployReactive is Script {
    function run() external {
        address feed = vm.envAddress("PRICE_FEED");
        vm.startBroadcast();
        StopLossReactive rc = new StopLossReactive{ value: 0.05 ether }(feed);
        vm.stopBroadcast();
        console.log("REACTIVE", address(rc));
    }
}

/// @notice Step 3 (Base Sepolia): deploy the vault, wired to the reactive contract.
///   REACTIVE=0x... RISK_TOKEN=0x... STABLE_TOKEN=0x... PRICE_FEED=0x... \
///   forge script script/Deploy.s.sol:DeployVault --rpc-url base_sepolia --broadcast
contract DeployVault is Script {
    // Official Reactive Omni callback proxy on Base Sepolia (dev.reactive.network).
    address internal constant BASE_SEPOLIA_CALLBACK_PROXY =
        0x476F44b11F5C942c58f4c8E3d0300E5710743585;

    function run() external {
        address rc = vm.envAddress("REACTIVE");
        MockERC20 risk = MockERC20(vm.envAddress("RISK_TOKEN"));
        MockERC20 stable = MockERC20(vm.envAddress("STABLE_TOKEN"));
        MockPriceFeed feed = MockPriceFeed(vm.envAddress("PRICE_FEED"));
        vm.startBroadcast();
        StopLossVault vault = new StopLossVault{ value: 0.0008 ether }(
            IPayable(payable(BASE_SEPOLIA_CALLBACK_PROXY)), rc, risk, stable, feed
        );
        vm.stopBroadcast();
        console.log("VAULT", address(vault));
    }
}

/// @notice Step 4 (Lasna): point the reactive contract at the vault.
///   REACTIVE=0x... VAULT=0x... forge script script/Deploy.s.sol:WireVault --rpc-url lasna --broadcast
contract WireVault is Script {
    function run() external {
        StopLossReactive rc = StopLossReactive(payable(vm.envAddress("REACTIVE")));
        address vault = vm.envAddress("VAULT");
        vm.startBroadcast();
        rc.setVault(vault);
        vm.stopBroadcast();
        console.log("wired vault", vault);
    }
}
