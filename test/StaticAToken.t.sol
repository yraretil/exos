// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console2} from "lib/forge-std/src/Test.sol";
import "../src/wrappers/StaticAToken.sol";
import "../src/mocks/MockERC20.sol";

contract StaticATokenTest is Test {
    StaticAToken public staticToken;
    MockERC20 public asset;
    
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    function setUp() public {
        asset = new MockERC20("Mock aToken", "aToken");
        staticToken = new StaticAToken(address(asset), "Static aToken", "saToken");
        
        // Mint assets to users
        asset.mint(alice, 1000 ether);
        asset.mint(bob, 1000 ether);
    }

    function testInitialState() public {
        assertEq(staticToken.asset(), address(asset));
        assertEq(staticToken.name(), "Static aToken");
        assertEq(staticToken.symbol(), "saToken");
        assertEq(staticToken.totalSupply(), 0);
        assertEq(staticToken.totalAssets(), 0);
    }

    function testDeposit() public {
        uint256 assets = 100 ether;
        
        vm.startPrank(alice);
        asset.approve(address(staticToken), assets);
        uint256 shares = staticToken.deposit(assets, alice);
        vm.stopPrank();
        
        assertEq(shares, assets); // 1:1 ratio initially
        assertEq(staticToken.balanceOf(alice), shares);
        assertEq(staticToken.totalSupply(), shares);
        assertEq(staticToken.totalAssets(), assets);
        assertEq(asset.balanceOf(address(staticToken)), assets);
    }

    function testMint() public {
        uint256 shares = 100 ether;
        
        vm.startPrank(alice);
        asset.approve(address(staticToken), shares); // 1:1 initially
        uint256 assets = staticToken.mint(shares, alice);
        vm.stopPrank();
        
        assertEq(assets, shares); // 1:1 ratio initially
        assertEq(staticToken.balanceOf(alice), shares);
        assertEq(staticToken.totalSupply(), shares);
        assertEq(staticToken.totalAssets(), assets);
    }

    function testWithdraw() public {
        uint256 assets = 100 ether;
        
        // First deposit
        vm.startPrank(alice);
        asset.approve(address(staticToken), assets);
        staticToken.deposit(assets, alice);
        
        // Then withdraw
        uint256 shares = staticToken.withdraw(assets, alice, alice);
        vm.stopPrank();
        
        assertEq(shares, assets); // 1:1 ratio
        assertEq(staticToken.balanceOf(alice), 0);
        assertEq(staticToken.totalSupply(), 0);
        assertEq(asset.balanceOf(alice), 1000 ether); // Back to original
    }

    function testRedeem() public {
        uint256 assets = 100 ether;
        
        // First deposit
        vm.startPrank(alice);
        asset.approve(address(staticToken), assets);
        uint256 shares = staticToken.deposit(assets, alice);
        
        // Then redeem
        uint256 redeemed = staticToken.redeem(shares, alice, alice);
        vm.stopPrank();
        
        assertEq(redeemed, assets);
        assertEq(staticToken.balanceOf(alice), 0);
        assertEq(staticToken.totalSupply(), 0);
        assertEq(asset.balanceOf(alice), 1000 ether);
    }

    function testAccrue() public {
        uint256 assets = 100 ether;
        
        // Deposit
        vm.startPrank(alice);
        asset.approve(address(staticToken), assets);
        uint256 shares = staticToken.deposit(assets, alice);
        vm.stopPrank();
        
        // Simulate 10% yield
        staticToken.accrue(1000); // 10% in basis points
        
        // Check that convertToAssets reflects growth
        uint256 assetsAfterYield = staticToken.convertToAssets(shares);
        assertEq(assetsAfterYield, 110 ether); // 100 + 10% = 110
        
        // But physical assets haven't changed
        assertEq(staticToken.totalAssets(), 100 ether);
        
        // Simulate adding the actual yield (in real scenario, this would be automatic)
        asset.mint(address(staticToken), 10 ether);
        assertEq(staticToken.totalAssets(), 110 ether);
        
        // Now convertToAssets should work correctly
        assertEq(staticToken.convertToAssets(shares), 110 ether);
    }

    function testConversionFunctions() public {
        uint256 assets = 100 ether;
        
        // Initially 1:1
        assertEq(staticToken.convertToShares(assets), assets);
        assertEq(staticToken.convertToAssets(assets), assets);
        
        // After deposit
        vm.startPrank(alice);
        asset.approve(address(staticToken), assets);
        staticToken.deposit(assets, alice);
        vm.stopPrank();
        
        // Still 1:1 with equal supply and assets
        assertEq(staticToken.convertToShares(50 ether), 50 ether);
        assertEq(staticToken.convertToAssets(50 ether), 50 ether);
        
        // After yield accrual (price per share increases)
        staticToken.accrue(1000); // 10%
        asset.mint(address(staticToken), 10 ether); // Add the actual yield
        
        // Now 110 assets for 100 shares = 1.1 assets per share
        assertEq(staticToken.convertToAssets(100 ether), 110 ether);
        assertEq(staticToken.convertToShares(110 ether), 100 ether);
    }

    function testMultipleUsers() public {
        uint256 aliceAssets = 100 ether;
        uint256 bobAssets = 200 ether;
        
        // Alice deposits
        vm.startPrank(alice);
        asset.approve(address(staticToken), aliceAssets);
        uint256 aliceShares = staticToken.deposit(aliceAssets, alice);
        vm.stopPrank();
        
        // Bob deposits
        vm.startPrank(bob);
        asset.approve(address(staticToken), bobAssets);
        uint256 bobShares = staticToken.deposit(bobAssets, bob);
        vm.stopPrank();
        
        assertEq(aliceShares, aliceAssets);
        assertEq(bobShares, bobAssets);
        assertEq(staticToken.totalSupply(), aliceAssets + bobAssets);
        assertEq(staticToken.totalAssets(), aliceAssets + bobAssets);
        
        // After yield
        staticToken.accrue(500); // 5%
        asset.mint(address(staticToken), 15 ether); // 5% of 300
        
        // Both users benefit proportionally
        uint256 aliceValue = staticToken.convertToAssets(aliceShares);
        uint256 bobValue = staticToken.convertToAssets(bobShares);
        
        assertEq(aliceValue, 105 ether); // 100 + 5%
        assertEq(bobValue, 210 ether);   // 200 + 5%
    }

    function test_RevertWhen_ZeroDeposit() public {
        vm.prank(alice);
        vm.expectRevert("Cannot deposit 0");
        staticToken.deposit(0, alice);
    }

    function testPreviewFunctions() public {
        uint256 assets = 100 ether;
        
        // Preview before any deposits
        assertEq(staticToken.previewDeposit(assets), assets);
        assertEq(staticToken.previewRedeem(assets), assets);
        assertEq(staticToken.previewWithdraw(assets), assets);
        
        // After deposit and yield
        vm.startPrank(alice);
        asset.approve(address(staticToken), assets);
        staticToken.deposit(assets, alice);
        vm.stopPrank();
        
        staticToken.accrue(1000); // 10%
        asset.mint(address(staticToken), 10 ether);
        
        // Preview functions should reflect new ratios
        assertEq(staticToken.previewDeposit(110 ether), 100 ether); // 110 assets = 100 shares
        assertEq(staticToken.previewRedeem(100 ether), 110 ether);  // 100 shares = 110 assets
    }

    function testMaxFunctions() public {
        vm.startPrank(alice);
        asset.approve(address(staticToken), 100 ether);
        staticToken.deposit(100 ether, alice);
        vm.stopPrank();
        
        assertEq(staticToken.maxDeposit(alice), type(uint256).max);
        assertEq(staticToken.maxMint(alice), type(uint256).max);
        assertEq(staticToken.maxWithdraw(alice), 100 ether);
        assertEq(staticToken.maxRedeem(alice), 100 ether);
    }
}
