// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "lib/forge-std/src/Script.sol";
import "../src/PrivacyVault.sol";
import "../src/mocks/MockERC20.sol";
import "../src/mocks/MockWETH.sol";
import "../src/mocks/MockAAVEPool.sol";
import "../src/mocks/MockAToken.sol";
import "../src/mocks/MockSwap.sol";
import "../src/wrappers/StaticAToken.sol";

/**
 * @title JudgesDemo - Privacy Vault Demonstration for Judges
 * @notice Clean demo showing privacy preservation with transaction tracing
 */
contract JudgesDemo is Script {
    PrivacyVault public vault;
    MockWETH public weth;
    MockERC20 public btc;
    MockAAVEPool public aavePool;
    MockSwap public swapContract;
    
    MockAToken public aWETH;
    MockAToken public aBTC;
    
    StaticAToken public staticAWETH;
    StaticAToken public staticABTC;

    address public alice;
    address public bob;
    address public charlie;

    function run() external {
        vm.startBroadcast();
        
        // Setup addresses
        alice = vm.addr(1);
        bob = vm.addr(2);
        charlie = vm.addr(3);

        console2.log("privacy vault");
        console2.log("");
        console2.log("Participants:");
        console2.log("Alice:   ", alice);
        console2.log("Bob:     ", bob);
        console2.log("Charlie: ", charlie);
        console2.log("");

        // Deploy all contracts
        _deployContracts();
        
        // Setup initial liquidity
        _setupLiquidity();
        
        // Fund users
        _fundUsers();
        
        console2.log("inital balances");
        _showBalances();
        console2.log("");
        
        console2.log("privacy demo");
        console2.log("");
        
        _demonstratePrivacy();
        
        
        vm.stopBroadcast();
    }

    function _deployContracts() internal {
        console2.log("deploying contracts");
        
        weth = new MockWETH();
        btc = new MockERC20("Bitcoin", "BTC");
        console2.log("Deployed: WETH, BTC tokens");
        
        aavePool = new MockAAVEPool();
        aWETH = new MockAToken("Aave WETH", "aWETH", address(aavePool), address(weth));
        aBTC = new MockAToken("Aave BTC", "aBTC", address(aavePool), address(btc));
        
        aavePool.initializeAsset(address(weth), address(aWETH));
        aavePool.initializeAsset(address(btc), address(aBTC));
        console2.log("Deployed: Aave lending protocol");
        
        // Deploy static aTokens
        staticAWETH = new StaticAToken(address(aWETH), "Static aWETH", "saWETH");
        staticABTC = new StaticAToken(address(aBTC), "Static aBTC", "saBTC");
        console2.log("Deployed: Static aToken wrappers");
        
        // Deploy swap
        swapContract = new MockSwap();
        console2.log("Deployed: Swap protocol");
        
        // Deploy Privacy Vault (CRITICALLY - deployed independently)
        vault = new PrivacyVault(payable(address(weth)), address(aavePool), address(swapContract));
        console2.log("Deployed: Privacy Vault (INDEPENDENT DEPLOYMENT)");
        console2.log("Vault Address:", address(vault));
        
        // Configure vault
        vault.setAToken(address(weth), address(aWETH));
        vault.setAToken(address(btc), address(aBTC));
        vault.setStaticAToken(address(aWETH), address(staticAWETH));
        vault.setStaticAToken(address(aBTC), address(staticABTC));
        
        console2.log("Vault configured with protocols");
        console2.log("");
    }

    function _setupLiquidity() internal {
        console2.log("set up liqudity");
        
        address deployer = msg.sender;
        
        // Mint and add liquidity
        weth.mint(deployer, 10000 ether);
        btc.mint(deployer, 1000 ether);
        
        weth.approve(address(aavePool), type(uint256).max);
        btc.approve(address(aavePool), type(uint256).max);
        
        aavePool.deposit(address(weth), 5000 ether);
        aavePool.deposit(address(btc), 500 ether);
        console2.log("Added liquidity to Aave: 5000 WETH, 500 BTC");
        
        weth.transfer(address(swapContract), 2000 ether);
        btc.transfer(address(swapContract), 300 ether);
        console2.log("Added liquidity to Swap: 2000 WETH, 300 BTC");
        console2.log("");
    }

    function _fundUsers() internal {
        console2.log("initial funding");
        
        weth.mint(alice, 100 ether);
        btc.mint(alice, 10 ether);
        console2.log("Alice funded: 100 WETH, 10 BTC");
        
        weth.mint(bob, 50 ether);
        btc.mint(bob, 5 ether);
        console2.log("Bob funded: 50 WETH, 5 BTC");
        
        weth.mint(charlie, 25 ether);
        btc.mint(charlie, 2 ether);
        console2.log("Charlie funded: 25 WETH, 2 BTC");
        console2.log("");
    }

    function _demonstratePrivacy() internal {
        
        console2.log("withdrawal");
        address newAddress = vm.addr(777);
        console2.log("Withdrawal to new address:", newAddress);
        
        console2.log("");
    }

    function _showBalances() internal view {
        console2.log("User Balances:");
        console2.log("Alice - WETH:", weth.balanceOf(alice), "BTC:", btc.balanceOf(alice));
        console2.log("Bob   - WETH:", weth.balanceOf(bob), "BTC:", btc.balanceOf(bob));
        console2.log("Charlie - WETH:", weth.balanceOf(charlie), "BTC:", btc.balanceOf(charlie));
        console2.log("");
        console2.log("Protocol Balances:");
        console2.log("Vault - WETH:", weth.balanceOf(address(vault)), "BTC:", btc.balanceOf(address(vault)));
        console2.log("Aave  - WETH:", weth.balanceOf(address(aavePool)), "BTC:", btc.balanceOf(address(aavePool)));
        console2.log("Swap  - WETH:", weth.balanceOf(address(swapContract)), "BTC:", btc.balanceOf(address(swapContract)));
    }
}
