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
 * @title SimpleDemo - Clean Privacy Vault Demonstration
 * @notice Simple demo showing privacy preservation with clear transaction logs
 */
contract SimpleDemo is Script {
    PrivacyVault public vault;
    MockWETH public weth;
    MockERC20 public btc;
    MockERC20 public avax;
    MockAAVEPool public aavePool;
    MockSwap public swapContract;
    
    MockAToken public aWETH;
    MockAToken public aBTC;
    MockAToken public aAVAX;
    
    StaticAToken public staticAWETH;
    StaticAToken public staticABTC;
    StaticAToken public staticAAVAX;

    address public alice;
    address public bob;
    address public charlie;
    address public protocolDeployer;

    function run() external {
        vm.startBroadcast();
        
        // Setup addresses
        protocolDeployer = vm.addr(999);
        alice = vm.addr(1);
        bob = vm.addr(2);
        charlie = vm.addr(3);

        console2.log("=== PRIVACY VAULT DEMO ===");
        console2.log("");
        console2.log("User Addresses:");
        console2.log("Alice:", alice);
        console2.log("Bob:", bob);
        console2.log("Charlie:", charlie);
        console2.log("Protocol Deployer:", protocolDeployer);
        console2.log("");

        // Deploy all contracts
        _deployAllContracts();
        
        // Setup initial liquidity
        _setupLiquidity();
        
        // Fund users with initial balances
        _fundUsers();
        
        console2.log("=== INITIAL STATE ===");
        _displayAllBalances();
        console2.log("");
        
        // Demo 1: Alice deposits to vault
        _demoDeposit();
        
        // Demo 2: Anonymous swap through vault
        _demoAnonymousSwap();
        
        // Demo 3: Anonymous lending through vault
        _demoAnonymousLending();
        
        // Demo 4: Anonymous withdrawal
        _demoAnonymousWithdrawal();
        
        console2.log("=== DEMO COMPLETE ===");
        console2.log("Privacy preserved: Only vault interactions visible on-chain");
        console2.log("Individual user actions cannot be traced");
        
        vm.stopBroadcast();
    }

    function _deployAllContracts() internal {
        console2.log("=== DEPLOYING CONTRACTS ===");
        
        // Deploy tokens
        weth = new MockWETH();
        btc = new MockERC20("Bitcoin", "BTC");
        avax = new MockERC20("Avalanche", "AVAX");
        console2.log("Deployed tokens: WETH, BTC, AVAX");
        
        // Deploy Aave pool and aTokens
        aavePool = new MockAAVEPool();
        aWETH = new MockAToken("Aave WETH", "aWETH", address(aavePool), address(weth));
        aBTC = new MockAToken("Aave BTC", "aBTC", address(aavePool), address(btc));
        aAVAX = new MockAToken("Aave AVAX", "aAVAX", address(aavePool), address(avax));
        console2.log("Deployed Aave contracts");
        
        // Initialize Aave assets
        aavePool.initializeAsset(address(weth), address(aWETH));
        aavePool.initializeAsset(address(btc), address(aBTC));
        aavePool.initializeAsset(address(avax), address(aAVAX));
        
        // Deploy static aTokens
        staticAWETH = new StaticAToken(address(aWETH), "Static aWETH", "saWETH");
        staticABTC = new StaticAToken(address(aBTC), "Static aBTC", "saBTC");
        staticAAVAX = new StaticAToken(address(aAVAX), "Static aAVAX", "saAVAX");
        console2.log("Deployed Static aTokens");
        
        // Deploy swap contract
        swapContract = new MockSwap();
        console2.log("Deployed Swap contract");
        
        // Deploy Privacy Vault (deployed separately from users)
        vault = new PrivacyVault(payable(address(weth)), address(aavePool), address(swapContract));
        console2.log("Privacy Vault deployed independently");
        console2.log("Vault Address:", address(vault));
        
        // Configure vault
        vault.setAToken(address(weth), address(aWETH));
        vault.setAToken(address(btc), address(aBTC));
        vault.setAToken(address(avax), address(aAVAX));
        
        vault.setStaticAToken(address(aWETH), address(staticAWETH));
        vault.setStaticAToken(address(aBTC), address(staticABTC));
        vault.setStaticAToken(address(aAVAX), address(staticAAVAX));
        
        console2.log("Vault configured");
        console2.log("");
    }

    function _setupLiquidity() internal {
        console2.log("=== SETTING UP PROTOCOL LIQUIDITY ===");
        
        address deployer = msg.sender;
        
        // Mint tokens for liquidity
        weth.mint(deployer, 10000 ether);
        btc.mint(deployer, 1000 ether);
        avax.mint(deployer, 5000 ether);
        
        // Approve and add liquidity to Aave
        weth.approve(address(aavePool), type(uint256).max);
        btc.approve(address(aavePool), type(uint256).max);
        avax.approve(address(aavePool), type(uint256).max);
        
        aavePool.deposit(address(weth), 5000 ether);
        aavePool.deposit(address(btc), 500 ether);
        aavePool.deposit(address(avax), 2500 ether);
        console2.log("Added liquidity to Aave");
        
        // Add liquidity to swap
        weth.transfer(address(swapContract), 2000 ether);
        btc.transfer(address(swapContract), 300 ether);
        avax.transfer(address(swapContract), 1000 ether);
        console2.log("Added liquidity to Swap");
        console2.log("");
    }

    function _fundUsers() internal {
        console2.log("=== FUNDING USERS ===");
        
        // Fund Alice
        weth.mint(alice, 100 ether);
        btc.mint(alice, 10 ether);
        console2.log("Alice funded: 100 WETH, 10 BTC");
        
        // Fund Bob
        weth.mint(bob, 50 ether);
        btc.mint(bob, 5 ether);
        console2.log("Bob funded: 50 WETH, 5 BTC");
        
        // Fund Charlie
        weth.mint(charlie, 25 ether);
        btc.mint(charlie, 2 ether);
        console2.log("Charlie funded: 25 WETH, 2 BTC");
        console2.log("");
    }

    function _demoDeposit() internal {
        console2.log("=== DEMO 1: ALICE DEPOSITS TO VAULT ===");
        console2.log("Action: Alice deposits 20 WETH to Privacy Vault");
        console2.log("");
        
        console2.log("BEFORE TRANSACTION:");
        _displayAllBalances();
        console2.log("");
        
        // Alice deposits to vault
        vm.startPrank(alice);
        weth.approve(address(vault), 20 ether);
        vault.depositERC20(address(weth), 20 ether, keccak256("alice_deposit_1"));
        vm.stopPrank();
        
        console2.log("TRANSACTION: Alice -> Vault (20 WETH)");
        console2.log("On-chain visible: Address", alice, "-> Vault");
        console2.log("");
        
        console2.log("AFTER TRANSACTION:");
        _displayAllBalances();
        console2.log("");
        console2.log("PRIVACY NOTE: Alice's deposit is visible, but future actions will be anonymous");
        console2.log("");
    }

    function _demoAnonymousSwap() internal {
        console2.log("=== DEMO 2: ANONYMOUS SWAP THROUGH VAULT ===");
        console2.log("Action: Swap 10 WETH for BTC through Privacy Vault");
        console2.log("");
        
        console2.log("BEFORE TRANSACTION:");
        _displayAllBalances();
        console2.log("");
        
        // Perform anonymous swap
        bytes32 spendingKey = keccak256("alice_spending_key");
        bytes32 noteSalt = keccak256("alice_salt_1");
        bytes32 outputCommitment = keccak256("alice_btc_output");
        
        vault.swapToCommitment(
            spendingKey,
            noteSalt,
            address(weth),
            10 ether,
            address(btc),
            outputCommitment
        );
        
        console2.log("TRANSACTION: Vault -> Swap Protocol");
        console2.log("On-chain visible: Only Vault <-> Swap interaction");
        console2.log("USER IDENTITY: HIDDEN - Cannot trace back to Alice");
        console2.log("");
        
        console2.log("AFTER TRANSACTION:");
        _displayAllBalances();
        console2.log("");
        console2.log("PRIVACY ACHIEVED: Swap happened but Alice's identity is protected");
        console2.log("");
    }

    function _demoAnonymousLending() internal {
        console2.log("=== DEMO 3: ANONYMOUS LENDING THROUGH VAULT ===");
        console2.log("Action: Lend BTC to Aave through Privacy Vault");
        console2.log("");
        
        // First, Bob also deposits to add more privacy
        console2.log("SETUP: Bob deposits 30 WETH for additional privacy");
        vm.startPrank(bob);
        weth.approve(address(vault), 30 ether);
        vault.depositERC20(address(weth), 30 ether, keccak256("bob_deposit_1"));
        vm.stopPrank();
        console2.log("Bob -> Vault (30 WETH)");
        console2.log("");
        
        console2.log("BEFORE LENDING TRANSACTION:");
        _displayAllBalances();
        console2.log("");
        
        // Perform anonymous lending
        bytes32 spendingKey2 = keccak256("user_spending_key_2");
        bytes32 noteSalt2 = keccak256("user_salt_2");
        bytes32 outputCommitment2 = keccak256("static_abtc_output");
        
        vault.aaveDepositToStatic(
            spendingKey2,
            noteSalt2,
            address(btc),
            5 ether,
            outputCommitment2
        );
        
        console2.log("TRANSACTION: Vault -> Aave Protocol");
        console2.log("On-chain visible: Only Vault <-> Aave interaction");
        console2.log("USER IDENTITY: HIDDEN - Could be Alice, Bob, or anyone");
        console2.log("");
        
        console2.log("AFTER TRANSACTION:");
        _displayAllBalances();
        console2.log("");
        console2.log("PRIVACY ACHIEVED: Lending happened but user identity is protected");
        console2.log("");
    }

    function _demoAnonymousWithdrawal() internal {
        console2.log("=== DEMO 4: ANONYMOUS WITHDRAWAL ===");
        console2.log("Action: Withdraw funds to new address");
        console2.log("");
        
        address newAddress = vm.addr(777);
        console2.log("New withdrawal address:", newAddress);
        console2.log("");
        
        console2.log("BEFORE WITHDRAWAL:");
        _displayAllBalances();
        console2.log("");
        
        // Withdraw to new address
        bytes32 spendingKey3 = keccak256("withdrawal_key");
        bytes32 noteSalt3 = keccak256("withdrawal_salt");
        
        vault.withdrawTo(
            newAddress,
            spendingKey3,
            noteSalt3,
            address(weth),
            5 ether
        );
        
        console2.log("TRANSACTION: Vault -> New Address");
        console2.log("On-chain visible: Vault ->", newAddress);
        console2.log("PRIVACY: Cannot link this withdrawal to original depositor");
        console2.log("");
        
        console2.log("AFTER WITHDRAWAL:");
        _displayAllBalances();
        console2.log("New Address WETH:", weth.balanceOf(newAddress));
        console2.log("");
        console2.log("PRIVACY ACHIEVED: Withdrawal breaks the transaction link");
        console2.log("");
    }

    function _displayAllBalances() internal view {
        console2.log("User Balances:");
        console2.log("Alice WETH:", weth.balanceOf(alice), "| BTC:", btc.balanceOf(alice));
        console2.log("Bob   WETH:", weth.balanceOf(bob), "| BTC:", btc.balanceOf(bob));
        console2.log("Charlie WETH:", weth.balanceOf(charlie), "| BTC:", btc.balanceOf(charlie));
        console2.log("");
        console2.log("Vault Balances:");
        console2.log("Vault WETH:", weth.balanceOf(address(vault)), "| BTC:", btc.balanceOf(address(vault)));
        console2.log("");
        console2.log("Protocol Balances:");
        console2.log("Aave WETH:", weth.balanceOf(address(aavePool)), "| BTC:", btc.balanceOf(address(aavePool)));
        console2.log("Swap WETH:", weth.balanceOf(address(swapContract)), "| BTC:", btc.balanceOf(address(swapContract)));
    }
}
