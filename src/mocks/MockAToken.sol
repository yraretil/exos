// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./MockERC20.sol";

/**
 * @title MockAToken
 * @notice Mock Aave aToken representing interest-bearing token
 */
contract MockAToken is MockERC20 {
    address public immutable pool;
    address public immutable underlyingAsset;

    modifier onlyPool() {
        require(msg.sender == pool, "Only pool");
        _;
    }

    constructor(
        string memory _name,
        string memory _symbol,
        address _pool,
        address _underlyingAsset
    ) MockERC20(_name, _symbol) {
        pool = _pool;
        underlyingAsset = _underlyingAsset;
    }

    /**
     * @notice Mint aTokens (only pool can call)
     */
    function mint(address to, uint256 amount) external override onlyPool {
        totalSupply += amount;
        balanceOf[to] += amount;
        emit Transfer(address(0), to, amount);
    }

    /**
     * @notice Burn aTokens (only pool can call)
     */
    function burn(address from, uint256 amount) external onlyPool {
        require(balanceOf[from] >= amount, "Insufficient balance");
        balanceOf[from] -= amount;
        totalSupply -= amount;
        emit Transfer(from, address(0), amount);
    }
}
