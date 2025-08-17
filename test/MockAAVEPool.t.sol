// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console2} from "lib/forge-std/src/Test.sol";
import "../src/mocks/MockAAVEPool.sol";
import "../src/mocks/MockAToken.sol";
import "../src/mocks/MockERC20.sol";

contract MockAAVEPoolTest is Test {
    MockAAVEPool public pool;
    MockERC20 public underlying;
    MockAToken public aToken;
    
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    function setUp() public {
        underlying = new MockERC20("Test Token", "TEST");
        pool = new MockAAVEPool();
        aToken = new MockAToken("Aave Test", "aTEST", address(pool), address(underlying));
        
        pool.initializeAsset(address(underlying), address(aToken));
        
        // Mint tokens and add reserves
        underlying.mint(alice, 1000 ether);
        underlying.mint(bob, 1000 ether);
        underlying.mint(address(this), 10000 ether);
        underlying.approve(address(pool), 5000 ether);
        pool.addReserves(address(underlying), 5000 ether);
    }

    function testDeposit() public {
        uint256 amount = 100 ether;
        
        vm.startPrank(alice);
        underlying.approve(address(pool), amount);
        pool.deposit(address(underlying), amount);
        vm.stopPrank();
        
        assertEq(aToken.balanceOf(alice), amount);
        assertEq(pool.reserves(address(underlying)), 5000 ether + amount);
        assertEq(underlying.balanceOf(alice), 900 ether);
    }

    function testWithdraw() public {
        uint256 depositAmount = 100 ether;
        uint256 withdrawAmount = 50 ether;
        
        // First deposit
        vm.startPrank(alice);
        underlying.approve(address(pool), depositAmount);
        pool.deposit(address(underlying), depositAmount);
        
        // Then withdraw
        pool.withdraw(address(underlying), withdrawAmount);
        vm.stopPrank();
        
        assertEq(aToken.balanceOf(alice), depositAmount - withdrawAmount);
        assertEq(underlying.balanceOf(alice), 900 ether + withdrawAmount);
        assertEq(pool.reserves(address(underlying)), 5000 ether + depositAmount - withdrawAmount);
    }

    function testBorrow() public {
        uint256 borrowAmount = 100 ether;
        
        vm.prank(alice);
        pool.borrow(address(underlying), borrowAmount);
        
        assertEq(underlying.balanceOf(alice), 1000 ether + borrowAmount);
        assertEq(pool.getBorrowBalance(alice, address(underlying)), borrowAmount);
        assertEq(pool.reserves(address(underlying)), 5000 ether - borrowAmount);
    }

    function testRepay() public {
        uint256 borrowAmount = 100 ether;
        uint256 repayAmount = 50 ether;
        
        // First borrow
        vm.prank(alice);
        pool.borrow(address(underlying), borrowAmount);
        
        // Then repay
        vm.startPrank(alice);
        underlying.approve(address(pool), repayAmount);
        pool.repay(address(underlying), repayAmount);
        vm.stopPrank();
        
        assertEq(pool.getBorrowBalance(alice, address(underlying)), borrowAmount - repayAmount);
        assertEq(pool.reserves(address(underlying)), 5000 ether - borrowAmount + repayAmount);
    }

    function test_RevertWhen_DepositUnsupportedAsset() public {
        MockERC20 unsupported = new MockERC20("Unsupported", "UNSUP");
        unsupported.mint(alice, 100 ether);
        
        vm.startPrank(alice);
        unsupported.approve(address(pool), 100 ether);
        vm.expectRevert("Asset not supported");
        pool.deposit(address(unsupported), 100 ether);
        vm.stopPrank();
    }

    function test_RevertWhen_WithdrawInsufficientLiquidity() public {
        vm.prank(alice);
        vm.expectRevert("Insufficient liquidity");
        pool.withdraw(address(underlying), 10000 ether);
    }

    function test_RevertWhen_BorrowInsufficientLiquidity() public {
        vm.prank(alice);
        vm.expectRevert("Insufficient liquidity");
        pool.borrow(address(underlying), 10000 ether);
    }

    function test_RevertWhen_RepayExceedsDebt() public {
        vm.startPrank(alice);
        underlying.approve(address(pool), 100 ether);
        vm.expectRevert("Repay amount exceeds debt");
        pool.repay(address(underlying), 100 ether);
        vm.stopPrank();
    }
}
