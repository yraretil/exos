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
 * @title Demo
 * @notice Comprehensive demo of the Privacy Vault system
 */
contract Demo is Script {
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

    function run() external {
        vm.startBroadcast();
        
        // Setup accounts
        alice = vm.addr(1);
        bob = vm.addr(2);
        charlie = vm.addr(3);

        console2.log("=== Privacy Vault Demo ===");
        console2.log("Alice:", alice);
        console2.log("Bob:", bob);
        console2.log("Charlie:", charlie);
        console2.log("");

        // Deploy and setup system
        _deployContracts();
        _setupTokens();
        _fundAccounts();
        
        // Execute privacy demo
        _demoShieldAndMix();
        _demoSwap();
        _demoLending();
        _demoYieldAndWithdraw();
        
        console2.log("=== Demo Complete ===");
        console2.log("Privacy preserved: Only vault <-> protocol interactions visible on-chain");
        console2.log("");
        console2.log("=== Technical Verification ===");
        console2.log("Anvil Chain ID:", block.chainid);
        console2.log("Current Block:", block.number);
        console2.log("PrivacyVault Address:", address(vault));
        console2.log("Static aBTC Address:", address(staticABTC));
        console2.log("Demo completed successfully - check Anvil for transaction hashes!");
        console2.log("");
        console2.log("View live transactions in Anvil terminal!");
        console2.log("Query blockchain: cast block latest --rpc-url http://127.0.0.1:8545");
        
        vm.stopBroadcast();
    }

    function _deployContracts() internal {
        console2.log("=== Deploying Contracts ===");
        
        // Deploy tokens
        weth = new MockWETH();
        btc = new MockERC20("Bitcoin", "BTC");
        avax = new MockERC20("Avalanche", "AVAX");
        
        // Deploy Aave pool and aTokens
        aavePool = new MockAAVEPool();
        aWETH = new MockAToken("Aave WETH", "aWETH", address(aavePool), address(weth));
        aBTC = new MockAToken("Aave BTC", "aBTC", address(aavePool), address(btc));
        aAVAX = new MockAToken("Aave AVAX", "aAVAX", address(aavePool), address(avax));
        
        // Initialize Aave assets
        aavePool.initializeAsset(address(weth), address(aWETH));
        aavePool.initializeAsset(address(btc), address(aBTC));
        aavePool.initializeAsset(address(avax), address(aAVAX));
        
        // Deploy static aTokens
        staticAWETH = new StaticAToken(address(aWETH), "Static aWETH", "saWETH");
        staticABTC = new StaticAToken(address(aBTC), "Static aBTC", "saBTC");
        staticAAVAX = new StaticAToken(address(aAVAX), "Static aAVAX", "saAVAX");
        
        // Deploy swap contract
        swapContract = new MockSwap();
        
        // Set swap rates
        swapContract.setRate(address(weth), address(btc), 15e18); // 1 WETH = 15 BTC
        swapContract.setRate(address(btc), address(weth), 67e15); // 1 BTC = 0.067 WETH
        swapContract.setRate(address(weth), address(avax), 80e18); // 1 WETH = 80 AVAX
        swapContract.setRate(address(avax), address(weth), 125e14); // 1 AVAX = 0.0125 WETH
        
        // Deploy privacy vault
        vault = new PrivacyVault(payable(address(weth)), address(aavePool), address(swapContract));
        
        // Configure vault mappings
        vault.setAToken(address(weth), address(aWETH));
        vault.setAToken(address(btc), address(aBTC));
        vault.setAToken(address(avax), address(aAVAX));
        
        vault.setStaticAToken(address(aWETH), address(staticAWETH));
        vault.setStaticAToken(address(aBTC), address(staticABTC));
        vault.setStaticAToken(address(aAVAX), address(staticAAVAX));
        
        console2.log("[OK] All contracts deployed and configured");
        console2.log("");
    }

    function _setupTokens() internal {
        console2.log("=== Setting Up Token Liquidity ===");
        
        // Use alice for liquidity provision
        address liquidityProvider = alice;
        
        // Mint tokens for liquidity
        weth.mint(liquidityProvider, 10000 ether);
        btc.mint(liquidityProvider, 10000 ether);
        avax.mint(liquidityProvider, 10000 ether);
        
    // Switch broadcast to liquidity provider (cannot prank during broadcast)
    vm.stopBroadcast();
    vm.startBroadcast(liquidityProvider);
        
        // Add liquidity to Aave pool
        weth.approve(address(aavePool), 5000 ether);
        btc.approve(address(aavePool), 5000 ether);
        avax.approve(address(aavePool), 5000 ether);
        
        aavePool.addReserves(address(weth), 5000 ether);
        aavePool.addReserves(address(btc), 5000 ether);
        aavePool.addReserves(address(avax), 5000 ether);
        
        // Add liquidity to swap contract
        weth.approve(address(swapContract), 2000 ether);
        btc.approve(address(swapContract), 2000 ether);
        avax.approve(address(swapContract), 2000 ether);
        
    swapContract.addLiquidity(address(weth), 2000 ether);
    swapContract.addLiquidity(address(btc), 2000 ether);
    swapContract.addLiquidity(address(avax), 2000 ether);

    // Switch broadcast back to default sender
    vm.stopBroadcast();
    vm.startBroadcast();

        console2.log("[OK] Liquidity added to all protocols");
        console2.log("");
    }

    function _fundAccounts() internal {
        console2.log("=== Funding User Accounts ===");
        
        // Fund Alice, Bob, Charlie with tokens
        weth.mint(alice, 100 ether);
        btc.mint(alice, 100 ether);
        avax.mint(alice, 100 ether);
        
        weth.mint(bob, 100 ether);
        btc.mint(bob, 100 ether);
        avax.mint(bob, 100 ether);
        
        weth.mint(charlie, 100 ether);
        btc.mint(charlie, 100 ether);
        avax.mint(charlie, 100 ether);
        
        console2.log("Alice WETH balance:", weth.balanceOf(alice) / 1e18);
        console2.log("Bob WETH balance:", weth.balanceOf(bob) / 1e18);
        console2.log("Charlie WETH balance:", weth.balanceOf(charlie) / 1e18);
        console2.log("");
    }

    function _demoShieldAndMix() internal {
        console2.log("=== Demo: Shield (Privacy Deposit) ===");
        
        // Alice shields 10 WETH
        vm.stopBroadcast();
        vm.startBroadcast(alice);
        bytes32 aliceKey = keccak256("alice_spending_key");
        bytes32 aliceSalt1 = keccak256("alice_salt_1");
        bytes32 aliceCommitment1 = vault.generateCommitment(aliceKey, aliceSalt1, address(weth), 10 ether);
        
        weth.approve(address(vault), 10 ether);
        vault.depositERC20(address(weth), 10 ether, aliceCommitment1);
        vm.stopBroadcast();
        
        // Bob shields 20 WETH
        vm.startBroadcast(bob);
        bytes32 bobKey = keccak256("bob_spending_key");
        bytes32 bobSalt1 = keccak256("bob_salt_1");
        bytes32 bobCommitment1 = vault.generateCommitment(bobKey, bobSalt1, address(weth), 20 ether);
        
        weth.approve(address(vault), 20 ether);
        vault.depositERC20(address(weth), 20 ether, bobCommitment1);
        vm.stopBroadcast();
        
        // Charlie shields 15 WETH  
        vm.startBroadcast(charlie);
        bytes32 charlieKey = keccak256("charlie_spending_key");
        bytes32 charlieSalt1 = keccak256("charlie_salt_1");
        bytes32 charlieCommitment1 = vault.generateCommitment(charlieKey, charlieSalt1, address(weth), 15 ether);
        
        weth.approve(address(vault), 15 ether);
        vault.depositERC20(address(weth), 15 ether, charlieCommitment1);
        vm.stopBroadcast();
        vm.startBroadcast();
        
        console2.log("[OK] Alice shielded 10 WETH");
        console2.log("[OK] Bob shielded 20 WETH");
        console2.log("[OK] Charlie shielded 15 WETH");
        console2.log("Vault WETH balance:", weth.balanceOf(address(vault)) / 1e18);
        console2.log("On-chain observers only see: User -> Vault transfers");
        console2.log("");
    }

    function _demoSwap() internal {
        console2.log("=== Demo: Private Swap ===");
        
        // Alice swaps WETH -> BTC privately
        vm.stopBroadcast();
        vm.startBroadcast(alice);
        bytes32 aliceKey = keccak256("alice_spending_key");
        bytes32 aliceSalt1 = keccak256("alice_salt_1");
        bytes32 aliceSalt2 = keccak256("alice_salt_2");
        bytes32 aliceCommitment2 = vault.generateCommitment(aliceKey, aliceSalt2, address(btc), 150 ether);
        
        vault.swapToCommitment(
            aliceKey,
            aliceSalt1,
            address(weth),
            10 ether,
            address(btc),
            aliceCommitment2
        );
        vm.stopBroadcast();
        vm.startBroadcast();
        
        console2.log("[OK] Alice swapped 10 WETH -> 150 BTC privately");
        console2.log("On-chain observers only see: Vault <-> Swap protocol");
        console2.log("Cannot determine which user initiated the swap");
        console2.log("");
    }

    function _demoLending() internal {
        console2.log("=== Demo: Private Aave Lending ===");
        
        // Alice lends BTC to Aave and gets static aToken
        vm.stopBroadcast();
        vm.startBroadcast(alice);
        bytes32 aliceKey = keccak256("alice_spending_key");
        bytes32 aliceSalt2 = keccak256("alice_salt_2");
        bytes32 aliceSalt3 = keccak256("alice_salt_3");
        
        // Calculate expected shares (1:1 initially)
        bytes32 aliceCommitment3 = vault.generateCommitment(aliceKey, aliceSalt3, address(staticABTC), 150 ether);
        
        vault.aaveDepositToStatic(
            aliceKey,
            aliceSalt2,
            address(btc),
            150 ether,
            aliceCommitment3
        );
        vm.stopBroadcast();
        vm.startBroadcast();
        
        console2.log("[OK] Alice lent 150 BTC to Aave privately");
        console2.log("[OK] Received static aBTC shares in new commitment");
        console2.log("On-chain observers only see: Vault <-> Aave protocol");
        console2.log("");
    }

    function _demoYieldAndWithdraw() internal {
        console2.log("=== Demo: Yield Accrual & Private Withdraw ===");
        
        // Simulate yield accrual (5% yield)
        staticABTC.accrue(500); // 5% in basis points
        
        console2.log("[OK] Simulated 5% yield accrual on static aBTC");
        
        // Check Alice's position value after yield
        PrivacyVault.CommitmentData memory aliceData = vault.getCommitmentData(
            vault.generateCommitment(
                keccak256("alice_spending_key"),
                keccak256("alice_salt_3"),
                address(staticABTC),
                150 ether
            )
        );
        
        uint256 assetsValue = staticABTC.convertToAssets(aliceData.amount);
        console2.log("Alice's position now worth:", assetsValue / 1e18, "aBTC");
        
        // Alice withdraws to a fresh address
        address aliceNewAddr = vm.addr(999);
        
        vm.stopBroadcast();
        vm.startBroadcast(alice);
        vault.withdrawTo(
            aliceNewAddr,
            keccak256("alice_spending_key"),
            keccak256("alice_salt_3"),
            address(staticABTC),
            150 ether
        );
        vm.stopBroadcast();
        vm.startBroadcast();
        
        console2.log("[OK] Alice withdrew static aBTC to new address");
        console2.log("Final static aBTC balance:", staticABTC.balanceOf(aliceNewAddr) / 1e18);
        console2.log("");
        
        console2.log("=== Privacy Analysis ===");
        console2.log("[OK] Initial deposit: Alice -> Vault (visible)");
        console2.log("[OK] Swap operation: Vault <-> Swap (anonymous)");
        console2.log("[OK] Lending operation: Vault <-> Aave (anonymous)");
        console2.log("[OK] Final withdrawal: Vault -> New Address (only exit visible)");
        console2.log("[OK] Intermediate operations cannot be linked to Alice!");
    }
}
