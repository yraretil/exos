forge script script/Demo.s.sol:Demo --broadcast --rpc-url http://127.0.0.1:8545 --legacy --unlocked// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console2} from "lib/forge-std/src/Test.sol";
import "../src/PrivacyVault.sol";
import "../src/mocks/MockERC20.sol";
import "../src/mocks/MockWETH.sol";
import "../src/mocks/MockAAVEPool.sol";
import "../src/mocks/MockAToken.sol";
import "../src/mocks/MockSwap.sol";
import "../src/wrappers/StaticAToken.sol";

contract PrivacyVaultTest is Test {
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

    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address public charlie = makeAddr("charlie");

    bytes32 public constant ALICE_KEY = keccak256("alice_key");
    bytes32 public constant BOB_KEY = keccak256("bob_key");
    bytes32 public constant SALT_1 = keccak256("salt_1");
    bytes32 public constant SALT_2 = keccak256("salt_2");

    function setUp() public {
        // Deploy tokens
        weth = new MockWETH();
        btc = new MockERC20("Bitcoin", "BTC");
        avax = new MockERC20("Avalanche", "AVAX");
        
        // Deploy Aave components
        aavePool = new MockAAVEPool();
        aWETH = new MockAToken("Aave WETH", "aWETH", address(aavePool), address(weth));
        aBTC = new MockAToken("Aave BTC", "aBTC", address(aavePool), address(btc));
        aAVAX = new MockAToken("Aave AVAX", "aAVAX", address(aavePool), address(avax));
        
        aavePool.initializeAsset(address(weth), address(aWETH));
        aavePool.initializeAsset(address(btc), address(aBTC));
        aavePool.initializeAsset(address(avax), address(aAVAX));
        
        // Deploy static aTokens
        staticAWETH = new StaticAToken(address(aWETH), "Static aWETH", "saWETH");
        staticABTC = new StaticAToken(address(aBTC), "Static aBTC", "saBTC");
        staticAAVAX = new StaticAToken(address(aAVAX), "Static aAVAX", "saAVAX");
        
        // Deploy swap
        swapContract = new MockSwap();
        swapContract.setRate(address(weth), address(btc), 15e18); // 1 WETH = 15 BTC
        swapContract.setRate(address(btc), address(weth), 67e15); // 1 BTC = 0.067 WETH
        
        // Deploy vault
        vault = new PrivacyVault(payable(address(weth)), address(aavePool), address(swapContract));
        vault.setAToken(address(weth), address(aWETH));
        vault.setAToken(address(btc), address(aBTC));
        vault.setStaticAToken(address(aWETH), address(staticAWETH));
        vault.setStaticAToken(address(aBTC), address(staticABTC));
        
        // Fund accounts and add liquidity
        _setupLiquidity();
    }

    function _setupLiquidity() internal {
        // Mint tokens
        weth.mint(alice, 1000 ether);
        btc.mint(alice, 1000 ether);
        weth.mint(bob, 1000 ether);
        btc.mint(bob, 1000 ether);
        
        // Add reserves to Aave
        weth.mint(address(this), 10000 ether);
        btc.mint(address(this), 10000 ether);
        weth.approve(address(aavePool), 5000 ether);
        btc.approve(address(aavePool), 5000 ether);
        aavePool.addReserves(address(weth), 5000 ether);
        aavePool.addReserves(address(btc), 5000 ether);
        
        // Add liquidity to swap
        weth.approve(address(swapContract), 2000 ether);
        btc.approve(address(swapContract), 2000 ether);
        swapContract.addLiquidity(address(weth), 2000 ether);
        swapContract.addLiquidity(address(btc), 2000 ether);
    }

    function testDepositETH() public {
        bytes32 commitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), 1 ether);
        
        vm.deal(alice, 10 ether);
        vm.prank(alice);
        vault.depositETH{value: 1 ether}(commitment);
        
        assertTrue(vault.commitmentExists(commitment));
        assertEq(weth.balanceOf(address(vault)), 1 ether);
        
        PrivacyVault.CommitmentData memory data = vault.getCommitmentData(commitment);
        assertEq(data.token, address(weth));
        assertEq(data.amount, 1 ether);
    }

    function testDepositERC20() public {
        uint256 amount = 100 ether;
        bytes32 commitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(btc), amount);
        
        vm.startPrank(alice);
        btc.approve(address(vault), amount);
        vault.depositERC20(address(btc), amount, commitment);
        vm.stopPrank();
        
        assertTrue(vault.commitmentExists(commitment));
        assertEq(btc.balanceOf(address(vault)), amount);
        
        PrivacyVault.CommitmentData memory data = vault.getCommitmentData(commitment);
        assertEq(data.token, address(btc));
        assertEq(data.amount, amount);
    }

    function testSwapToCommitment() public {
        uint256 amountIn = 10 ether;
        uint256 expectedOut = 150 ether; // 10 * 15
        
        // First deposit WETH
        bytes32 inputCommitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), amountIn);
        vm.startPrank(alice);
        weth.approve(address(vault), amountIn);
        vault.depositERC20(address(weth), amountIn, inputCommitment);
        vm.stopPrank();
        
        // Then swap
        bytes32 outputCommitment = vault.generateCommitment(ALICE_KEY, SALT_2, address(btc), expectedOut);
        
        vm.prank(alice);
        vault.swapToCommitment(ALICE_KEY, SALT_1, address(weth), amountIn, address(btc), outputCommitment);
        
        // Verify input nullified
        assertTrue(vault.nullifierSpent(vault.generateNullifier(ALICE_KEY, SALT_1)));
        
        // Verify output commitment created
        assertTrue(vault.commitmentExists(outputCommitment));
        PrivacyVault.CommitmentData memory data = vault.getCommitmentData(outputCommitment);
        assertEq(data.token, address(btc));
        assertEq(data.amount, expectedOut);
    }

    function testAaveDepositToStatic() public {
        uint256 amount = 100 ether;
        
        // First deposit BTC
        bytes32 inputCommitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(btc), amount);
        vm.startPrank(alice);
        btc.approve(address(vault), amount);
        vault.depositERC20(address(btc), amount, inputCommitment);
        vm.stopPrank();
        
        // Then deposit to Aave
        bytes32 outputCommitment = vault.generateCommitment(ALICE_KEY, SALT_2, address(staticABTC), amount);
        
        vm.prank(alice);
        vault.aaveDepositToStatic(ALICE_KEY, SALT_1, address(btc), amount, outputCommitment);
        
        // Verify input nullified
        assertTrue(vault.nullifierSpent(vault.generateNullifier(ALICE_KEY, SALT_1)));
        
        // Verify output commitment
        assertTrue(vault.commitmentExists(outputCommitment));
        assertEq(staticABTC.balanceOf(address(vault)), amount); // 1:1 initial ratio
    }

    function testWithdrawTo() public {
        uint256 amount = 50 ether;
        
        // First deposit
        bytes32 commitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), amount);
        vm.startPrank(alice);
        weth.approve(address(vault), amount);
        vault.depositERC20(address(weth), amount, commitment);
        vm.stopPrank();
        
        uint256 bobInitialBalance = weth.balanceOf(bob);
        
        // Withdraw to Bob
        vm.prank(alice);
        vault.withdrawTo(bob, ALICE_KEY, SALT_1, address(weth), amount);
        
        assertEq(weth.balanceOf(bob), bobInitialBalance + amount);
        assertTrue(vault.nullifierSpent(vault.generateNullifier(ALICE_KEY, SALT_1)));
    }

    function test_RevertWhen_DoubleSpend() public {
        uint256 amount = 50 ether;
        
        // First deposit
        bytes32 commitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), amount);
        vm.startPrank(alice);
        weth.approve(address(vault), amount);
        vault.depositERC20(address(weth), amount, commitment);
        vm.stopPrank();
        
        // First withdrawal succeeds
        vm.prank(alice);
        vault.withdrawTo(alice, ALICE_KEY, SALT_1, address(weth), amount);
        
        // Second withdrawal should fail
        vm.prank(alice);
        vm.expectRevert("Nullifier already spent");
        vault.withdrawTo(alice, ALICE_KEY, SALT_1, address(weth), amount);
    }

    function test_RevertWhen_InvalidCommitment() public {
        uint256 amount = 50 ether;
        
        // Try to spend non-existent commitment
        vm.prank(alice);
        vm.expectRevert("Invalid commitment");
        vault.withdrawTo(alice, ALICE_KEY, SALT_1, address(weth), amount);
    }

    function test_RevertWhen_CommitmentDataMismatch() public {
        uint256 amount = 50 ether;
        
        // Deposit with one amount
        bytes32 commitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), amount);
        vm.startPrank(alice);
        weth.approve(address(vault), amount);
        vault.depositERC20(address(weth), amount, commitment);
        vm.stopPrank();
        
        // Try to withdraw different amount (this creates a different commitment hash)
        vm.prank(alice);
        vm.expectRevert("Invalid commitment");
        vault.withdrawTo(alice, ALICE_KEY, SALT_1, address(weth), amount + 1 ether);
    }

    function test_RevertWhen_ZeroDeposit() public {
        bytes32 commitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), 0);
        
        vm.prank(alice);
        vm.expectRevert("Cannot deposit 0");
        vault.depositERC20(address(weth), 0, commitment);
    }

    function test_RevertWhen_DuplicateCommitment() public {
        uint256 amount = 50 ether;
        bytes32 commitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), amount);
        
        vm.startPrank(alice);
        weth.approve(address(vault), amount * 2);
        vault.depositERC20(address(weth), amount, commitment);
        
        // Second deposit with same commitment should fail
        vm.expectRevert("Commitment already exists");
        vault.depositERC20(address(weth), amount, commitment);
        vm.stopPrank();
    }

    function testMultiUserPrivacy() public {
        uint256 aliceAmount = 100 ether;
        uint256 bobAmount = 200 ether;
        
        // Alice and Bob both deposit
        bytes32 aliceCommitment = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), aliceAmount);
        bytes32 bobCommitment = vault.generateCommitment(BOB_KEY, SALT_1, address(weth), bobAmount);
        
        vm.startPrank(alice);
        weth.approve(address(vault), aliceAmount);
        vault.depositERC20(address(weth), aliceAmount, aliceCommitment);
        vm.stopPrank();
        
        vm.startPrank(bob);
        weth.approve(address(vault), bobAmount);
        vault.depositERC20(address(weth), bobAmount, bobCommitment);
        vm.stopPrank();
        
        // Vault has both deposits
        assertEq(weth.balanceOf(address(vault)), aliceAmount + bobAmount);
        
        // Both commitments exist independently
        assertTrue(vault.commitmentExists(aliceCommitment));
        assertTrue(vault.commitmentExists(bobCommitment));
        
        // Alice performs swap (observers can't tell it's Alice)
        bytes32 aliceOutputCommitment = vault.generateCommitment(ALICE_KEY, SALT_2, address(btc), 1500 ether);
        
        vm.prank(alice);
        vault.swapToCommitment(ALICE_KEY, SALT_1, address(weth), aliceAmount, address(btc), aliceOutputCommitment);
        
        // Bob still has his commitment untouched
        assertTrue(vault.commitmentExists(bobCommitment));
        assertFalse(vault.nullifierSpent(vault.generateNullifier(BOB_KEY, SALT_1)));
        
        // Privacy preserved: can't link swap to Alice from on-chain data
        assertTrue(vault.commitmentExists(aliceOutputCommitment));
    }

    function testCommitmentGeneration() public {
        bytes32 commitment1 = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), 100 ether);
        bytes32 commitment2 = vault.generateCommitment(ALICE_KEY, SALT_2, address(weth), 100 ether);
        bytes32 commitment3 = vault.generateCommitment(BOB_KEY, SALT_1, address(weth), 100 ether);
        
        // Different salts produce different commitments
        assertTrue(commitment1 != commitment2);
        
        // Different keys produce different commitments
        assertTrue(commitment1 != commitment3);
        
        // Same parameters produce same commitment
        bytes32 commitment1Duplicate = vault.generateCommitment(ALICE_KEY, SALT_1, address(weth), 100 ether);
        assertEq(commitment1, commitment1Duplicate);
    }

    function testNullifierGeneration() public {
        bytes32 nullifier1 = vault.generateNullifier(ALICE_KEY, SALT_1);
        bytes32 nullifier2 = vault.generateNullifier(ALICE_KEY, SALT_2);
        bytes32 nullifier3 = vault.generateNullifier(BOB_KEY, SALT_1);
        
        // Different salts produce different nullifiers
        assertTrue(nullifier1 != nullifier2);
        
        // Different keys produce different nullifiers
        assertTrue(nullifier1 != nullifier3);
        
        // Same parameters produce same nullifier
        bytes32 nullifier1Duplicate = vault.generateNullifier(ALICE_KEY, SALT_1);
        assertEq(nullifier1, nullifier1Duplicate);
    }
}
