// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./MockERC20.sol";

/**
 * @title MockSwap
 * @notice Simple swap contract with fixed exchange rates
 */
contract MockSwap {
    mapping(address => mapping(address => uint256)) public rates; // tokenIn -> tokenOut -> rate (scaled by 1e18)
    
    event Swap(
        address indexed tokenIn,
        address indexed tokenOut,
        uint256 amountIn,
        uint256 amountOut,
        address indexed user
    );

    /**
     * @notice Set exchange rate between two tokens
     * @param tokenIn Input token
     * @param tokenOut Output token  
     * @param rate Exchange rate scaled by 1e18 (e.g., 1.5e18 = 1.5x)
     */
    function setRate(address tokenIn, address tokenOut, uint256 rate) external {
        rates[tokenIn][tokenOut] = rate;
    }

    /**
     * @notice Get output amount for given input
     */
    function getAmountOut(address tokenIn, address tokenOut, uint256 amountIn) 
        external view returns (uint256) {
        uint256 rate = rates[tokenIn][tokenOut];
        require(rate > 0, "Rate not set");
        return (amountIn * rate) / 1e18;
    }

    /**
     * @notice Swap tokens at fixed rate
     */
    function swap(address tokenIn, address tokenOut, uint256 amountIn) 
        external returns (uint256 amountOut) {
        uint256 rate = rates[tokenIn][tokenOut];
        require(rate > 0, "Rate not set");
        
        amountOut = (amountIn * rate) / 1e18;
        
        // Transfer input token from user
        MockERC20(tokenIn).transferFrom(msg.sender, address(this), amountIn);
        
        // Transfer output token to user
        MockERC20(tokenOut).transfer(msg.sender, amountOut);
        
        emit Swap(tokenIn, tokenOut, amountIn, amountOut, msg.sender);
    }

    /**
     * @notice Add liquidity for a token (for testing)
     */
    function addLiquidity(address token, uint256 amount) external {
        MockERC20(token).transferFrom(msg.sender, address(this), amount);
    }
}
