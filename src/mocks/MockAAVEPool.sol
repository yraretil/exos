// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./MockERC20.sol";
import "./MockAToken.sol";

/**
 * @title MockAAVEPool
 * @notice Mock Aave lending pool for deposit/withdraw/borrow/repay
 */
contract MockAAVEPool {
    mapping(address => address) public aTokens; // underlying -> aToken
    mapping(address => uint256) public reserves; // underlying -> reserve amount
    mapping(address => mapping(address => uint256)) public borrowBalances; // user -> token -> borrowed amount

    event Deposit(address indexed asset, uint256 amount, address indexed onBehalfOf);
    event Withdraw(address indexed asset, uint256 amount, address indexed to);
    event Borrow(address indexed asset, uint256 amount, address indexed onBehalfOf);
    event Repay(address indexed asset, uint256 amount, address indexed onBehalfOf);

    /**
     * @notice Initialize a new asset with its aToken
     */
    function initializeAsset(address asset, address aToken) external {
        aTokens[asset] = aToken;
    }

    /**
     * @notice Deposit underlying asset and receive aTokens
     */
    function deposit(address asset, uint256 amount) external {
        address aToken = aTokens[asset];
        require(aToken != address(0), "Asset not supported");
        
        // Transfer underlying from user
        MockERC20(asset).transferFrom(msg.sender, address(this), amount);
        reserves[asset] += amount;
        
        // Mint aTokens 1:1
        MockAToken(aToken).mint(msg.sender, amount);
        
        emit Deposit(asset, amount, msg.sender);
    }

    /**
     * @notice Withdraw underlying asset by burning aTokens
     */
    function withdraw(address asset, uint256 amount) external {
        address aToken = aTokens[asset];
        require(aToken != address(0), "Asset not supported");
        require(reserves[asset] >= amount, "Insufficient liquidity");
        
        // Burn aTokens from user
        MockAToken(aToken).burn(msg.sender, amount);
        reserves[asset] -= amount;
        
        // Transfer underlying to user
        MockERC20(asset).transfer(msg.sender, amount);
        
        emit Withdraw(asset, amount, msg.sender);
    }

    /**
     * @notice Borrow asset (simplified, no collateral check)
     */
    function borrow(address asset, uint256 amount) external {
        require(reserves[asset] >= amount, "Insufficient liquidity");
        
        borrowBalances[msg.sender][asset] += amount;
        reserves[asset] -= amount;
        
        MockERC20(asset).transfer(msg.sender, amount);
        
        emit Borrow(asset, amount, msg.sender);
    }

    /**
     * @notice Repay borrowed asset
     */
    function repay(address asset, uint256 amount) external {
        uint256 borrowed = borrowBalances[msg.sender][asset];
        require(borrowed >= amount, "Repay amount exceeds debt");
        
        MockERC20(asset).transferFrom(msg.sender, address(this), amount);
        borrowBalances[msg.sender][asset] -= amount;
        reserves[asset] += amount;
        
        emit Repay(asset, amount, msg.sender);
    }

    /**
     * @notice Get user's borrow balance
     */
    function getBorrowBalance(address user, address asset) external view returns (uint256) {
        return borrowBalances[user][asset];
    }

    /**
     * @notice Emergency function to add reserves (for testing)
     */
    function addReserves(address asset, uint256 amount) external {
        MockERC20(asset).transferFrom(msg.sender, address(this), amount);
        reserves[asset] += amount;
    }
}
